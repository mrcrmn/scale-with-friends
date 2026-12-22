class_name CoolingDecor
extends DecorSet
## Kühltechnik im Industriegebiet: ein Kühlturm mit etwas Dampf und Kaltwassersätze neben den Fabriken.
## Plätze nur über DecorSpots und die Daten der Karte, keine festen Weltkoordinaten.

const ZONE := &"industrie"
const TOWER := &"cooling_tower"
const CHILLER := &"chiller"
## Je Modell: Radius für die Platzsuche, Kollision, Betonplatte, und ob die Schauseite (zur Straße) nach +Z zeigt
const KINDS := {
	TOWER: {"radius": 2.9, "solid": Vector3(3.4, 3.7, 3.4), "pad": Vector2(4.0, 4.0), "face": 1.0},
	CHILLER: {"radius": 2.4, "solid": Vector3(3.6, 2.25, 1.5), "pad": Vector2(4.2, 2.1), "face": -1.0},
}
const GAP := 1.2                 ## Luft zwischen Gebäude und Gerät (m)
const MAX_SLOPE := 0.5           ## größter Höhenunterschied unter dem Gerät (m)
const PAD_RISE := 0.07           ## Platte über dem höchsten Punkt des Bodens
const PAD_FOOT := 0.25           ## und so tief unter dem tiefsten
const STEAM_TOP := 4.55          ## knapp unter der Kaminöffnung
const STEAM_SIGHT := 160.0

var spots: DecorSpots
var _rotors: Array[Node3D] = []


func _init(free_spots: DecorSpots) -> void:
	spots = free_spots


func _ready() -> void:
	file = "cooling.glb"
	sight = 200.0
	for place in plan(spots):
		var mi := single(place.model, place.xf)
		for part: MeshInstance3D in ModelLib.meshes(mi):
			part.visibility_range_end = sight
			if String(part.name).begins_with("Blades"):
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_rotors.append(part)
		var solid: Vector3 = KINDS[place.model].solid
		block(place.xf * Transform3D(Basis(), Vector3.UP * solid.y * 0.5), solid)
		_pad(place)
		if place.model == TOWER:
			add_child(_steam(place.xf * Vector3(0, STEAM_TOP, 0)))
	set_process(not _rotors.is_empty())


## Betonplatte: gleicht leicht schrägen Boden aus.
func _pad(place: Dictionary) -> void:
	var flat: Vector2 = KINDS[place.model].pad
	var size := Vector3(flat.x, place.pad, flat.y)
	var xf: Transform3D = place.xf * Transform3D(Basis(), Vector3.DOWN * size.y * 0.5)
	var slab := Shapes.box(size, Palette.CONCRETE.darkened(0.12), 0.03)
	slab.transform = xf
	slab.visibility_range_end = sight
	add_child(slab)
	block(xf, size)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _rotors[0].global_position.distance_squared_to(cam.global_position) > sight * sight:
		return
	for r in _rotors:
		r.rotate_object_local(Vector3.BACK, delta * ItemVisual.spin(r, 6.0))


## Aufstellung [{"model", "xf", "pad"}] (pad: Dicke der Betonplatte): neben den Fabriken, möglichst weit vorn an der Straße. Der Turm sucht
## zuerst. Belegt die Plätze in spots; ohne Platz oder auf zu schrägem Boden entfällt ein Gerät.
static func plan(free: DecorSpots) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var used := {}                                                   # höchstens ein Gerät je Fabrikseite
	for model: StringName in [TOWER, CHILLER, CHILLER]:
		var place := _find(free, model, used)
		if not place.is_empty():
			out.append(place)
	return out


static func _find(free: DecorSpots, model: StringName, used: Dictionary) -> Dictionary:
	var kind: Dictionary = KINDS[model]
	var r: float = kind.radius
	for lot in free.town.of_kind(&"factory"):
		if lot.zone != ZONE:
			continue
		var out := TownPlan.front(lot)
		var half: Vector2 = Vector2(lot.size) * 0.5
		for side: float in [1.0, -1.0]:
			if used.has([lot.pos, side]):
				continue
			var along := Vector2(out.y, -out.x) * side
			for back in range(0, int(half.y * 2.0 - r), 3):
				var p: Vector2 = lot.pos + along * (half.x + GAP + r) + out * (half.y - r - back)
				var ground := _low_high(free, p, r)
				if ground.y - ground.x > MAX_SLOPE or not free.take(p, r, 1.5, 0.3):
					continue
				used[[lot.pos, side]] = true
				var face: Vector2 = out * float(kind.face)
				var xf := free.ground(p, atan2(face.x, face.y))
				xf.origin.y = ground.y + PAD_RISE
				return {"model": model, "xf": xf, "pad": xf.origin.y - ground.x + PAD_FOOT}
	return {}


## Tiefster (x) und höchster (y) Punkt des Bodens unter dem Gerät.
static func _low_high(free: DecorSpots, p: Vector2, r: float) -> Vector2:
	var out := Vector2(INF, -INF)
	for q in _rim(p, r):
		var h := free.layout.height(q.x, q.y)
		out = Vector2(minf(out.x, h), maxf(out.y, h))
	return out


static func _rim(p: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array([p])
	for i in 8:
		out.append(p + Vector2.from_angle(TAU * i / 8.0) * r * 0.8)
	return out


## Leichter Dampf: wenige weiche Wölkchen, die aufsteigen, wachsen und verwehen.
static func _steam(at: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "Dampf"
	p.position = at
	p.amount = 20
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.fixed_fps = 20
	p.interpolate = true
	p.randomness = 0.4
	p.visibility_aabb = AABB(Vector3(-5, -1, -5), Vector3(12, 13, 10))
	p.visibility_range_end = STEAM_SIGHT
	p.visibility_range_end_margin = 25.0
	p.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var move := ParticleProcessMaterial.new()
	move.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	move.emission_sphere_radius = 0.55
	move.direction = Vector3.UP
	move.spread = 9.0
	move.initial_velocity_min = 1.1
	move.initial_velocity_max = 1.7
	move.gravity = Vector3(0.16, 0.0, 0.07)
	move.angle_min = -180.0
	move.angle_max = 180.0
	move.angular_velocity_min = -10.0
	move.angular_velocity_max = 10.0
	move.scale_min = 0.8
	move.scale_max = 1.25
	var grow := Curve.new()
	grow.max_value = 3.0
	grow.add_point(Vector2(0.0, 0.7))
	grow.add_point(Vector2(1.0, 2.6))
	move.scale_curve = CurveTexture.new()
	(move.scale_curve as CurveTexture).curve = grow
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.1, 0.5, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.30), Color(1, 1, 1, 0.15), Color(1, 1, 1, 0.0)])
	move.color_ramp = GradientTexture1D.new()
	(move.color_ramp as GradientTexture1D).gradient = fade
	p.process_material = move
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE * 2.1
	puff.material = _puff_material()
	p.draw_pass_1 = puff
	return p


static func _puff_material() -> StandardMaterial3D:
	var soft := Gradient.new()
	soft.offsets = PackedFloat32Array([0.0, 0.25, 0.55, 0.8, 1.0])
	soft.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.33), Color(1, 1, 1, 0.08), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = soft
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var m := StandardMaterial3D.new()
	m.albedo_color = Palette.natural(Palette.WHITE)
	m.albedo_texture = tex
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	m.roughness = 1.0
	m.metallic_specular = 0.0
	return m
