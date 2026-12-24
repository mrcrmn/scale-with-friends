class_name BoatSpray
extends Node3D
## Spritzwasser: feine Gischt links und rechts am Bug, Brodeln an der Schraube und ein Schwall, wenn der Rumpf
## aufschlägt. Teilchen laufen nur, wenn das Boot nah ist und Fahrt macht.

const SEEN := 80.0

static var _drop: QuadMesh
static var _foam: QuadMesh

var _bow: Array[GPUParticles3D] = []
var _stern: GPUParticles3D
var _slap: Array[GPUParticles3D] = []
var _boat: Boat


func _init(boat: Boat) -> void:
	_boat = boat
	name = "Gischt"
	var t := boat.tune
	var at_bow := Vector3(t.beam * 0.42, 0.02, -t.length * 0.16)
	for side: float in [-1.0, 1.0]:
		var p := _fan(30, 0.75, Vector3(side * 1.0, 0.75, 0.15), 24.0, Vector2(1.4, 3.1), 0.11, _drops())
		p.position = Vector3(at_bow.x * side, at_bow.y, at_bow.z)
		(p.process_material as ParticleProcessMaterial).emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		(p.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(0.05, 0.03, t.length * 0.16)
		add_child(p)
		_bow.append(p)
		var s := _fan(26, 0.95, Vector3(side * 1.0, 1.0, 0.0), 34.0, Vector2(2.0, 4.6), 0.15, _drops())
		s.position = Vector3(at_bow.x * side, at_bow.y, at_bow.z - 0.2)
		(s.process_material as ParticleProcessMaterial).emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		(s.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(0.05, 0.04, t.length * 0.22)
		s.one_shot = true
		s.explosiveness = 0.9
		add_child(s)
		_slap.append(s)
	_stern = _fan(26, 0.9, Vector3(0, 0.8, 1.0), 34.0, Vector2(0.5, 1.7), 0.24, _foams())
	_stern.position = Vector3(t.prop.x, 0.03, t.prop.z + 0.25)
	add_child(_stern)


func _fan(amount: int, life: float, dir: Vector3, spread: float, pace: Vector2, size: float, mesh: Mesh) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.emitting = false
	p.local_coords = false
	p.fixed_fps = 40
	p.interpolate = true
	p.randomness = 0.5
	p.visibility_aabb = AABB(Vector3(-5, -2, -5), Vector3(10, 6, 12))
	p.visibility_range_end = SEEN
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	m.direction = dir.normalized()
	m.spread = spread
	m.initial_velocity_min = pace.x
	m.initial_velocity_max = pace.y
	m.inherit_velocity_ratio = 0.35
	m.gravity = Vector3(0, -8.0, 0)
	m.angle_min = -180.0
	m.angle_max = 180.0
	m.scale_min = size * 0.55
	m.scale_max = size * 1.5
	var grow := Curve.new()
	grow.max_value = 2.0
	grow.add_point(Vector2(0.0, 0.5))
	grow.add_point(Vector2(1.0, 1.7))
	m.scale_curve = CurveTexture.new()
	(m.scale_curve as CurveTexture).curve = grow
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.12, 0.6, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.0)])
	m.color_ramp = GradientTexture1D.new()
	(m.color_ramp as GradientTexture1D).gradient = fade
	p.process_material = m
	p.draw_pass_1 = mesh
	return p


## Runder, weicher Tropfen bzw. Schaumfleck, immer zur Kamera gedreht.
static func _blot(edge: float, alpha: float) -> QuadMesh:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, edge, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, alpha), Color(1, 1, 1, alpha * 0.8), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 48
	tex.height = 48
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = tex
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	m.roughness = 1.0
	m.render_priority = 3
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.material = m
	return q


static func _drops() -> QuadMesh:
	if _drop == null:
		_drop = _blot(0.55, 0.85)
	return _drop


static func _foams() -> QuadMesh:
	if _foam == null:
		_foam = _blot(0.35, 0.6)
	return _foam


func update(_dt: float, boat: Boat, far: float) -> void:
	var on := far < SEEN and not boat.resting and boat.hull.wet > 0.02
	var pace := maxf(boat.speed, 0.0)
	var bow := smoothstep(2.2, 9.0, pace) if on and boat.tune.kind != BoatTuning.Kind.PEDAL else 0.0
	var lean := clampf(-boat.global_basis.x.y * 3.0, -0.6, 0.6)          # die tiefe Seite spritzt mehr
	for i in 2:
		var much := clampf(bow * (1.0 + (lean if i == 1 else -lean)), 0.0, 1.0)
		_bow[i].emitting = much > 0.04
		_bow[i].amount_ratio = maxf(much, 0.05)
	var churn := absf(boat.drive.push) / maxf(boat.tune.thrust, 1.0) if on else 0.0
	_stern.emitting = churn > 0.06
	_stern.amount_ratio = clampf(churn, 0.05, 1.0)


func burst(strength: float) -> void:
	for s in _slap:
		s.amount_ratio = clampf(strength, 0.15, 1.0)
		s.restart()
		s.emitting = true
