class_name KeyHelp
extends RefCounted
## Tastenübersicht im Pausenmenü. Ohne Nodes; die Belegung selbst steht in core/controls.gd und
## Van.ensure_input_actions(). Der dritte Eintrag nennt die Eingaben, damit ein Test prüfen kann,
## dass hier keine Taste steht, die nichts tut.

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
