class_name HouseSwitch
extends Node3D
## Lichtschalter der WG: anschauen, E. Die Platte selbst gehört zum Modell („Switches“).

var house: House42
var bit := 0


func _init(h: House42, room: StringName) -> void:
	house = h
	bit = House42.light_bit(room)
	name = "Schalter_%s" % room
	var spec: Array = HousePlan.SWITCHES[room]
	position = spec[0]
	rotation.y = deg_to_rad(spec[1])
	add_child(House42.touch(Vector3(0.2, 0.24, 0.08), Vector3(0, 0, 0.03)))


func interaction_prompt(_blob: Node) -> String:
	return tr("E: Turn light off") if house.is_on(bit) else tr("E: Turn light on")


func interact(_blob: Node) -> void:
	house.ask(bit, not house.is_on(bit))
