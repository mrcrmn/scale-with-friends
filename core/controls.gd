class_name Controls
## Eingabe-Aktionen werden beim Start angelegt, damit project.godot lesbar bleibt.
## Hier stehen die Vorgaben für Tastatur und Maus, das Gamepad steht in core/pad/pad_map.gd. Was der Spieler
## daran ändert, hält core/key_binds.gd.

const KEYS := {
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"jump": [KEY_SPACE],
	"sprint": [KEY_SHIFT],
	"interact": [KEY_E],
	"drop": [KEY_F],
	"inspect": [KEY_X],
	"ragdoll": [KEY_G],
	"camera": [KEY_V],
	"pause": [KEY_ESCAPE],
	"phone": [KEY_TAB],
	"invite": [KEY_I],
	"slot_1": [KEY_1], "slot_2": [KEY_2], "slot_3": [KEY_3],
	"slot_4": [KEY_4], "slot_5": [KEY_5], "slot_6": [KEY_6],
	"rotate_left": [KEY_Q],
	"rotate_right": [KEY_R],
	"van_rescue": [KEY_R],
}

const VAN_KEYS := {
	"car_throttle": [KEY_W, KEY_UP],
	"car_brake": [KEY_S, KEY_DOWN],
	"car_left": [KEY_A, KEY_LEFT],
	"car_right": [KEY_D, KEY_RIGHT],
	"car_handbrake": [KEY_SPACE],
	"car_reset": [KEY_R],
	"car_horn": [KEY_H],
}

const MOUSE := {
	"use": [MOUSE_BUTTON_LEFT],
	"aim": [MOUSE_BUTTON_RIGHT],
	"slot_next": [MOUSE_BUTTON_WHEEL_DOWN],
	"slot_prev": [MOUSE_BUTTON_WHEEL_UP],
}


static func ensure() -> void:
	_add(KEYS.keys() + MOUSE.keys(), 0.2)
	PadMap.bind(PadMap.BUTTONS, PadMap.AXES)
	# Fahrzeug-Aktionen legt Van.ensure_input_actions() an


static func ensure_van() -> void:
	_add(VAN_KEYS.keys(), 0.1)
	PadMap.bind(PadMap.VAN_BUTTONS, PadMap.VAN_AXES)


static func _add(actions: Array, deadzone: float) -> void:
	for action: String in actions:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, deadzone)
		for code in defaults_of(action):
			InputMap.action_add_event(action, KeyBinds.event_of(code))


## Vorgegebene Tasten einer Eingabe als Schlüssel von KeyBinds („k87“, „m1“).
static func defaults_of(action: String) -> Array[String]:
	var out: Array[String] = []
	for k: int in KEYS.get(action, VAN_KEYS.get(action, [])):
		out.append("k%d" % k)
	for b: int in MOUSE.get(action, []):
		out.append("m%d" % b)
	return out
