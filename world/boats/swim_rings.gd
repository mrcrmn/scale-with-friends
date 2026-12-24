class_name SwimRings
extends MeshInstance3D
## Ein Ring auf dem Wasser, der größer wird und verschwindet: um Schwimmer, watende Blobs und alles, was
## hineinfällt. Liegt auf dem Wasserspiegel und räumt sich selbst weg.

const LIFE := 1.5
const MOST := 40

static var _count := 0
static var _mesh: TorusMesh

var _t := 0.0
var _size := 1.0
var _mat: StandardMaterial3D


static func at(near: Node3D, p: Vector3, size: float) -> void:
	if _count >= MOST or DisplayServer.get_name() == "headless" or not near.is_inside_tree():
		return
	var cam := near.get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(p) > 60.0:
		return
	var r := SwimRings.new()
	r._size = size
	near.get_tree().current_scene.add_child(r)
	r.global_position = Vector3(p.x, ValleyLayout.WATER_LEVEL + Waves.height(p.x, p.z) + 0.02, p.z)


func _init() -> void:
	_count += 1
	if _mesh == null:
		_mesh = TorusMesh.new()
		_mesh.inner_radius = 0.90
		_mesh.outer_radius = 1.0
		_mesh.rings = 28
		_mesh.ring_segments = 4
	mesh = _mesh
	_mat = StandardMaterial3D.new()
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.albedo_color = Color(1, 1, 1, 0.6)
	_mat.render_priority = 2
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	scale = Vector3(0.3, 0.02, 0.3)


func _exit_tree() -> void:
	_count -= 1


func _process(dt: float) -> void:
	_t += dt
	var k := _t / LIFE
	if k >= 1.0:
		queue_free()
		return
	var r := _size * lerpf(0.5, 1.7, sqrt(k))
	scale = Vector3(r, 0.02, r)
	global_position.y = ValleyLayout.WATER_LEVEL + Waves.height(global_position.x, global_position.z) + 0.02
	_mat.albedo_color.a = 0.55 * (1.0 - k)
