class_name FishLine
extends Node3D
## Schnur, Pose und das Wasser drumherum für einen Angler: hängt durch, solange nichts zieht, ist im Drill
## straff und singt. Ab Rare leuchtet das Wasser in der Farbe der Stufe, sobald etwas dranhängt.

const SHADER := preload("res://world/fishing/fish_line.gdshader")
const SEEN := 90.0
const DROP := 0.055              ## so tief taucht die Pose beim Biss (Anteil ihrer Höhe mal dip)

static var _tube: ArrayMesh

var _line: MeshInstance3D
var _mat: ShaderMaterial
var _bob: Node3D
var _glow: OmniLight3D
var _t := 0.0
var _ring := 0.0
var _splash := 0.0
var _shine := 0.0
var _slack := 0.5


func _init() -> void:
	name = "Schnur"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_line = MeshInstance3D.new()
	_line.mesh = tube()
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_line.material_override = _mat
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.custom_aabb = AABB(-Vector3.ONE * 30.0, Vector3.ONE * 60.0)
	_line.top_level = true
	add_child(_line)
	_bob = ModelShelf.take("fishing.glb", &"bobber")
	_bob.top_level = true
	add_child(_bob)
	_glow = OmniLight3D.new()
	_glow.top_level = true
	_glow.omni_range = 5.0
	_glow.shadow_enabled = false
	_glow.light_energy = 0.0
	_glow.visible = false
	add_child(_glow)
	visible = false


## Je Bild: tip ist die Rutenspitze.
func show_state(s: RodState, tip: Vector3, dt: float) -> void:
	var out: bool = s.phase >= Angler.Phase.FLIGHT and s.at.is_finite() and tip.is_finite()
	visible = out
	if not out:
		_shine = 0.0
		_glow.visible = false
		return
	_t += dt
	var end := s.at
	var wait: bool = s.phase == Angler.Phase.WAIT or s.phase == Angler.Phase.BITE
	if s.phase != Angler.Phase.FLIGHT:
		var level := ValleyLayout.WATER_LEVEL + Waves.height(end.x, end.z)
		end.y = level + (0.0 if wait else -0.10)
	_bob.visible = not s.fighting()
	if wait:
		var sink := s.dip * 0.16
		_bob.global_transform = Transform3D(Basis.from_euler(Vector3(sin(_t * 1.7) * 0.10 + s.dip * 0.5, 0.0, cos(_t * 1.3) * 0.12)), end - Vector3.UP * sink)
	elif s.phase == Angler.Phase.FLIGHT:
		_bob.global_transform = Transform3D(Basis.from_euler(Vector3(_t * 9.0, _t * 4.0, 0)), end)
	var tight := clampf(s.tension * 1.2, 0.0, 1.0) if s.fighting() else 0.0
	_slack = lerpf(_slack, lerpf(0.55, 0.0, tight) if s.fighting() else 0.10 if s.phase == Angler.Phase.FLIGHT else 0.75, 1.0 - exp(-7.0 * dt))
	var top := end + (_bob.global_basis.y * 0.09 if _bob.visible else Vector3.ZERO)
	_line.global_position = (tip + top) * 0.5
	_mat.set_shader_parameter(&"from_at", tip)
	_mat.set_shader_parameter(&"to_at", top)
	_mat.set_shader_parameter(&"slack", minf(_slack, maxf(tip.y - ValleyLayout.WATER_LEVEL, 0.1) * 0.45))
	_mat.set_shader_parameter(&"sing", smoothstep(0.55, 1.0, s.tension) if s.fighting() else 0.0)
	_water(s, end, dt)


## Ringe, Spritzer und der Schein aus der Tiefe
func _water(s: RodState, at: Vector3, dt: float) -> void:
	var special := s.tier >= FishRarity.Tier.RARE and (s.fighting() or s.phase == Angler.Phase.BITE)
	_shine = move_toward(_shine, 1.0 if special else 0.0, dt * 2.5)
	_glow.visible = _shine > 0.01
	if _glow.visible:
		_glow.global_position = at + Vector3.UP * 0.35
		_glow.light_color = FishRarity.color(s.tier)
		_glow.light_energy = _shine * (0.9 + 0.35 * s.tier) * (0.8 + 0.2 * sin(_t * 7.0))
		_glow.omni_range = 4.0 + 1.5 * maxi(s.tier, 0)
	_ring -= dt
	if s.fighting() and _ring <= 0.0:
		_ring = lerpf(0.45, 0.16, clampf(s.pull, 0.0, 1.0))
		SwimRings.at(self, at, lerpf(0.35, 1.1, clampf(s.pull, 0.0, 1.0)))
	_splash -= dt
	if s.fighting() and _splash <= 0.0 and Fx._on():
		_splash = randf_range(0.25, 0.6) / (0.6 + s.pull)
		splash(at, 0.25 + 0.5 * s.pull)
		if special:
			Fx.stage.burst(FxParticles.Form.SPARK, 3 + 2 * s.tier, at + Vector3.UP * 0.1, {"colors": [FishRarity.color(s.tier), Color.WHITE],
				"speed": Vector2(0.4, 1.4), "life": Vector2(0.5, 1.1), "size": Vector2(0.03, 0.07), "spread": 0.4, "box": Vector3(0.6, 0.0, 0.6)})


## Wasser spritzt auf. power 0 bis gut 1
static func splash(at: Vector3, power: float) -> void:
	if not Fx._on():
		return
	Fx.stage.burst(FxParticles.Form.DOT, roundi(6 + 22 * power), at + Vector3.UP * 0.05, {"colors": [Color("e6f6fb"), Color("bfe3ee"), Color.WHITE],
		"speed": Vector2(1.0, 2.2 + 2.4 * power), "life": Vector2(0.35, 0.8), "size": Vector2(0.03, 0.05 + 0.05 * power), "spread": 0.42,
		"gravity": 9.0, "ground": at.y - 0.02, "box": Vector3(0.12, 0.0, 0.12) * (1.0 + power)})


static func tube() -> ArrayMesh:
	if _tube:
		return _tube
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 4
	var steps := 22
	for k in steps + 1:
		for i in sides + 1:
			var a := TAU * i / sides
			st.set_normal(Vector3(cos(a), sin(a), 0))
			st.set_uv(Vector2(float(i) / sides, float(k) / steps))
			st.add_vertex(Vector3(cos(a), sin(a), float(k) / steps))
	for k in steps:
		for i in sides:
			var a := k * (sides + 1) + i
			var b := a + sides + 1
			for v: int in [a, a + 1, b, a + 1, b + 1, b]:
				st.add_index(v)
	_tube = st.commit()
	return _tube
