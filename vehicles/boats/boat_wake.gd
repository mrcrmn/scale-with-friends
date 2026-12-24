class_name BoatWake
extends MeshInstance3D
## Kielwasser hinter einem Boot: ein Band entlang seiner Spur, das mit dem Alter breiter wird und sich auflöst.
## Meldet seine Welle zugleich bei WakeField an, davon schaukeln andere Boote.

const KEEP := 9.0                 ## s, dann ist der Schaum verschwunden
const GAP := 0.8                  ## m zwischen zwei Reihen
const ACROSS: Array[float] = [-1.0, -0.5, 0.0, 0.5, 1.0]
const SEEN := 170.0
const REFRESH := 1.0 / 30.0

static var _mat: ShaderMaterial

var _rows: Array[PackedFloat32Array] = []     ## x, z, Seite x, Seite z, Alter, Bugwelle, Schraubenwasser, Weg
var _way := 0.0
var _wait := 0.0
var _drawn := false
var _mesh := ArrayMesh.new()


func _init() -> void:
	name = "Kielwasser"
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = _mesh
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://world/boats/wake.gdshader")
		_mat.set_shader_parameter(&"ripples", Water.ripple_texture())
		_mat.render_priority = 2
	material_override = _mat


func _exit_tree() -> void:
	WakeField.drop(get_instance_id())


func clear() -> void:
	_rows.clear()
	_mesh.clear_surfaces()
	_drawn = false
	WakeField.drop(get_instance_id())


## Spur eines Spielerboots.
func trail(boat: Boat, dt: float) -> void:
	var t := boat.tune
	var wet := boat.hull.wet > 0.02
	follow(dt, boat.global_transform, boat.speed if wet else 0.0, t.length, t.beam if t.twin <= 0.0 else t.beam * 0.9,
			boat.weight.mass, absf(boat.drive.push) / maxf(t.thrust, 1.0) * boat.drive.bite)


## xf: Lage des Boots, speed voraus (m/s), churn: wie stark die Schraube wühlt (0–1).
func follow(dt: float, xf: Transform3D, speed: float, length: float, beam: float, mass: float, churn: float) -> void:
	for r in _rows:
		r[4] += dt
	while not _rows.is_empty() and _rows[0][4] > KEEP:
		_rows.remove_at(0)
	var pace := absf(speed)
	var aft := xf * Vector3(0, 0, length * 0.5 * signf(speed if pace > 0.1 else 1.0))
	WakeField.lay(get_instance_id(), aft.x, aft.z, WakeField.height_of(speed, length, mass))
	if pace > 0.4 or churn > 0.15:
		var side := xf.basis.x
		side.y = 0.0
		side = side.normalized() * beam * 0.5
		var arm := smoothstep(0.9, 5.0, pace)
		var wash := clampf(churn * 0.9 + smoothstep(2.0, 9.0, pace) * 0.45, 0.0, 1.0) * smoothstep(0.2, 1.4, pace + churn)
		var gap := INF if _rows.is_empty() else Vector2(_rows[-1][0] - aft.x, _rows[-1][1] - aft.z).length()
		if gap > 25.0:
			_rows.clear()
			gap = GAP
		if gap >= GAP:
			_way += minf(gap, 4.0)
			_rows.append(PackedFloat32Array([aft.x, aft.z, side.x, side.z, 0.0, arm, wash, _way]))
	_wait -= dt
	if _wait > 0.0:
		return
	_wait = REFRESH
	var cam := get_viewport().get_camera_3d()
	if _rows.size() < 2 or cam == null or cam.global_position.distance_to(aft) > SEEN:
		if _drawn:
			_mesh.clear_surfaces()
			_drawn = false
		return
	_draw(xf, aft, beam)


func _draw(xf: Transform3D, aft: Vector3, beam: float) -> void:
	var points := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var colors := PackedColorArray()
	var index := PackedInt32Array()
	global_transform = Transform3D(Basis(), Vector3(aft.x, ValleyLayout.WATER_LEVEL, aft.z))
	var low := Vector3.ZERO
	var high := Vector3.ZERO
	# Die neueste Reihe klebt am Heck, damit keine Lücke bleibt
	var last := _rows[-1].duplicate()
	last[0] = aft.x
	last[1] = aft.z
	last[4] = 0.0
	var side := xf.basis.x
	side.y = 0.0
	side = side.normalized() * beam * 0.5
	last[2] = side.x
	last[3] = side.z
	var rows := _rows + [last]
	for i in rows.size():
		var r: PackedFloat32Array = rows[i]
		var age := r[4]
		var spread := 1.0 + age * 0.9
		var half := beam * 0.5 * spread
		var ends := smoothstep(0.0, 2.0, float(i))
		for x in ACROSS:
			var p := Vector3(r[0] + r[2] * spread * x - aft.x, 0.0, r[1] + r[3] * spread * x - aft.z)
			points.append(p)
			low = low.min(p)
			high = high.max(p)
			uv.append(Vector2(x, r[7]))
			uv2.append(Vector2(half, age))
			colors.append(Color(r[5] * ends, r[6] * ends, minf((0.62 + age * 0.05) / maxf(half * 1.1, 0.4), 0.9), 1.0))
		if i > 0:
			var n := ACROSS.size()
			for k in n - 1:
				var a := (i - 1) * n + k
				index.append_array([a, a + n, a + 1, a + 1, a + n, a + n + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = index
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	custom_aabb = AABB(low, high - low).grow(1.0)
	_drawn = true
