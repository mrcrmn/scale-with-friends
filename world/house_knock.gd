class_name HouseKnock
extends Node3D
## Doris' Tür am Ende des Flurs: geht nicht auf, aber klopfen darf man.

const PAUSE := 3.0

var house: House42
var _last := -PAUSE


func interaction_prompt(_blob: Node) -> String:
	return tr("E: Knock")


func interact(_blob: Node) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last < PAUSE:
		return
	_last = now
	house.knock()
