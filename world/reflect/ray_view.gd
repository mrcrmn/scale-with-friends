class_name RayView
extends Node
## Spiegelbilder mit Raytracing (Vulkan mit SUPPORTS_RAYTRACING_PIPELINE): hält die Welt für Strahlen
## (RayScene), die Pipeline und je Spiegelfläche ein Bild. Dasselbe Bild wie PlanarView, aber ohne
## die Welt ein zweites Mal zu zeichnen. Beim Verlassen gibt sie alles auf der Grafikkarte frei.

const REACH := 60.0                   ## so weit sehen die Strahlen
const AROUND := 45.0                  ## Umkreis, aus dem Netze geladen werden
const RAYS := 4                       ## je Bildpunkt
const SKY_EVERY := 12000              ## ms, bis das Licht des Himmels neu abgelesen wird
const SKY_TURN := 4.0                  ## Grad: wandert die Sonne weiter (Uhr springt), sofort neu
const LAMPS := 24
const ROOMS := 4
const DECALS := 16
const HEAD := 36                      ## Zahlen vor den Räumen: Sonne, Grundfarbe, Himmel

var world: Node
var kit: RayKit
var scene: RayScene
var last_cpu := 0.0                   ## ms des letzten Bilds auf dem Prozessor
var _shader: RID
var _pipeline: RID
var _sbt: RID
var _light: RID
var _sky: RaySky                      ## Himmel hinter den Strahlen, für die nächste Fläche im Freien
var _sky_asked := -1
var _blank: RID                       ## leeres Bild, wo kein Himmel zu sehen ist
var _sky_sampler: RID
var _picture_sampler: RID
var _views := {}                      ## MirrorSurface → {tex, out, set, size}
var _sky_read := -SKY_EVERY           ## ms, wann zuletzt
var _sky_sun := Vector3.ZERO          ## Sonnenstand dabei
var _sky_light: Array[Color] = []     ## Licht des Himmels aus +x -x +y -y +z -z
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
	_light = kit.storage(HEAD * 4 + ROOMS * 48 + LAMPS * 64 + DECALS * 64)
	_blank = kit.texture(1, 1, RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT)
	_sky_sampler = kit.sampler(false)
	_picture_sampler = kit.sampler(true)


func _exit_tree() -> void:
	if kit == null:
		return
	for s: Variant in _views.keys():
		_drop(s)
	scene.close()
	kit.close()
	kit = null


## Bild für diese Fläche malen (im selben Bild zu sehen).
func paint(s: MirrorSurface, eye: Vector3, pixels: Vector2i, env: Environment) -> Texture2D:
	var from := Time.get_ticks_usec()
	var plane := s.plane()
	if _updated != Engine.get_process_frames():
		_updated = Engine.get_process_frames()
		last_cpu = 0.0
		_lay_ground(plane.origin)
		scene.update(get_process_delta_time(), world.get_world_3d().scenario, plane.origin, AROUND)
		_read_sky_light(env)
		_read_lights(env, plane.origin)
	var rows := _look_up(s, plane, eye, pixels, env)
	var v := _view(s, pixels, not rows.is_empty())
	var image := MirrorView.image(plane, eye)
	var right := -plane.basis.x * s.size.x          # gespiegelt, wie es die zweite Kamera sieht (MirrorView.uv)
	var up := plane.basis.y * s.size.y
	var corner := plane.origin - right * 0.5 + up * 0.5
	var push := PackedFloat32Array()
	for row: Array in [[image, float(RAYS)], [corner, REACH], [right, 1.0 if rows else 0.0], [-up, 0.0], [plane.basis.z, 0.0]]:
		push.append_array([row[0].x, row[0].y, row[0].z, row[1]])
	for i in 3:
		var r := rows[i] if rows else Vector4.ZERO
		push.append_array([r.x, r.y, r.z, 0.0])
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
	var sum := RenderingServer.viewport_get_measured_render_time_gpu(_sky.get_viewport_rid()) if _sky and _sky.busy() else 0.0
	var from := 0
	for i in kit.rd.get_captured_timestamps_count():
		match kit.rd.get_captured_timestamp_name(i):
			"strahlen_anfang": from = kit.rd.get_captured_timestamp_gpu_time(i)
			"strahlen_ende": sum += (kit.rd.get_captured_timestamp_gpu_time(i) - from) / 1e6
	return sum


## Bilder wegwerfen, deren Fläche es nicht mehr gibt oder die zu weit weg ist.
func forget_unused(alive: Array[MirrorSurface]) -> void:
	if _sky_asked < Engine.get_process_frames() - 1:
		rest()
	for s: Variant in _views.keys():
		if not is_instance_valid(s) or s not in alive:
			_drop(s)


func _view(s: MirrorSurface, pixels: Vector2i, outside: bool) -> Dictionary:
	var back := RenderingServer.texture_get_rd_texture(_sky.get_texture().get_rid()) if outside else _blank
	if _views.has(s) and _views[s].size == pixels and _views[s].back == back and kit.rd.uniform_set_is_valid(_views[s].set):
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
		[SAMPLED, _picture_sampler, scene.pictures.stack], [SAMPLED, _sky_sampler, back]])
	out.texture_rd_rid = tex
	_views[s] = {"tex": tex, "out": out, "set": uniform_set, "size": pixels, "back": back}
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


## Himmel hinter dieser Fläche: Zeilen für den Shader (RaySky.look), leer, wenn keiner zu sehen ist.
func _look_up(s: MirrorSurface, plane: Transform3D, eye: Vector3, pixels: Vector2i, env: Environment) -> Array[Vector4]:
	var frame := Engine.get_process_frames()
	if env == null or _sky_asked == frame or (s.room and s.room.sight(plane, s.size, eye, REACH) < REACH):
		return []
	if _sky == null:
		_sky = RaySky.new()
		add_child(_sky)
		_sky.light_by([world.day_night.sky.sun, world.day_night.sky.moon])
	_sky_asked = frame
	return _sky.look(plane, s.size, eye, pixels, env)


## Kein Spiegel oder ein anderes Verfahren: die Himmelskamera ruht.
func rest() -> void:
	if _sky and _sky.busy():
		_sky.rest()


## Licht des Himmels aus sechs Richtungen, für das Grundlicht.
func _read_sky_light(env: Environment) -> void:
	if env == null or env.sky == null:
		return
	var now := Time.get_ticks_msec()
	var sun: DirectionalLight3D = world.day_night.sky.sun
	var to_sun: Vector3 = sun.global_basis.z.normalized() if sun else Vector3.UP
	var jumped := sky_jumped(_sky_sun, to_sun)
	if not jumped and now - _sky_read < SKY_EVERY:
		return
	_sky_sun = to_sun
	# nach einem Sprung braucht die Engine ein paar Bilder für den neuen Himmel: gleich noch einmal lesen
	_sky_read = now - SKY_EVERY + 500 if jumped else now
	# nicht environment_bake_panorama: Das mischt schon das Grundlicht hinein
	var soft := RenderingServer.sky_bake_panorama(env.sky.get_rid(), env.background_energy_multiplier, true, Vector2i(16, 8))
	if soft == null or soft.is_empty():
		return
	_sky_light.clear()
	for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
		var at := sky_uv(way) * Vector2(soft.get_size())
		_sky_light.append(soft.get_pixel(posmod(int(at.x), soft.get_width()), clampi(int(at.y), 0, soft.get_height() - 1)))


## Ist die Sonne seit dem letzten Lesen so weit gewandert, dass der Himmel nicht mehr stimmt?
static func sky_jumped(before: Vector3, now: Vector3) -> bool:
	return before == Vector3.ZERO or before.angle_to(now) > deg_to_rad(SKY_TURN)


## Stelle einer Richtung im Rundumbild von sky_bake_panorama (läuft andersherum als SKY_COORDS).
static func sky_uv(way: Vector3) -> Vector2:
	return Vector2(fposmod(atan2(-way.x, -way.z) / TAU, 1.0), acos(clampf(way.y, -1.0, 1.0)) / PI)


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
	out.append_array([base.r * (1.0 - share), base.g * (1.0 - share), base.b * (1.0 - share), power * share])
	for i in 6:
		var c6 := _sky_light[i] if i < _sky_light.size() else Color.BLACK
		out.append_array([c6.r, c6.g, c6.b, ink.size() / 16.0])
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
	out.resize(HEAD + ROOMS * 12 + LAMPS * 16)
	out.append_array(ink)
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
