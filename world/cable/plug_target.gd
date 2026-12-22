class_name PlugTarget
extends Area3D
## Der Stecker unter dem Fadenkreuz: E nimmt ihn vom Boden oder zieht ihn aus der Dose.

const RADIUS := 0.13

var cord: RackCord


func _init(c: RackCord) -> void:
	cord = c
	name = "PlugTarget"
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	var col := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = RADIUS
	col.shape = ball
	col.position.y = PlugItem.SIZE.y * 0.5
	add_child(col)


func set_active(on: bool) -> void:
	collision_layer = 1 if on else 0


func interaction_prompt(blob: Node) -> String:
	if blob.get("carried") != null or blob.get("plug") != null:
		return tr("Hands full")
	if cord.state.mode == CordState.PLUGGED:
		return tr("E: Unplug rack %d") % cord.rack.rack_id
	return tr("E: Take the plug of rack %d") % cord.rack.rack_id


func interact(blob: Node) -> void:
	if blob.get("carried") == null and blob.get("plug") == null:
		cord.cords.request_grab(cord)
