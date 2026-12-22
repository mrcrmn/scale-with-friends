class_name TurbineSpot
extends Area3D
## Stelle, die man mit E benutzt: Deichsel, Schalttafel, Tankstutzen, Stecker, Anschlusskasten, Zapfsäule.
## Was dort steht und was passiert, sagen die beiden Funktionen.

var says: Callable                     ## func(blob: Blob) -> String
var does: Callable                     ## func(blob: Blob)


func _init(size: Vector3, at: Vector3, prompt: Callable, action: Callable) -> void:
	says = prompt
	does = action
	collision_layer = 1
	collision_mask = 0
	monitoring = false
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	add_child(col)
	position = at


func set_active(on: bool) -> void:
	collision_layer = 1 if on else 0


func interaction_prompt(blob: Node) -> String:
	return says.call(blob)


func interact(blob: Node) -> void:
	does.call(blob)
