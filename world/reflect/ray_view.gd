class_name RayView
extends Node
## Spiegelbilder mit Raytracing (Vulkan mit SUPPORTS_RAYTRACING_PIPELINE): hält die Welt für Strahlen
## (RayScene), die Pipeline und je Spiegelfläche ein Bild. Dasselbe Bild wie PlanarView, aber ohne
## die Welt ein zweites Mal zu zeichnen. Beim Verlassen gibt sie alles auf der Grafikkarte frei.

const REACH := 60.0                   ## so weit sehen die Strahlen
const AROUND := 45.0                  ## Umkreis, aus dem Netze geladen werden
const RAYS := 4                       ## je Bildpunkt
const SKY := Vector2i(512, 256)
const SKY_EVERY := 12.0               ## Sekunden, bis der Himmel neu abgelesen wird
const LAMPS := 24
const ROOMS := 4
const DECALS := 16

var world: Node
var kit: RayKit
var scene: RayScene
var last_cpu := 0.0                   ## ms des letzten Bilds auf dem Prozessor
var _shader: RID
var _pipeline: RID
var _sbt: RID
var _light: RID
var _sky: RID
var _sky_sampler: RID
var _picture_sampler: RID
var _views := {}                      ## MirrorSurface → {tex, out, set, size}
var _sky_wait := 0.0
var _sky_up := Color.BLACK
var _sky_down := Color.BLACK
var _ground: MeshInstance3D
var _ground_at := Vector3.INF
var _updated := -1


func _init(game_world: Node) -> void:
	world = game_world
	name = "Strahlen"


func _ready() -> void:
	kit = RayKit.new(RenderingServer.get_rendering_device())
	scene = RayScene.new(kit)
	_shader = kit.shader("ray_mirror")
	var stage := RDPipelineShader.new()
	stage.shader = _shader
	var hits := RDHitGroup.new()
	hits.closest_hit_shader = stage
	_pipeline = kit.keep(kit.rd.raytracing_pipeline_create([stage] as Array[RDPipelineShader], [stage] as Array[RDPipelineShader], [hits] as Array[RDHitGroup], 1))
	_sbt = kit.keep(kit.rd.hit_sbt_create(_pipeline, 1))
	var range_id := kit.rd.hit_sbt_range_alloc(_sbt, 1)
	kit.rd.hit_sbt_range_update(_sbt, range_id, 0, PackedInt32Array([0]))
	scene.open(range_id)
	_light = kit.storage(96 + ROOMS * 48 + LAMPS * 64 + DECALS * 64)
	_sky = kit.texture(SKY.x, SKY.y, RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT,
			RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT)
	_sky_sampler = kit.sampler(false, true)
	_picture_sampler = kit.sampler(true)


func _exit_tree() -> void:
	if kit == null:
		return
	for s: Variant in _views.keys():
		_drop(s)
	scene.close()
	kit.close()
	kit = null


## Bild für diese Fläche malen (im selben Bild zu sehen). sky: false lässt den Himmel durchsichtig.
func paint(s: MirrorSurface, eye: Vector3, pixels: Vector2i, env: Environment, sky := true) -> Texture2D:
	var from := Time.get_ticks_usec()
	var plane := s.plane()
	if _updated != Engine.get_process_frames():
		_updated = Engine.get_process_frames()
		last_cpu = 0.0
		_lay_ground(plane.origin)
		scene.update(get_process_delta_time(), world.get_world_3d().scenario, plane.origin, AROUND)
		_read_sky(env, get_process_delta_time())
		_read_lights(env, plane.origin)
	var v := _view(s, pixels)
	var image := MirrorView.image(plane, eye)
	var right := -plane.basis.x * s.size.x          # gespiegelt, wie es die zweite Kamera sieht (MirrorView.uv)
	var up := plane.basis.y * s.size.y
	var corner := plane.origin - right * 0.5 + up * 0.5
	var push := PackedFloat32Array()
	for row: Array in [[image, float(RAYS)], [corner, REACH], [right, 1.0 if sky else 0.0], [-up, 0.0], [plane.basis.z, 0.0]]:
		push.append_array([row[0].x, row[0].y, row[0].z, row[1]])
	var bytes := push.to_byte_array()
	if Args.reflect_lab != "":
		kit.rd.capture_timestamp("strahlen_anfang")
	var list := kit.rd.raytracing_list_begin()
	kit.rd.raytracing_list_bind_raytracing_pipeline(list, _pipeline)
	kit.rd.raytracing_list_bind_uniform_set(list, v.set, 0)
	kit.rd.raytracing_list_set_push_constant(list, bytes, bytes.size())
	kit.rd.raytracing_list_trace_rays(list, 0, _sbt, pixels.x, pixels.y, 1)
	kit.rd.raytracing_list_end()
	if Args.reflect_lab != "":
		kit.rd.capture_timestamp("strahlen_ende")
	last_cpu += (Time.get_ticks_usec() - from) / 1000.0
	return v.out


## Zeit der Strahlen auf der Grafikkarte (ms), nur bei --reflect-lab.
func gpu_time() -> float:
	var sum := 0.0
	var from := 0
	for i in kit.rd.get_captured_timestamps_count():
		match kit.rd.get_captured_timestamp_name(i):
			"strahlen_anfang": from = kit.rd.get_captured_timestamp_gpu_time(i)
			"strahlen_ende": sum += (kit.rd.get_captured_timestamp_gpu_time(i) - from) / 1e6
	return sum


## Bilder wegwerfen, deren Fläche es nicht mehr gibt oder die zu weit weg ist.
func forget_unused(alive: Array[MirrorSurface]) -> void:
	for s: Variant in _views.keys():
		if not is_instance_valid(s) or s not in alive:
			_drop(s)


func _view(s: MirrorSurface, pixels: Vector2i) -> Dictionary:
	if _views.has(s) and _views[s].size == pixels:
		return _views[s]
	var out: Texture2DRD = _views[s].out if _views.has(s) else Texture2DRD.new()
	if _views.has(s):
		_drop(s)
	var tex := kit.texture(pixels.x, pixels.y, RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT,
			RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT)
	const BUFFER := RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	const SAMPLED := RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	var uniform_set := kit.uniforms(_shader, [
		[RenderingDevice.UNIFORM_TYPE_ACCELERATION_STRUCTURE, scene.tlas], [RenderingDevice.UNIFORM_TYPE_IMAGE, tex],
		[BUFFER, scene.geo], [BUFFER, scene.index], [BUFFER, scene.parts], [BUFFER, scene.looks], [BUFFER, _light],
		[SAMPLED, _picture_sampler, scene.pictures.stack], [SAMPLED, _sky_sampler, _sky]])
	out.texture_rd_rid = tex
	_views[s] = {"tex": tex, "out": out, "set": uniform_set, "size": pixels}
	return _views[s]


func _drop(s: Variant) -> void:
	var v: Dictionary = _views[s]
	(v.out as Texture2DRD).texture_rd_rid = RID()
	if kit.rd.uniform_set_is_valid(v.set):
		kit.rd.free_rid(v.set)
	kit.drop(v.tex)
	_views.erase(s)


func _lay_ground(at: Vector3) -> void:
	if at.distance_to(_ground_at) < 12.0:
		return
	_ground_at = at
	if _ground:
		_ground.queue_free()
	_ground = RayGround.patch(world, at)
	add_child(_ground)


## Himmel als kleines Rundumbild (Strahlen ins Freie) und als Grundlicht von oben und unten.
func _read_sky(env: Environment, delta: float) -> void:
	_sky_wait -= delta
	if _sky_wait > 0.0 or env == null or env.sky == null:
		return
	_sky_wait = SKY_EVERY
	# nicht environment_bake_panorama: Das mischt schon das Grundlicht hinein
	var img := RenderingServer.sky_bake_panorama(env.sky.get_rid(), env.background_energy_multiplier, false, SKY)
	if img == null or img.is_empty():
		return
	img.convert(Image.FORMAT_RGBAH)
	kit.rd.texture_update(_sky, 0, img.get_data())
	var soft := RenderingServer.sky_bake_panorama(env.sky.get_rid(), env.background_energy_multiplier, true, Vector2i(16, 8))
	_sky_up = _row(soft, 0)
	_sky_down = _row(soft, 7)


static func _row(img: Image, y: int) -> Color:
	var sum := Color(0, 0, 0)
	for x in img.get_width():
		sum += img.get_pixel(x, y)
	return sum / float(img.get_width())


func _read_lights(env: Environment, center: Vector3) -> void:
	var out := PackedFloat32Array()
	var sun: DirectionalLight3D = null
	for l: DirectionalLight3D in [world.day_night.sky.sun, world.day_night.sky.moon]:
		if l and l.is_visible_in_tree() and l.light_energy > (sun.light_energy if sun else 0.0):
			sun = l
	var way := sun.global_basis.z.normalized() if sun else Vector3.UP
	var c := sun.light_color.srgb_to_linear() if sun else Color.BLACK
	var lamps: Array[Light3D] = []
	for l in scene.lights:
		if is_instance_valid(l) and l.is_visible_in_tree() and l.light_energy > 0.01 and not l is DirectionalLight3D:
			lamps.append(l)
	lamps.sort_custom(func(a: Light3D, b: Light3D) -> bool:
		return a.global_position.distance_squared_to(center) < b.global_position.distance_squared_to(center))
	var number := mini(lamps.size(), LAMPS)
	out.append_array([way.x, way.y, way.z, sun.light_energy if sun else 0.0, c.r, c.g, c.b, float(number)])
	var base := env.ambient_light_color.srgb_to_linear() * env.ambient_light_energy if env else Color.BLACK
	var share := env.ambient_light_sky_contribution if env else 0.0
	var power := env.ambient_light_energy if env else 0.0
	var ink := _read_decals(center)
	for sky: Color in [_sky_up, _sky_down]:
		var a := base.lerp(sky * power, share)
		out.append_array([a.r, a.g, a.b, ink.size() / 16.0])
	for sky: Color in [_sky_up, _sky_down]:
		out.append_array([sky.r, sky.g, sky.b, 0.0])
	for i in ROOMS:
		var p: ReflectionProbe = scene.rooms[i] if i < scene.rooms.size() and is_instance_valid(scene.rooms[i]) else null
		if p == null or p.ambient_mode != ReflectionProbe.AMBIENT_COLOR:
			out.append_array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
			continue
		var box := p.global_transform * AABB(-p.size * 0.5, p.size)
		var mid := box.get_center()
		var half := box.size * 0.5
		var a := p.ambient_color.srgb_to_linear() * p.ambient_color_energy
		out.append_array([mid.x, mid.y, mid.z, p.intensity, half.x, half.y, half.z, p.blend_distance, a.r, a.g, a.b, 0.0])
	for i in number:
		var l := lamps[i]
		var at := l.global_position
		var omni := l as OmniLight3D
		var spot := l as SpotLight3D
		var hue := l.light_color.srgb_to_linear() * l.light_energy
		var aim := -l.global_basis.z.normalized()
		out.append_array([at.x, at.y, at.z, omni.omni_range if omni else spot.spot_range,
				hue.r, hue.g, hue.b, omni.omni_attenuation if omni else spot.spot_attenuation,
				aim.x, aim.y, aim.z, -2.0 if omni else cos(deg_to_rad(spot.spot_angle)),
				1.0 if l.shadow_enabled else 0.0, spot.spot_angle_attenuation if spot else 1.0, 0.0, 0.0])
	out.resize(24 + ROOMS * 12 + LAMPS * 16)
	out.append_array(ink)
	if Args.reflect_lab != "" and Engine.get_process_frames() % 400 == 0:
		print("REFLECT Licht ", out.slice(0, 24), " Lampen ", lamps.map(func(l: Light3D) -> String: return "%s %s E%.2f" % [l.get_path(), l.global_position, l.light_energy]))
	kit.rd.buffer_update(_light, 0, out.size() * 4, out.to_byte_array())


## Die nächsten Abziehbilder: Lage als drei Zeilen (Welt → Bild, -1 bis 1), Farbe, Ebene im Bilderstapel.
func _read_decals(center: Vector3) -> PackedFloat32Array:
	var near: Array[Decal] = []
	for d in scene.decals:
		if is_instance_valid(d) and d.is_visible_in_tree() and d.texture_albedo and d.modulate.a * d.albedo_mix > 0.05:
			near.append(d)
	near.sort_custom(func(a: Decal, b: Decal) -> bool:
		return a.global_position.distance_squared_to(center) < b.global_position.distance_squared_to(center))
	var out := PackedFloat32Array()
	for d: Decal in near.slice(0, DECALS):
		var layer := scene.pictures.layer(d.texture_albedo)
		if layer < 0:
			continue
		var t := (d.global_transform * Transform3D(Basis.from_scale(d.size * 0.5), Vector3.ZERO)).affine_inverse()
		for row in 3:
			out.append_array([t.basis.x[row], t.basis.y[row], t.basis.z[row], t.origin[row]])
		var c := d.modulate.srgb_to_linear()
		out.append_array([c.r, c.g, c.b, layer + minf(d.modulate.a * d.albedo_mix, 0.99)])          # Ebene und Deckkraft in einem Wert
	return out
