class_name KeyBinds
extends RefCounted
## Freie Tastenbelegung für Tastatur, Maus und Gamepad, ohne Nodes. Die Vorgaben stehen in Controls und
## PadMap; hier liegt nur, was der Spieler geändert hat (user://controls.cfg), und apply() trägt beides in
## Godots InputMap ein. Das Spiel fragt weiter nur nach Eingaben („jump“), nie nach Tasten.
##
## Eine Taste ist ein Schlüssel: „k32“ Taste (Platz auf der Tastatur), „m1“ Maustaste, „b0“ Knopf des Pads,
## „a5+“ Achse mit Richtung (Schultertaste). Je Zeile zählt eine Taste; Zweittasten der Tastatur (Pfeile)
## bleiben, solange sie niemand braucht. Ist die Wunschtaste belegt, tauschen beide.

enum Device { KEYS, PAD }

const SECTIONS := {Device.KEYS: "keys", Device.PAD: "pad"}
const WHEEL: Array[String] = ["m4", "m5", "m6", "m7"]
## Fest: Esc, F10 und Options öffnen und schließen Menüs, die Haustaste gehört dem System
const RESERVED := {
	Device.KEYS: ["k%d" % KEY_ESCAPE, "k%d" % KEY_F10],
	Device.PAD: ["b%d" % JOY_BUTTON_START, "b%d" % JOY_BUTTON_GUIDE],
}
## Eingaben ohne Zeile, deren Tasten fest bleiben
const FIXED := ["pad_up", "pad_down", "pad_left", "pad_right"]
## Bleiben auch an einer Schultertaste stufenlos und gehen deshalb direkt über die InputMap
const ANALOG := ["car_throttle", "car_brake"]

## Gruppen der Einstellungen: [Überschrift, [[id, Name, Eingaben, Tastatur?, Pad?, genügt Antippen?], …]]
const GROUPS := [
	["On foot", [
		[&"forward", "Walk forward", ["move_forward"], true, false, false],
		[&"back", "Walk back", ["move_back"], true, false, false],
		[&"left", "Walk left", ["move_left"], true, false, false],
		[&"right", "Walk right", ["move_right"], true, false, false],
		[&"jump", "Jump", ["jump"], true, true, false],
		[&"sprint", "Run", ["sprint"], true, true, false],
		[&"interact", "Use, pick up, open, talk", ["interact"], true, true, false],
		[&"use", "Use the tool in your hand", ["use"], true, true, false],
		[&"aim", "Take aim, steady a dart", ["aim"], true, true, false],
		[&"drop", "Put it down", ["drop"], true, true, true],
		[&"inspect", "Take a closer look", ["inspect"], true, true, false],
		[&"phone", "Phone, map in the van", ["phone"], true, true, true],
		[&"map", "Map", ["map"], false, true, true],
		[&"slot_prev", "Previous item", ["slot_prev"], true, true, true],
		[&"slot_next", "Next item", ["slot_next"], true, true, true],
		[&"slot_1", "Item 1", ["slot_1"], true, false, true],
		[&"slot_2", "Item 2", ["slot_2"], true, false, true],
		[&"slot_3", "Item 3", ["slot_3"], true, false, true],
		[&"slot_4", "Item 4", ["slot_4"], true, false, true],
		[&"slot_5", "Item 5", ["slot_5"], true, false, true],
		[&"slot_6", "Item 6", ["slot_6"], true, false, true],
		[&"ragdoll", "Fall over", ["ragdoll"], true, true, true],
		[&"invite", "Invite Steam friends", ["invite"], true, true, true],
	]],
	["In the van", [
		[&"throttle", "Accelerate", ["car_throttle"], true, true, false],
		[&"brake", "Brake and reverse", ["car_brake"], true, true, false],
		[&"steer_left", "Steer left", ["car_left"], true, false, false],
		[&"steer_right", "Steer right", ["car_right"], true, false, false],
		[&"handbrake", "Handbrake", ["car_handbrake"], true, true, false],
		[&"horn", "Honk", ["car_horn"], true, true, true],
		[&"camera", "Outside camera", ["camera"], true, true, true],
		[&"rescue", "Flip the van, hold: back on the road", ["car_reset", "van_rescue"], true, true, false],
	]],
	["Building the rack", [
		[&"turn_left", "Turn the plug left", ["rotate_left"], true, true, true],
		[&"turn_right", "Turn the plug right", ["rotate_right"], true, true, true],
	]],
]
## Was mit Tastatur und Maus in welcher Lage zugleich etwas tut (fürs Pad: PadMap.CONTEXTS)
const KEY_CONTEXTS := {
	&"foot": ["move_forward", "move_back", "move_left", "move_right", "jump", "sprint", "interact", "use", "aim", "drop", "inspect",
		"phone", "slot_prev", "slot_next", "slot_1", "slot_2", "slot_3", "slot_4", "slot_5", "slot_6", "ragdoll", "invite", "van_rescue"],
	&"van": ["car_throttle", "car_brake", "car_left", "car_right", "car_handbrake", "car_horn", "car_reset", "camera", "interact",
		"phone", "slot_prev", "slot_next", "invite"],
	&"bed": ["interact", "jump", "camera"],
	&"boat_rod": ["car_throttle", "car_brake", "car_left", "car_right", "car_horn", "car_reset", "camera", "interact", "use", "inspect",
		"phone", "slot_1", "slot_2", "slot_3", "slot_4", "slot_5", "slot_6", "invite"],
	&"minigame": ["use", "rotate_left", "rotate_right", "move_forward", "move_back", "move_left", "move_right"],
}


## Eine Zeile der Einstellungen
class Row:
	var id: StringName
	var name: String
	var actions: Array
	var on: Array[bool]        ## je Gerät: hier belegbar?
	var tap: bool              ## genügt Antippen? Sonst taugt das Mausrad nicht

	func _init(r: Array) -> void:
		id = r[0]
		name = r[1]
		actions = r[2]
		on = [r[3], r[4]]
		tap = r[5]


static var path := "user://controls.cfg"
static var _rows := {}                                      ## id → Row
static var _of := {}                                        ## Eingabe → Row
static var _own := {Device.KEYS: {}, Device.PAD: {}}        ## Zeile → eigene Taste
static var _plain := true


# --- Nachsehen ------------------------------------------------------------------------------

static func rows() -> Dictionary:
	if _rows.is_empty():
		for g: Array in GROUPS:
			for r: Array in g[1]:
				var row := Row.new(r)
				_rows[row.id] = row
				for a: String in row.actions:
					_of[a] = row
	return _rows


static func row(id: StringName) -> Row:
	return rows().get(id)


## Tasten einer Eingabe, die erste steht in den Hinweisen.
static func codes(action: String, device: Device) -> Array[String]:
	rows()
	if device == Device.PAD:
		return PadMap.inputs_of(action)
	var out := Controls.defaults_of(action)
	var r: Row = _of.get(action)
	if r == null or not r.on[device] or (_own[device] as Dictionary).is_empty():
		return out
	var more := out.slice(1)
	out = [main(r, device)]
	for c: String in more:
		if c != out[0] and not _taken(c, r):
			out.append(c)
	return out


## Die Taste, die in den Einstellungen steht
static func main(r: Row, device: Device) -> String:
	if (_own[device] as Dictionary).has(r.id):
		return _own[device][r.id]
	var list := Controls.defaults_of(r.actions[0]) if device == Device.KEYS else PadMap.defaults_of(r.actions[0])
	return list[0] if not list.is_empty() else ""


static func any_changed() -> bool:
	return not (_own[Device.KEYS] as Dictionary).is_empty() or not (_own[Device.PAD] as Dictionary).is_empty()


## Steht auf der Tastatur alles so, wie es in den Spieltexten heißt? (Auch ein anderes Tastaturlayout ändert das.)
static func plain() -> bool:
	return _plain


## Tun beide in einer gemeinsamen Lage etwas? Dann brauchen sie verschiedene Tasten.
static func _together(a: Array, b: Array, device: Device) -> bool:
	var contexts: Dictionary = KEY_CONTEXTS if device == Device.KEYS else PadMap.CONTEXTS
	for where: StringName in contexts:
		var list: Array = contexts[where]
		if a.any(func(x: String) -> bool: return x in list) and b.any(func(x: String) -> bool: return x in list):
			return true
	return false


static func _taken(code: String, by_other_than: Row) -> bool:
	for r: Row in rows().values():
		if r != by_other_than and main(r, Device.KEYS) == code and _together(r.actions, by_other_than.actions, Device.KEYS):
			return true
	return false


# --- Ändern ---------------------------------------------------------------------------------

## Warum diese Taste hier nicht geht, "" = sie geht.
static func refuse(r: Row, device: Device, code: String) -> String:
	if code == "" or not r.on[device]:
		return "That one doesn't work here."
	if code in RESERVED[device]:
		return "That one always opens and closes menus."
	if code in WHEEL and not r.tap:
		return "The mouse wheel can't be held down."
	if device == Device.PAD:
		for a: String in FIXED:
			if code in PadMap.defaults_of(a) and _together([a], r.actions, device):
				return "The D-pad picks answers there."
	return ""


## Neue Taste für eine Zeile. Wer sie in derselben Lage schon hat, bekommt dafür die alte, und so weiter,
## bis nichts mehr doppelt liegt. Zurück: {ok, why, moved: Zeilen, die dabei getauscht haben}
static func assign(r: Row, device: Device, code: String) -> Dictionary:
	var why := refuse(r, device, code)
	if why != "":
		return {"ok": false, "why": why, "moved": []}
	var old := main(r, device)
	if code == old:
		return {"ok": true, "why": "", "moved": []}
	var next := {r.id: code}
	var moved: Array[Row] = []
	var open: Array[Row] = [r]
	while not open.is_empty():
		var one: Row = open.pop_back()
		var gets: String = next[one.id]
		for other: Row in rows().values():
			if next.has(other.id) or not other.on[device] or not _holds(other, device, gets) or not _together(one.actions, other.actions, device):
				continue
			var back := old if gets == code else code
			why = refuse(other, device, back)
			if why != "":
				return {"ok": false, "why": why, "moved": []}
			next[other.id] = back
			moved.append(other)
			open.append(other)
	for id: StringName in next:
		_put(row(id), device, next[id])
	apply()
	return {"ok": true, "why": "", "moved": moved}


## Am Pad zählt jede Taste einer Eingabe, auf der Tastatur nur die erste: Zweittasten weichen von selbst.
static func _holds(r: Row, device: Device, code: String) -> bool:
	return main(r, device) == code or device == Device.PAD and code in PadMap.inputs_of(r.actions[0])


static func _put(r: Row, device: Device, code: String) -> void:
	(_own[device] as Dictionary).erase(r.id)
	if main(r, device) != code:
		_own[device][r.id] = code


## Alles wieder wie ausgeliefert
static func reset() -> void:
	for d: Device in _own:
		(_own[d] as Dictionary).clear()
	apply()


# --- InputMap -------------------------------------------------------------------------------

## Trägt Vorgaben und eigene Tasten ein. Controls.ensure() und Van.ensure_input_actions() laufen vorher.
static func apply() -> void:
	PadMap.remapped.clear()
	for id: StringName in _own[Device.PAD]:
		for a: String in row(id).actions:
			PadMap.remapped[a] = _own[Device.PAD][id]
	for r: Row in rows().values():
		for a: String in r.actions:
			if not InputMap.has_action(a):
				continue
			if Input.is_action_pressed(a):
				Input.action_release(a)
			InputMap.action_erase_events(a)
			for c in codes(a, Device.KEYS):
				InputMap.action_add_event(a, event_of(c))
			for c in codes(a, Device.PAD):
				if not by_rig(a, c):
					InputMap.action_add_event(a, event_of(c))
	_plain = KeyText.CAPS.all(func(c: Array) -> bool: return sign_of(c[1]) == c[0])
	KeyText.forget()


## Schickt PadRig diese Eingabe selbst? Eine Schultertaste meldet sonst mit jeder kleinen Bewegung
## „gerade gedrückt“, und das Rennen soll einrasten.
static func by_rig(action: String, code: String) -> bool:
	return action == "sprint" or code.begins_with("a") and int(code.substr(1)) >= JOY_AXIS_TRIGGER_LEFT and action not in ANALOG


static func event_of(code: String) -> InputEvent:
	var n := int(code.substr(1))
	match code.left(1):
		"k":
			var k := InputEventKey.new()
			k.physical_keycode = n as Key
			return k
		"m":
			var m := InputEventMouseButton.new()
			m.button_index = n as MouseButton
			return m
		"b":
			var b := InputEventJoypadButton.new()
			b.device = -1
			b.button_index = n as JoyButton
			return b
	var a := InputEventJoypadMotion.new()
	a.device = -1
	a.axis = n as JoyAxis
	a.axis_value = -1.0 if code.ends_with("-") else 1.0
	return a


## Schlüssel der Taste, die gerade gedrückt wurde, "" = zählt nicht (losgelassen, Stick, Wiederholung).
static func code_of(event: InputEvent, device: Device) -> String:
	if device == Device.KEYS:
		if event is InputEventKey and event.is_pressed() and not event.is_echo():
			var k := event as InputEventKey
			var key := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
			return "k%d" % key if key != KEY_NONE else ""
		return "m%d" % (event as InputEventMouseButton).button_index if event is InputEventMouseButton and event.is_pressed() else ""
	if event is InputEventJoypadButton and event.is_pressed():
		return "b%d" % (event as InputEventJoypadButton).button_index
	var a := event as InputEventJoypadMotion
	return "a%d+" % a.axis if a and a.axis >= JOY_AXIS_TRIGGER_LEFT and a.axis_value > 0.6 else ""


# --- Namen ----------------------------------------------------------------------------------

const KEY_NAMES := {KEY_SPACE: "Space", KEY_ESCAPE: "Esc", KEY_UP: "↑", KEY_DOWN: "↓", KEY_LEFT: "←", KEY_RIGHT: "→", KEY_CTRL: "Ctrl",
	KEY_META: "Cmd", KEY_ENTER: "Enter", KEY_BACKSPACE: "Back", KEY_CAPSLOCK: "Caps", KEY_PAGEUP: "PgUp", KEY_PAGEDOWN: "PgDn", KEY_DELETE: "Del"}
const MOUSE_NAMES := {MOUSE_BUTTON_LEFT: "LMB", MOUSE_BUTTON_RIGHT: "RMB", MOUSE_BUTTON_MIDDLE: "MMB", MOUSE_BUTTON_WHEEL_UP: "Wheel ↑",
	MOUSE_BUTTON_WHEEL_DOWN: "Wheel ↓", MOUSE_BUTTON_WHEEL_LEFT: "Wheel ←", MOUSE_BUTTON_WHEEL_RIGHT: "Wheel →",
	MOUSE_BUTTON_XBUTTON1: "Mouse 4", MOUSE_BUTTON_XBUTTON2: "Mouse 5"}


## Beschriftung einer Taste. Bei Buchstaben zählt, was beim Spieler auf der Taste steht.
static func name_of(code: String) -> String:
	var n := int(code.substr(1))
	if code.begins_with("m"):
		return MOUSE_NAMES.get(n, "Mouse %d" % n)
	if KEY_NAMES.has(n):
		return KEY_NAMES[n]
	var label := n if DisplayServer.get_name() == "headless" else int(DisplayServer.keyboard_get_label_from_physical(n as Key))
	if label > 32 and label < KEY_SPECIAL:
		return String.chr(label).to_upper()
	return OS.get_keycode_string(label as Key)


## Beschriftung der Taste, die diese Eingabe auf Tastatur oder Maus auslöst
static func sign_of(action: String) -> String:
	var list := codes(action, Device.KEYS)
	return name_of(list[0]) if not list.is_empty() else ""


# --- Datei ----------------------------------------------------------------------------------

## Haben sich seit dem Speichern Vorgaben geändert, kann eine Taste doppelt liegen: Dann behält der Spieler
## seine Wünsche, und was im Weg liegt, tauscht wie beim Umlegen von Hand.
static func read() -> void:
	for d: Device in _own:
		(_own[d] as Dictionary).clear()
	var file := ConfigFile.new()
	if file.load(path) == OK:
		for d: Device in SECTIONS:
			var saved: Array = []
			for id: String in file.get_section_keys(SECTIONS[d]) if file.has_section(SECTIONS[d]) else PackedStringArray():
				var code := str(file.get_value(SECTIONS[d], id, ""))
				var r := row(StringName(id))
				if r and _valid(code, d) and refuse(r, d, code) == "":
					saved.append([r, code])
					_put(r, d, code)
			if _clashes(d):
				(_own[d] as Dictionary).clear()
				for s: Array in saved:
					assign(s[0], d, s[1])
	apply()


static func write() -> void:
	var file := ConfigFile.new()
	for d: Device in SECTIONS:
		for id: StringName in _own[d]:
			file.set_value(SECTIONS[d], String(id), _own[d][id])
	file.save(path)


static func _valid(code: String, device: Device) -> bool:
	var shape := RegEx.create_from_string("^[km][1-9]\\d*$" if device == Device.KEYS else "^(b\\d+|a[45]\\+)$")
	return shape.search(code) != null


static func _clashes(device: Device) -> bool:
	var list: Array = rows().values().filter(func(r: Row) -> bool: return r.on[device])
	for i in list.size():
		for k in range(i + 1, list.size()):
			if main(list[i], device) == main(list[k], device) and _together(list[i].actions, list[k].actions, device):
				return true
	return false
