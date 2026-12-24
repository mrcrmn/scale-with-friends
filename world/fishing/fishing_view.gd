class_name FishingView
extends Node
## Vorführung mit „,out“: Kamera steht neben dem eigenen Blob und zeigt ihn samt Rute, Schnur und Fisch.

var world: Node
var _cam := Camera3D.new()


func _init(w: Node) -> void:
	world = w
	name = "FishingView"
	process_priority = 2         # nach der Kamera des Blobs, vor der Schnur


func _ready() -> void:
	_cam.fov = 62.0
	_cam.far = 3000.0
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cam)


func _process(_dt: float) -> void:
	var b: Blob = world.local_blob
	if not is_instance_valid(b):
		return
	_cam.make_current()
	b.visual.set_first_person(false)
	b.viewmodel.visible = false
	var fwd := -b.camera.global_basis.z
	fwd = Vector3(fwd.x, 0, fwd.z).normalized()
	var side := fwd.cross(Vector3.UP)
	var at := b.get_global_transform_interpolated().origin
	_cam.look_at_from_position(at + side * 4.2 - fwd * 2.6 + Vector3.UP * 2.3, at + fwd * 2.6 + Vector3.UP * 1.0)
