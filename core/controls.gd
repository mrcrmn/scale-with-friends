class_name Controls
## Eingabe-Aktionen werden beim Start angelegt, damit project.godot lesbar bleibt.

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
	# Gamepad-Grundbelegung
	_pad("jump", JOY_BUTTON_A)
	_pad("interact", JOY_BUTTON_X)
	_pad("drop", JOY_BUTTON_B)
	_pad("ragdoll", JOY_BUTTON_Y)
	_pad("camera", JOY_BUTTON_RIGHT_STICK)
	_pad("slot_next", JOY_BUTTON_RIGHT_SHOULDER)
	_pad("slot_prev", JOY_BUTTON_LEFT_SHOULDER)
	_pad_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_pad_axis("move_back", JOY_AXIS_LEFT_Y, 1.0)
	_pad_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_pad_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_pad_axis("use", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_pad_axis("aim", JOY_AXIS_TRIGGER_LEFT, 1.0)
	# Fahrzeug-Aktionen legt Van.ensure_input_actions() an


static func _pad(action: String, button: JoyButton) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	if not InputMap.action_has_event(action, ev):
		InputMap.action_add_event(action, ev)


static func _pad_axis(action: String, axis: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	if not InputMap.action_has_event(action, ev):
		InputMap.action_add_event(action, ev)
