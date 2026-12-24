class_name StarterKeys
extends RefCounted
## Tastenhilfe am Spielanfang: zeigt nur die Tasten, die gerade etwas bewirken, und blendet jede aus,
## sobald man sie benutzt hat. Nach dem Aufbau des ersten Servers (Schritt 5) ist Schluss.
## Ohne Nodes: Das HUD meldet Lage und gedrückte Eingaben, hier steht nur, was zu zeigen ist.

## Höchstens so viele Zeilen auf einmal
const MAX_ROWS := 4
const LAST_STEP := 5

## id, Tasten, Text, Eingaben (eine genügt), Sekunden bis „verstanden“, Bedingung in der Lage ("" = immer).
## Sekunden 0: einmal drücken genügt.
const FOOT := [
	[&"move", ["W", "A", "S", "D"], "Walk", ["move_forward", "move_back", "move_left", "move_right"], 1.5, ""],
	[&"interact", ["E"], "Use, pick up, open", ["interact"], 0.0, "focus"],
	[&"drop", ["F"], "Put it down", ["drop"], 0.0, "carrying"],
	[&"slots", ["1–6"], "Take an item in your hand", ["slot_1", "slot_2", "slot_3", "slot_4", "slot_5", "slot_6",
		"slot_next", "slot_prev"], 0.0, "has_items"],
	[&"use", ["LMB"], "Use the tool in your hand", ["use"], 0.6, "tool_ready"],
	[&"sprint", ["Shift"], "Run", ["sprint"], 0.8, ""],
	[&"phone", ["Tab"], "Phone: news and map", ["phone"], 0.0, "late"],
]
const VAN := [
	[&"drive", ["W", "S"], "Accelerate, brake and reverse", ["car_throttle", "car_brake"], 1.5, "driver"],
	[&"steer", ["A", "D"], "Steer", ["car_left", "car_right"], 1.0, "driver"],
	[&"map", ["Tab"], "Look at the map", ["phone", "map"], 0.0, ""],
	[&"exit", ["E"], "Get out", ["interact"], 0.0, ""],
	[&"camera", ["V"], "Outside camera", ["camera"], 0.0, ""],
]
const BOAT := [
	[&"throttle", ["W", "S"], "Throttle ahead and astern", ["car_throttle", "car_brake"], 1.5, "driver"],
	[&"rudder", ["A", "D"], "Steer: only works with the propeller pushing", ["car_left", "car_right"], 1.0, "driver"],
	[&"exit", ["E"], "Get off", ["interact"], 0.0, ""],
	[&"camera", ["V"], "Outside camera", ["camera"], 0.0, ""],
]

var _held := {}     ## id → Sekunden gehalten
var _learned := {}  ## id → true


## Zeilen für die aktuelle Lage: [{id, keys, text}].
## w: {step, in_van, afloat, driver, focus, carrying, has_items, tool_ready}
func rows(w: Dictionary) -> Array:
	var out: Array = []
	for r: Array in _table(w):
		if out.size() < MAX_ROWS and _wanted(r, w):
			out.append({"id": r[0], "keys": r[1], "text": r[2]})
	return out


## Zählt mit, was gedrückt ist; pressed: Callable(Eingabename) -> bool.
## Gelernt wird nur, was gerade auch angezeigt würde: Ein E ins Leere erklärt das Aufheben nicht.
func note(w: Dictionary, pressed: Callable, delta: float) -> void:
	for r: Array in _table(w):
		if not _wanted(r, w) or not (r[3] as Array).any(pressed):
			continue
		_held[r[0]] = float(_held.get(r[0], 0.0)) + delta
		if _held[r[0]] >= float(r[4]):
			_learned[r[0]] = true


func learned(id: StringName) -> bool:
	return _learned.has(id)


static func _table(w: Dictionary) -> Array:
	return BOAT if bool(w.get("afloat", false)) else VAN if bool(w.get("in_van", false)) else FOOT


func _wanted(r: Array, w: Dictionary) -> bool:
	var step := int(w.get("step", 1))
	if step > LAST_STEP or _learned.has(r[0]):
		return false
	match String(r[5]):
		"": return true
		"late": return step >= 2   # erst, wenn es etwas nachzulesen gibt
		var need: return bool(w.get(need, false))
