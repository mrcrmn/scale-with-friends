class_name Controls
## Eingabe-Aktionen werden beim Start angelegt, damit project.godot lesbar bleibt.
## Hier stehen Tastatur und Maus, das Gamepad steht in core/pad/pad_map.gd.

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

const MOUSE := {
	"use": [MOUSE_BUTTON_LEFT],
	"aim": [MOUSE_BUTTON_RIGHT],
	"slot_next": [MOUSE_BUTTON_WHEEL_DOWN],
	"slot_prev": [MOUSE_BUTTON_WHEEL_UP],
}


static func ensure() -> void:
	for action: String in KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.2)
		for k: int in KEYS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	for action: String in MOUSE:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.2)
		for b: int in MOUSE[action]:
			var ev := InputEventMouseButton.new()
			ev.button_index = b
			InputMap.action_add_event(action, ev)
	PadMap.bind(PadMap.BUTTONS, PadMap.AXES)
	# Fahrzeug-Aktionen legt Van.ensure_input_actions() an
