class_name PigeonFlock
extends Node3D
## Zeichnet einen Flock: stehende und fliegende Tauben samt Flügeln als je eine MultiMesh mit einem Netz.
## Rechnet nur, wenn die Kamera in der Nähe ist.

const NEAR := 75.0
const LOOK_S := 0.12             ## so oft nach Blobs und Autos schauen

var flock: Flock
var color := Color.WHITE
var _stand: MultiMeshInstance3D
var _air: MultiMeshInstance3D
var _wings: MultiMeshInstance3D
var _look := 0.0
var _threats: Array[Dictionary] = []


func _init(birds: Flock, plumage: Color) -> void:
	flock = birds
	color = plumage
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	var n := flock.birds.size()
	_stand = _batch(&"taube", n)
	_air = _batch(&"taube_flug", n)
	_wings = _batch(&"taube_fluegel", n * 2)
	_draw_birds()


func _batch(model: StringName, count: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = CityBake.model("city_decor.glb", model, color)
	mm.instance_count = count
	for i in count:
		# jede dritte Taube etwas dunkler
		mm.set_instance_color(i, Color(0.78, 0.78, 0.78) if (i / (count / flock.birds.size())) % 3 == 1 else Color.WHITE)
	mm.custom_aabb = AABB(flock.center - Vector3(14, 1, 14), Vector3(28, 14, 28))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.visibility_range_end = NEAR + 14.0
	mmi.visibility_range_end_margin = 6.0
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(mmi)
	return mmi


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	visible = cam != null and cam.global_position.distance_to(flock.center) < NEAR + 10.0
	if not visible:
		return
	_look -= delta
	if _look <= 0.0:
		_look = LOOK_S
		_threats.clear()
		for group: StringName in [&"blobs", &"vehicles"]:
			for n in get_tree().get_nodes_in_group(group):
				if n is Node3D and (n as Node3D).global_position.distance_to(flock.center) < 30.0:
					_threats.append({"pos": (n as Node3D).global_position, "loud": group == &"vehicles" and _moving(n)})
	flock.step(delta, _threats)
	_draw_birds()


static func _moving(n: Node) -> bool:
	return n is RigidBody3D and (n as RigidBody3D).linear_velocity.length() > 1.5


func _draw_birds() -> void:
	var standing := 0
	var flying := 0
	for b in flock.birds:
		var xf := flock.pose(b)
		if flock.grounded(b):
			_stand.multimesh.set_instance_transform(standing, xf)
			standing += 1
			continue
		_air.multimesh.set_instance_transform(flying, xf)
		var a := flock.flap(b)
		_wings.multimesh.set_instance_transform(flying * 2, xf * Transform3D(Basis(Vector3.BACK, a), Vector3(0.05, 0.185, 0.0)))
		_wings.multimesh.set_instance_transform(flying * 2 + 1, xf * Transform3D(Basis(Vector3.BACK, -a) * Basis(Vector3.BACK, PI), Vector3(-0.05, 0.185, 0.0)))
		flying += 1
	_show(_stand, standing)
	_show(_air, flying)
	_show(_wings, flying * 2)


static func _show(batch: MultiMeshInstance3D, count: int) -> void:
	batch.multimesh.visible_instance_count = count
	batch.visible = count > 0
