class_name KeyHelp
extends RefCounted
## Tastenübersicht im Pausenmenü. Ohne Nodes; die Belegung selbst steht in core/controls.gd, Änderungen
## des Spielers in core/key_binds.gd. Der dritte Eintrag nennt die Eingaben: Ist die Tastatur umgelegt,
## kommen die Kappen daraus, und ein Test prüft, dass hier keine Taste steht, die nichts tut.
## Die Tabellen PAD_… gelten mit dem Gamepad: Statt der Kappe steht dort die Eingabe oder ein Teil des
## Pads aus PadMap.PARTS, daraus wird sein Icon oder sein Name.

const FOOT := [
	[["W", "A", "S", "D"], "Walk", ["move_forward", "move_left", "move_back", "move_right"]],
	[["Space"], "Jump", ["jump"]],
	[["Shift"], "Run", ["sprint"]],
	[["E"], "Use, pick up, open, talk", ["interact"]],
	[["LMB"], "Use the tool in your hand", ["use"]],
	[["RMB"], "Take aim with the bow, steady a dart", ["aim"]],
	[["F"], "Put it down", ["drop"]],
	[["1–6"], "Take an item in your hand, pick an answer", ["slot_1", "slot_6"]],
	[["Tab"], "Phone: news and map", ["phone"]],
	[["X"], "Take a closer look, change the bet", ["inspect"]],
	[["G"], "Fall over", ["ragdoll"]],
	[["I"], "Invite Steam friends", ["invite"]],
]
const VAN := [
	[["W", "S"], "Accelerate, brake and reverse", ["car_throttle", "car_brake"]],
	[["A", "D"], "Steer", ["car_left", "car_right"]],
	[["Space"], "Handbrake", ["car_handbrake"]],
	[["Tab"], "Look at the map", ["phone"]],
	[["V"], "Outside camera", ["camera"]],
	[["H"], "Honk", ["car_horn"]],
	[["R"], "Tap: flip it upright", ["car_reset"]],
	[["R"], "Hold: back on the road", ["car_reset", "van_rescue"]],
	[["E"], "Get out", ["interact"]],
]
const PAD_FOOT := [
	[["stick_l"], "Walk", ["move_forward", "move_left", "move_back", "move_right"]],
	[["stick_r"], "Look around", []],
	[["jump"], "Jump", ["jump"]],
	[["sprint"], "Run until you stop", ["sprint"]],
	[["interact"], "Use, pick up, open, talk", ["interact"]],
	[["use"], "Use the tool in your hand", ["use"]],
	[["aim"], "Take aim with the bow, steady a dart", ["aim"]],
	[["drop"], "Put it down", ["drop"]],
	[["slot_prev", "slot_next"], "Take an item in your hand", ["slot_prev", "slot_next"]],
	[["dpad_y"], "Pick an answer", ["pad_up", "pad_down"]],
	[["phone"], "Phone: news and map", ["phone"]],
	[["map"], "Map", ["map"]],
	[["inspect"], "Take a closer look, change the bet", ["inspect"]],
	[["ragdoll"], "Fall over", ["ragdoll"]],
	[["invite"], "Invite Steam friends", ["invite"]],
]
const PAD_VAN := [
	[["car_throttle", "car_brake"], "Accelerate, brake and reverse", ["car_throttle", "car_brake"]],
	[["stick_l_x"], "Steer", ["car_left", "car_right"]],
	[["car_handbrake"], "Handbrake", ["car_handbrake"]],
	[["map", "phone"], "Look at the map", ["map", "phone"]],
	[["camera"], "Tap: outside camera", ["camera"]],
	[["camera"], "Hold: look behind you", ["camera"]],
	[["car_horn"], "Honk", ["car_horn"]],
	[["car_reset"], "Tap: flip it upright", ["car_reset"]],
	[["car_reset"], "Hold: back on the road", ["car_reset", "van_rescue"]],
	[["interact"], "Get out", ["interact"]],
]
const PAD_MENU := [
	[["dpad"], "Choose, move a slider", ["pad_up", "pad_down", "pad_left", "pad_right"]],
	[["menu_ok"], "Press", []],
	[["menu_back"], "Back", []],
	[["menu_prev", "menu_next"], "Switch tabs and apps", []],
	[["stick_r"], "Scroll, move the map", []],
	[["zoom_out", "zoom_in"], "Zoom the map", []],
]


## Spalten für das Gerät in der Hand: [[Überschrift, Zeilen], …], die Kappen sind schon Beschriftungen.
static func columns() -> Array:
	if not InputDevice.on_pad():
		return [["On foot", _own(FOOT)], ["In the van", _own(VAN)]]
	return [["On foot", _named(PAD_FOOT)], ["In the van", _named(PAD_VAN)], ["Menus and laptop", _named(PAD_MENU)]]


static func _named(rows: Array) -> Array:
	return rows.map(func(r: Array) -> Array:
		return [(r[0] as Array).map(func(k: String) -> String: return KeyText.of(k, k)), r[1], r[2]])


## Kappen einer umgelegten Tastatur, jede einmal
static func _own(rows: Array) -> Array:
	if KeyBinds.plain():
		return rows
	return rows.map(func(r: Array) -> Array:
		var keys: Array = []
		for k: String in KeyText.caps(["1–6"]) if r[0] == ["1–6"] else (r[2] as Array).map(KeyBinds.sign_of):
			if k not in keys:
				keys.append(k)
		return [keys, r[1], r[2]])
