class_name LostPart
extends RigidBody3D
## Abgefallenes Teil des Vans: fliegt davon, bleibt eine Weile liegen und verschwindet. Nur auf diesem
## Rechner und nur zum Ansehen, es liegt niemandem im Weg.

const LIE := 45.0              ## s
const SHRINK := 1.2

var _t := 0.0


## Kopie von piece dorthin werfen, wo es gerade hängt. vel = Tempo des Vans.
static func drop(from: Node3D, piece: MeshInstance3D, vel: Vector3) -> LostPart:
	var world := from.get_tree().get_first_node_in_group("world")
	var home: Node = world if world else from.get_tree().root
	var body := LostPart.new()
	body.name = "LostPart"
	body.collision_layer = 0
	body.collision_mask = 1 | 4
	body.mass = 6.0
	var copy := piece.duplicate() as MeshInstance3D
	var box := piece.get_aabb()
	var mid := box.get_center()
	copy.transform = Transform3D(Basis(), -mid)
	body.add_child(copy)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size.maxf(0.03)
	col.shape = shape
	body.add_child(col)
	home.add_child(body)
	var xf := piece.global_transform
	body.global_transform = Transform3D(xf.basis.orthonormalized(), xf * mid)
	var out := (body.global_position - from.global_position).normalized()
	body.linear_velocity = vel * 0.55 + out * 1.6 + Vector3.UP * 2.2
	body.angular_velocity = Vector3(randf_range(-5, 5), randf_range(-3, 3), randf_range(-5, 5))
	return body


func _process(delta: float) -> void:
	_t += delta
	if _t > LIE:
		get_child(0).scale = Vector3.ONE * maxf(1.0 - (_t - LIE) / SHRINK, 0.01)
		if _t > LIE + SHRINK:
			queue_free()
