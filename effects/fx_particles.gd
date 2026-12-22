class_name FxParticles
extends MultiMeshInstance3D
## Ein Vorrat gleichartiger Teilchen in einem Zeichenaufruf. Beim Auslösen schreibt die CPU nur
## die Startwerte in einen Platz des Rings, den Flug rechnet der Shader (shaders/flight.gdshaderinc).
## Lebt nichts, ist der Node unsichtbar und kostet nichts.

enum Form { PUFF, SPARK, STAR, CONFETTI, COIN, CARD, RING, DOT, BEAM }

const SHADER_DIR := "res://effects/shaders/"
## Je Form: Vorrat, Shader und seine Werte.
const SETUP := {
	Form.PUFF: {"count": 160, "shader": "puff", "drag": 3.2},
	Form.SPARK: {"count": 192, "shader": "glow", "bounce": 0.45, "kind": 0, "energy": 1.45, "cover": 0.95},
	Form.STAR: {"count": 96, "shader": "solid", "drag": 1.6, "spin": 5.0, "radius": 0.4, "glow": 0.55, "rough": 0.5},
	Form.CONFETTI: {"count": 420, "shader": "solid", "drag": 2.4, "spin": 11.0, "flutter": 0.07, "flat_on_ground": 1.0, "radius": 0.05, "glow": 0.12},
	Form.COIN: {"count": 96, "shader": "solid", "bounce": 0.5, "spin": 12.0, "flat_on_ground": 1.0, "radius": 0.07, "metal": 0.3, "rough": 0.3, "glow": 0.32},
	Form.CARD: {"count": 128, "shader": "solid", "bounce": 0.32, "spin": 9.0, "flat_on_ground": 1.0, "radius": 0.04, "rough": 0.9},
	Form.RING: {"count": 24, "shader": "glow", "kind": 2, "energy": 1.0, "cover": 0.45},
	Form.DOT: {"count": 160, "shader": "glow", "kind": 1, "energy": 1.7, "cover": 0.4},
	Form.BEAM: {"count": 8, "shader": "glow", "kind": 3, "energy": 1.1},
}

var form: Form
var ring: ParticleRing
var _mat := ShaderMaterial.new()


func _init(what: Form) -> void:
	form = what
	name = "Fx" + String(Form.keys()[what]).capitalize()
	var setup: Dictionary = SETUP[what]
	ring = ParticleRing.new(setup.count)
	_mat.shader = load(SHADER_DIR + setup.shader + ".gdshader")
	for key: String in setup:
		if key != "count" and key != "shader":
			_mat.set_shader_parameter(key, setup[key])
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = _mesh(what)
	multimesh.instance_count = ring.capacity
	for i in ring.capacity:
		multimesh.set_instance_transform(i, _pack(Vector3.ZERO, Vector3.ZERO, -10.0, 0.001, 0.0, 0.0, 0.0, 0.0))
	# Die Matrix trägt Startwerte statt einer Lage: Sichtbarkeit nicht daraus ableiten
	multimesh.custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false


## Ein Teilchen auf die Reise schicken. born darf in der Zukunft liegen (Wellen, Serien).
func emit(born: float, pos: Vector3, vel: Vector3, life: float, size: float, color: Color, gravity: float, ground: float) -> void:
	var i := ring.take(born, life)
	multimesh.set_instance_transform(i, _pack(pos, vel, born, life, size, randf(), gravity, ground))
	multimesh.set_instance_color(i, color)


## Jedes Bild: Uhr weiterstellen, solange etwas lebt.
func tick(now: float) -> void:
	var on := ring.alive(now)
	if on != visible:
		visible = on
	if on:
		_mat.set_shader_parameter(&"clock", now)


static func _pack(pos: Vector3, vel: Vector3, born: float, life: float, size: float, seed_value: float, gravity: float, ground: float) -> Transform3D:
	return Transform3D(Basis(vel, Vector3(born, life, size), Vector3(seed_value, gravity, ground)), pos)


# ---------------------------------------------------------------------------
# Netze (alle etwa 1 groß, die Größe kommt vom Teilchen)
# ---------------------------------------------------------------------------

static func _mesh(what: Form) -> Mesh:
	match what:
		Form.PUFF:
			var s := SphereMesh.new()
			s.radius = 0.5
			s.height = 1.0
			s.radial_segments = 14
			s.rings = 7
			return s
		Form.STAR:
			return _star()
		Form.CONFETTI:
			return _strip()
		Form.COIN:
			var c := CylinderMesh.new()
			c.top_radius = 0.5
			c.bottom_radius = 0.5
			c.height = 0.13
			c.radial_segments = 16
			c.rings = 0
			return c
		Form.CARD:
			var b := BoxMesh.new()
			b.size = Vector3(1.0, 0.07, 0.68)
			return b
		Form.RING:
			var p := PlaneMesh.new()
			p.size = Vector2(2.0, 2.0)
			return p
		Form.BEAM:
			return _cone()
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	return q


## Kissenstern: fünf runde Zacken, zur Mitte hin gewölbt.
static func _star() -> ArrayMesh:
	const STEPS := 30
	const RINGS := 3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var point := func(k: int, i: int, side: float) -> Vector3:
		var t := float(k) / RINGS
		var a := TAU * i / STEPS
		var r := (0.36 + 0.13 * cos(5.0 * a) + 0.02 * cos(10.0 * a)) * t
		return Vector3(sin(a) * r, cos(a) * r, side * 0.17 * sqrt(maxf(1.0 - t * t, 0.0)))
	for side: float in [1.0, -1.0]:
		for i in STEPS:
			for k in RINGS:
				var a: Vector3 = point.call(k, i, side)
				var b: Vector3 = point.call(k + 1, i, side)
				var c: Vector3 = point.call(k + 1, i + 1, side)
				var d: Vector3 = point.call(k, i + 1, side)
				for tri: Array in [[a, b, c], [a, c, d]]:
					if (tri[1] - tri[0]).cross(tri[2] - tri[0]).length_squared() < 1e-12:
						continue
					for v: Vector3 in (tri if side > 0.0 else [tri[0], tri[2], tri[1]]):
						st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## Konfetti: kleiner gewölbter Papierstreifen in der XZ-Ebene.
static func _strip() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const CUTS := 3
	for i in CUTS:
		var x0 := float(i) / CUTS - 0.5
		var x1 := float(i + 1) / CUTS - 0.5
		var y0 := 0.12 * cos(x0 * PI)
		var y1 := 0.12 * cos(x1 * PI)
		for v: Vector3 in [Vector3(x0, y0, -0.3), Vector3(x1, y1, -0.3), Vector3(x1, y1, 0.3),
				Vector3(x0, y0, -0.3), Vector3(x1, y1, 0.3), Vector3(x0, y0, 0.3)]:
			st.set_normal(Vector3(0.35 * sin(v.x * PI), 1.0, 0.0).normalized())
			st.add_vertex(v)
	return st.commit()


## Lichtkegel nach oben, unten schmal; UV.y läuft von 0 (unten) nach 1 (oben).
static func _cone() -> ArrayMesh:
	const STEPS := 20
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in STEPS:
		var quad := []
		for corner: Array in [[i, 0.0], [i + 1, 0.0], [i + 1, 1.0], [i, 1.0]]:
			var a := TAU * float(corner[0]) / STEPS
			var up: float = corner[1]
			var r := lerpf(0.3, 0.6, up)
			quad.append([Vector3(cos(a) * r, up * 2.4, sin(a) * r), Vector2(float(corner[0]) / STEPS, up)])
		for k: int in [0, 1, 2, 0, 2, 3]:
			st.set_uv(quad[k][1])
			st.add_vertex(quad[k][0])
	return st.commit()
