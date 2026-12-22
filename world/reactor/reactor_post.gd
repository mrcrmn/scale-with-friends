class_name ReactorPost
extends Area3D
## Platz beim Hochfahren: das Pult (0) oder eines der vier Ventile (1–4). E nimmt ihn ein, alles Weitere
## regelt ReactorSync. Die Fläche hält niemanden auf.

var sync: Node
var seat := 0


func _init(owner_sync: Node, index: int) -> void:
	sync = owner_sync
	seat = index
	name = "Platz%d" % index
	collision_layer = 1
	collision_mask = 0
	monitoring = false
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.4, 1.3, 0.9) if seat == StartupLogic.DESK else Vector3(1.3, 1.3, 0.5)
	col.shape = shape
	# Pult: vor dem Standplatz (−Z), Ventil: um das Handrad
	col.position = Vector3(0.0, 1.0, -0.55) if seat == StartupLogic.DESK else Vector3.ZERO
	add_child(col)


func interaction_prompt(blob: Node) -> String:
	return sync.prompt(seat, blob)


func interact(blob: Node) -> void:
	sync.ask_seat(seat, blob)
