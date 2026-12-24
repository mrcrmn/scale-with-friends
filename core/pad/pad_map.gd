class_name PadMap
extends RefCounted
## Vorgegebene Belegung des Gamepads und die Namen seiner Tasten, ohne Nodes. Controls.ensure() und
## Van.ensure_input_actions() tragen sie in die InputMap ein, KeyText leitet daraus die Hinweise ab.
## Was der Spieler umgelegt hat, steht in remapped (geschrieben von KeyBinds).
## Die Knöpfe heißen in Godot nach dem Xbox-Pad: A = ✕, B = ○, X = □, Y = △. Die Vorgaben folgen, wo es
## geht, GTA 6: △ benutzt und steigt ein, L3 rennt und hupt, das Touchpad öffnet die Karte.

const XBOX := &"xbox"
const PLAYSTATION := &"ps"

## Eingabe → Knöpfe. Der erste Knopf steht in den Hinweisen (siehe button_of).
const BUTTONS := {
	"jump": [JOY_BUTTON_A],
	"interact": [JOY_BUTTON_Y],
	"drop": [JOY_BUTTON_B],
	"inspect": [JOY_BUTTON_X],
	"camera": [JOY_BUTTON_RIGHT_STICK],
	"slot_prev": [JOY_BUTTON_LEFT_SHOULDER],
	"slot_next": [JOY_BUTTON_RIGHT_SHOULDER],
	"rotate_left": [JOY_BUTTON_LEFT_SHOULDER],
	"rotate_right": [JOY_BUTTON_RIGHT_SHOULDER],
	"ragdoll": [JOY_BUTTON_DPAD_DOWN],
	"van_rescue": [JOY_BUTTON_DPAD_LEFT],
	"invite": [JOY_BUTTON_DPAD_RIGHT],
	"phone": [JOY_BUTTON_DPAD_UP],
	"map": [JOY_BUTTON_TOUCHPAD, JOY_BUTTON_BACK],
	"pause": [JOY_BUTTON_START],
	"pad_up": [JOY_BUTTON_DPAD_UP],
	"pad_down": [JOY_BUTTON_DPAD_DOWN],
	"pad_left": [JOY_BUTTON_DPAD_LEFT],
	"pad_right": [JOY_BUTTON_DPAD_RIGHT],
}
const AXES := {
	"move_forward": [JOY_AXIS_LEFT_Y, -1.0],
	"move_back": [JOY_AXIS_LEFT_Y, 1.0],
	"move_left": [JOY_AXIS_LEFT_X, -1.0],
	"move_right": [JOY_AXIS_LEFT_X, 1.0],
}
const VAN_BUTTONS := {
	"car_handbrake": [JOY_BUTTON_A],
	"car_horn": [JOY_BUTTON_LEFT_STICK],
	"car_reset": [JOY_BUTTON_DPAD_LEFT],
}
const VAN_AXES := {
	"car_throttle": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
	"car_brake": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	"car_left": [JOY_AXIS_LEFT_X, -1.0],
	"car_right": [JOY_AXIS_LEFT_X, 1.0],
}
## Diese Eingaben schickt PadRig selbst: Eine Schultertaste meldet sonst mit jeder kleinen Bewegung
## „gerade gedrückt“, und L3 soll beim Rennen einrasten.
const TRIGGERS := {"use": JOY_AXIS_TRIGGER_RIGHT, "aim": JOY_AXIS_TRIGGER_LEFT}
const SPRINT := JOY_BUTTON_LEFT_STICK
## In Menüs liegen die Knöpfe fest, egal was im Spiel darauf liegt: PadRig führt sie aus.
const MENU := {"menu_ok": JOY_BUTTON_A, "menu_back": JOY_BUTTON_B, "menu_use": JOY_BUTTON_Y,
	"menu_prev": JOY_BUTTON_LEFT_SHOULDER, "menu_next": JOY_BUTTON_RIGHT_SHOULDER}
const MENU_TRIGGERS := {"zoom_out": JOY_AXIS_TRIGGER_LEFT, "zoom_in": JOY_AXIS_TRIGGER_RIGHT}
## … und diese bedeuten dort immer dasselbe (Touchpad und Create stecken das Telefon weg)
const MENU_ACTIONS := {JOY_BUTTON_Y: "interact", JOY_BUTTON_BACK: "phone", JOY_BUTTON_TOUCHPAD: "phone", JOY_BUTTON_START: "pause"}
## Ohne eigene Taste: Mit dem Pad blättert man durch die Hotbar.
const VIA_SLOTS := ["slot_1", "slot_2", "slot_3", "slot_4", "slot_5", "slot_6"]

## Was in welcher Lage zugleich etwas tut. Ein Test prüft, dass darin keine Taste doppelt vorkommt.
const CONTEXTS := {
	&"foot": ["move_forward", "move_back", "move_left", "move_right", "jump", "sprint", "interact", "drop",
		"inspect", "use", "aim", "slot_prev", "slot_next", "ragdoll", "van_rescue", "invite", "phone", "map", "pause"],
	&"van": ["car_throttle", "car_brake", "car_left", "car_right", "car_handbrake", "car_horn", "car_reset",
		"interact", "camera", "phone", "map", "slot_prev", "slot_next", "invite", "pause"],
	&"talk": ["move_forward", "move_back", "move_left", "move_right", "pad_up", "pad_down", "interact", "jump", "pause"],
	&"bed": ["interact", "jump", "camera", "pause"],
	&"minigame": ["use", "rotate_left", "rotate_right", "jump", "drop", "pause"],
	&"pool": ["use", "aim", "interact", "drop", "inspect", "pause"],
	&"fishing": ["use", "inspect", "move_left", "move_right", "slot_prev", "slot_next", "interact", "drop", "phone", "map", "pause"],
	&"fishing_boat": ["use", "inspect", "car_left", "car_right", "slot_prev", "slot_next", "interact", "camera", "phone", "map", "pause"],
	&"pitch": ["use", "inspect", "slot_prev", "slot_next", "pause"],
	&"reactor": ["move_forward", "move_back", "move_left", "move_right", "pad_up", "pad_right", "pad_down", "pad_left",
		"jump", "use", "drop", "interact", "pause"],
}

## Namen der Knöpfe je Marke. Mit PlayStation-Pad stehen dafür Icons da (ICONS), die Namen springen nur ein.
const NAMES := {
	PLAYSTATION: {
		JOY_BUTTON_A: "✕", JOY_BUTTON_B: "◯", JOY_BUTTON_X: "□", JOY_BUTTON_Y: "△",
		JOY_BUTTON_BACK: "Create", JOY_BUTTON_START: "Options", JOY_BUTTON_TOUCHPAD: "Touchpad",
		JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
		JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_RIGHT_SHOULDER: "R1",
	},
	XBOX: {
		JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
		JOY_BUTTON_BACK: "View", JOY_BUTTON_START: "Menu", JOY_BUTTON_TOUCHPAD: "Touchpad",
		JOY_BUTTON_LEFT_STICK: "LS", JOY_BUTTON_RIGHT_STICK: "RS",
		JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	},
}
const ARROWS := {JOY_BUTTON_DPAD_UP: "↑", JOY_BUTTON_DPAD_DOWN: "↓", JOY_BUTTON_DPAD_LEFT: "←", JOY_BUTTON_DPAD_RIGHT: "→"}
const TRIGGER_NAMES := {
	PLAYSTATION: {JOY_AXIS_TRIGGER_LEFT: "L2", JOY_AXIS_TRIGGER_RIGHT: "R2"},
	XBOX: {JOY_AXIS_TRIGGER_LEFT: "LT", JOY_AXIS_TRIGGER_RIGHT: "RT"},
}
## Teile des Pads, die nicht an einer einzelnen Eingabe hängen: [Name, Icon]
const PARTS := {
	"stick_l": ["Left stick", "stick-l"], "stick_r": ["Right stick", "stick-r"],
	"stick_l_x": ["Left stick ↔", "stick-l-x"], "stick_l_y": ["Left stick ↕", "stick-l-y"],
	"dpad": ["D-pad", "dpad"], "dpad_y": ["D-pad ↑↓", "dpad-y"], "dpad_x": ["D-pad ←→", "dpad-x"],
}

## Icons der PlayStation-Tasten: assets/ui/icons/pad-ps-<name>.svg
const ICON := "pad-ps-%s"
const ICONS := {
	JOY_BUTTON_A: "cross", JOY_BUTTON_B: "circle", JOY_BUTTON_X: "square", JOY_BUTTON_Y: "triangle",
	JOY_BUTTON_LEFT_SHOULDER: "l1", JOY_BUTTON_RIGHT_SHOULDER: "r1", JOY_BUTTON_LEFT_STICK: "l3", JOY_BUTTON_RIGHT_STICK: "r3",
	JOY_BUTTON_DPAD_UP: "dpad-up", JOY_BUTTON_DPAD_DOWN: "dpad-down", JOY_BUTTON_DPAD_LEFT: "dpad-left", JOY_BUTTON_DPAD_RIGHT: "dpad-right",
	JOY_BUTTON_BACK: "create", JOY_BUTTON_START: "options", JOY_BUTTON_TOUCHPAD: "touchpad",
}
const TRIGGER_ICONS := {JOY_AXIS_TRIGGER_LEFT: "l2", JOY_AXIS_TRIGGER_RIGHT: "r2"}

static var remapped := {}                ## Eingabe → eigene Taste ("b0", "a5+")
static var _icons: Array[String] = []


## Trägt Knöpfe und Achsen für vorhandene Eingaben ein, gültig für jedes Gerät (-1).
static func bind(buttons: Dictionary, axes: Dictionary) -> void:
	for action: String in buttons:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for b: JoyButton in buttons[action]:
			var ev := InputEventJoypadButton.new()
			ev.device = -1
			ev.button_index = b
			_add(action, ev)
	for action: String in axes:
		var ev := InputEventJoypadMotion.new()
		ev.device = -1
		ev.axis = axes[action][0]
		ev.axis_value = axes[action][1]
		_add(action, ev)


static func _add(action: String, ev: InputEvent) -> void:
	if not InputMap.action_has_event(action, ev):
		InputMap.action_add_event(action, ev)


## Alle Tasten und Achsen, die eine Eingabe gerade auslösen, als Schlüssel ("b0", "a5+").
static func inputs_of(action: String) -> Array[String]:
	if remapped.has(action):
		return [remapped[action]]
	return defaults_of(action)


## Eingaben, die an dieser Schultertaste hängen und die PadRig schickt
static func on_trigger(axis: int) -> Array[String]:
	var out: Array[String] = []
	var code := "a%d+" % axis
	for r: KeyBinds.Row in KeyBinds.rows().values():
		for action: String in r.actions:
			if code in inputs_of(action) and KeyBinds.by_rig(action, code):
				out.append(action)
	return out


## Dasselbe, wie es ausgeliefert wird
static func defaults_of(action: String) -> Array[String]:
	var out: Array[String] = []
	for b: int in BUTTONS.get(action, VAN_BUTTONS.get(action, [])):
		out.append("b%d" % b)
	var a: Array = AXES.get(action, VAN_AXES.get(action, []))
	if not a.is_empty():
		out.append("a%d%s" % [a[0], "+" if float(a[1]) > 0.0 else "-"])
	if TRIGGERS.has(action):
		out.append("a%d+" % TRIGGERS[action])
	if action == "sprint":
		out.append("b%d" % SPRINT)
	return out


## Hat ein Pad diese Eingabe ausgelöst? Für Knöpfe, die nur auf dem Pad etwas Zusätzliches tun. Von einer
## Schultertaste kommt sie über PadRig.
static func pressed(event: InputEvent, action: String) -> bool:
	return (event is InputEventJoypadButton or event is InputEventAction and event.device == InputDevice.OWN) and event.is_action_pressed(action)


static func button_name(button: int, brand: StringName) -> String:
	if ARROWS.has(button):
		return "D-pad " + String(ARROWS[button])
	return String((NAMES[brand] as Dictionary).get(button, "?"))


## Name der Taste, die diese Eingabe auslöst, oder eines Teils aus PARTS ("" = keine).
static func label_of(action: String, brand: StringName) -> String:
	if PARTS.has(action):
		return PARTS[action][0]
	var axis := trigger_of(action)
	if axis >= 0:
		return TRIGGER_NAMES[brand][axis]
	var b := _button_of(action, brand)
	return button_name(b, brand) if b >= 0 else ""


## Icon dazu, ein Name für UiKit.icon_tex(). "" = keins, dann gilt die Beschriftung aus label_of().
static func icon_of(action: String, brand: StringName) -> String:
	if brand != PLAYSTATION:
		return ""
	if PARTS.has(action):
		return ICON % PARTS[action][1]
	var axis := trigger_of(action)
	var short: String = TRIGGER_ICONS[axis] if axis >= 0 else ICONS.get(_button_of(action, brand), "")
	return ICON % short if short != "" else ""


## Was im Text für die Taste steht: das Zeichen ihres Icons in PadFont, sonst ihr Name.
static func sign_of(action: String, brand: StringName) -> String:
	var icon := icon_of(action, brand)
	return char_of(icon) if icon != "" else label_of(action, brand)


## Dasselbe für einen Knopf statt einer Eingabe
static func sign_of_button(button: int, brand: StringName) -> String:
	return char_of(ICON % ICONS[button]) if brand == PLAYSTATION and ICONS.has(button) else button_name(button, brand)


## Alle Icons in der Reihenfolge ihrer Zeichen
static func all_icons() -> Array[String]:
	if _icons.is_empty():
		for short: String in ICONS.values() + TRIGGER_ICONS.values() + PARTS.values().map(func(p: Array) -> String: return p[1]):
			_icons.append(ICON % short)
	return _icons


static func char_of(icon: String) -> String:
	return String.chr(PadFont.FIRST + all_icons().find(icon))


## Umkehrung: Icon eines Zeichens, "" bei jedem anderen Text
static func icon_at(sign_text: String) -> String:
	var i := sign_text.unicode_at(0) - PadFont.FIRST if sign_text.length() == 1 else -1
	var list := all_icons()
	return list[i] if i >= 0 and i < list.size() else ""


## Schultertaste, an der eine Eingabe hängt; -1 = keine
static func trigger_of(action: String) -> int:
	if MENU_TRIGGERS.has(action):
		return MENU_TRIGGERS[action]
	for code in inputs_of(action):
		if code.begins_with("a") and TRIGGER_ICONS.has(int(code.substr(1))):
			return int(code.substr(1))
	return -1


## Der erste Knopf, den es auf diesem Pad gibt
static func _button_of(action: String, brand: StringName) -> int:
	if MENU.has(action):
		return MENU[action]
	var buttons := Array(inputs_of(action)).filter(func(c: String) -> bool: return c.begins_with("b")).map(
		func(c: String) -> int: return int(c.substr(1)))
	if brand == XBOX and buttons.size() > 1:
		buttons.erase(JOY_BUTTON_TOUCHPAD)
	return -1 if buttons.is_empty() else buttons[0]


## Marke aus dem, was das Gerät über sich sagt. Unbekannte Pads bekommen die üblichen Xbox-Namen.
static func brand_of(joy_name: String, vendor_id: int) -> StringName:
	var n := joy_name.to_lower()
	if vendor_id == 0x054C:
		return PLAYSTATION
	for hint: String in ["dualsense", "dualshock", "playstation", "ps5", "ps4", "ps3", "sony"]:
		if n.contains(hint):
			return PLAYSTATION
	return XBOX
