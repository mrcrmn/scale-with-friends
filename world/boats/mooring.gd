class_name Mooring
extends MeshInstance3D
## Leine vom Steg zu einem Boot. Sichtbar, solange das Boot ruhig an seinem Platz liegt.

const SHADER := preload("res://world/boats/mooring.gdshader")
const THICK := 0.017
const SEEN := 46.0

static var _tube: ArrayMesh
static var _mat: ShaderMaterial


func _init() -> void:
	mesh = tube()
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visibility_range_end = SEEN
	custom_aabb = AABB(Vector3(-3, -2, -3), Vector3(6, 4, 6))


## Zwischen zwei Weltpunkten spannen.
func span(from: Vector3, to: Vector3, slack := 0.22) -> void:
	global_position = (from + to) * 0.5
	set_instance_shader_parameter(&"from_at", from)
	set_instance_shader_parameter(&"to_at", to)
	set_instance_shader_parameter(&"slack", slack)


static func tube() -> ArrayMesh:
	if _tube:
		return _tube
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 6
	var steps := 14
	for k in steps + 1:
		for i in sides + 1:
			var a := TAU * i / sides
			st.set_normal(Vector3(cos(a), sin(a), 0))
			st.set_uv(Vector2(float(i) / sides, float(k) / steps))
			st.add_vertex(Vector3(cos(a) * THICK, sin(a) * THICK, float(k) / steps))
	for k in steps:
		for i in sides:
			var a := k * (sides + 1) + i
			var b := a + sides + 1
			for v: int in [a, a + 1, b, a + 1, b + 1, b]:
				st.add_index(v)
	_tube = st.commit()
	return _tube
