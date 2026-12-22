class_name SocketTarget
extends Area3D
## Steckdosenleiste unter dem Fadenkreuz, solange der eigene Blob einen Stecker hält.
## Getroffen wird die Dose, auf die man schaut; ist sie belegt, die nächste freie.

const SIZE := Vector3(0.5, 0.2, 0.26)

var strip: PowerStripVisual
var cords: RackCords


func _init(s: PowerStripVisual, c: RackCords) -> void:
	strip = s
	cords = c
	name = "SocketTarget"
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = SIZE
	col.shape = box
	col.position = Vector3(0, SIZE.y * 0.5 - 0.03, 0)
	add_child(col)


func set_active(on: bool) -> void:
	collision_layer = 1 if on else 0


func socket_for(blob: Node) -> int:
	var aim: Variant = blob.get("focus_point")
	var x := 0.0
	if aim is Vector3 and (aim as Vector3).is_finite():
		x = strip.to_local(aim).x
	return cords.free_socket(strip, strip.socket_near(x))


func interaction_prompt(blob: Node) -> String:
	if blob.get("plug") == null:
		return ""
	if socket_for(blob) < 0:
		return tr("All sockets taken")
	return tr("E: Plug into circuit %d") % (strip.circuit + 1)


func interact(blob: Node) -> void:
	var cord: RackCord = blob.get("plug")
	var socket := socket_for(blob)
	if cord == null:
		return
	if socket < 0:
		Sfx.play("ui_deny", global_position, -6.0)
		return
	cords.request_plug(cord, strip, socket)
