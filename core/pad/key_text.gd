class_name KeyText
extends RefCounted
## Der eine Weg für Tasten in Texten. Die Spieltexte nennen die vorgegebenen Tasten der Tastatur („E: Pick up“,
## „Hold LMB on the crate.“); show() ersetzt sie durch die Tasten des Pads, sobald eins in der Hand
## liegt, sonst durch die eigenen, falls der Spieler etwas umgelegt hat (KeyBinds). cap() macht dasselbe für einzelne Tastenkappen, die
## KeyCap zeichnet. Mit dem PlayStation-Pad stehen dort Icons, als Zeichen der Schrift PadFont.
## Labels, deren Text länger stehen bleibt, meldet man mit follow() an, dann wechseln sie mit.

## Kappe → Eingabe; daraus folgt der Name, damit Hinweis und Belegung nie auseinanderlaufen
const ACTIONS := {
	"E": "interact", "F": "drop", "X": "inspect", "G": "ragdoll", "V": "camera", "I": "invite",
	"R": "van_rescue", "H": "car_horn", "Space": "jump", "Shift": "sprint", "Tab": "phone",
	"LMB": "use", "RMB": "aim", "Esc": "menu_back", "Q": "rotate_left",
}
## „Marke“ der Tastatur, neben denen des Pads
const KEYBOARD := &"keys"
## Welche Kappe in den Texten für welche Eingabe steht; stimmt alles, bleibt der Text, wie er ist
const CAPS := [["W", "move_forward"], ["A", "move_left"], ["S", "move_back"], ["D", "move_right"], ["W", "car_throttle"], ["S", "car_brake"],
	["A", "car_left"], ["D", "car_right"], ["Space", "jump"], ["Space", "car_handbrake"], ["Shift", "sprint"], ["E", "interact"],
	["F", "drop"], ["X", "inspect"], ["G", "ragdoll"], ["V", "camera"], ["I", "invite"], ["Tab", "phone"], ["H", "car_horn"],
	["R", "van_rescue"], ["Q", "rotate_left"], ["R", "rotate_right"], ["LMB", "use"], ["RMB", "aim"], ["Wheel ↑", "slot_prev"],
	["Wheel ↓", "slot_next"], ["1", "slot_1"], ["2", "slot_2"], ["3", "slot_3"], ["4", "slot_4"], ["5", "slot_5"], ["6", "slot_6"]]
## Mehrere Kappen, die auf dem Pad etwas anderes sind; "|" trennt die neuen Kappen, {eingabe} ist ihr Name
const GROUPS := {
	"W A S D": "{stick_l}",
	"W S": "{car_throttle}|{car_brake}",
	"A D": "{stick_l_x}",
	"1–6": "{slot_prev}|{slot_next}",
	"Q/R": "{rotate_left}|{rotate_right}",
	"Wheel": "{slot_prev}|{slot_next}",
	"Mouse": "{stick_r}",
}
## Dasselbe für eine umgelegte Tastatur
const KEY_GROUPS := {
	"W A S D": "{move_forward}|{move_left}|{move_back}|{move_right}",
	"W S": "{car_throttle}|{car_brake}",
	"A D": "{car_left}|{car_right}",
	"Q/R": "{rotate_left}|{rotate_right}",
	"Wheel": "{slot_prev}|{slot_next}",
	"Mouse": "Mouse",
	"Esc": "Esc",
}
## Sätze, die sich nicht Taste für Taste übersetzen lassen
const SENTENCES := {
	"Esc: cancel": "{drop}: cancel",
	"Esc closes the wardrobe.": "{menu_back} closes the wardrobe.",
	"Everybody at the taxi can click. Esc closes the tablet.": "Everybody at the taxi can click. {menu_back} closes the tablet.",
	"I or Esc closes the list.": "{menu_back} closes the list.",
	"E: Get up · Esc: Stay in bed": "{menu_use}: Get up · {menu_back}: Stay in bed",
	"Drag to move, scroll to zoom": "{stick_r} to move, {zoom_out}/{zoom_in} to zoom",
	"Keys 1–4 call the valve out": "{dpad} calls the valve out",
	"Press F10 in the game to get back here.": "In the game: {pause}, then Settings.",
	"Mouse: hold height and tilt · Hold LMB: push": "{stick_l}/{stick_r}: hold height and tilt · Hold {use}: push",
	"Mouse: line it up · Hold LMB: lower": "{stick_l}/{stick_r}: line it up · Hold {use}: lower",
	"Mouse: aim · Hold LMB: power · RMB: from above · Shift: finer · E: step back":
		"{stick_r}: aim · {stick_l}: finer · Hold {use}: power · {aim}: from above · {interact}: step back",
	"Mouse: aim · Squeeze LMB: power, let go fast: shoot · RMB: from above · E: step back":
		"{stick_r}: aim · {stick_l}: finer · Squeeze {use}: power, let go fast: shoot · {aim}: from above · {interact}: step back",
	"Mouse: direction · A D: sideways · Hold LMB: power · RMB: rings · E: step back":
		"{stick_r}: direction · {stick_l}: sideways · Hold {use}: power · {aim}: rings · {interact}: step back",
	"LMB: let go · Mouse: look around · RMB: from above · E: step back": "{use}: let go · {stick_r}: look around · {aim}: from above · {interact}: step back",
	"Tab to put the phone away": "{menu_back} to put the phone away",
	"Hold LMB: Reel in · A D: Lean against it": "Hold {use}: Reel in · {stick_l_x}: Lean against it",
	"1–6: Guess · X: Leave": "{slot_prev}/{slot_next}: Pick · {use}: Guess · {inspect}: Leave",
}
const KEY_SENTENCES := {
	"Hold LMB: Reel in · A D: Lean against it": "Hold {use}: Reel in · {move_left} {move_right}: Lean against it",
	"I or Esc closes the list.": "{invite} or Esc closes the list.",
	"Mouse: direction · A D: sideways · Hold LMB: power · RMB: rings · E: step back":
		"Mouse: direction · {move_left} {move_right}: sideways · Hold {use}: power · {aim}: rings · {interact}: step back",
	"LMB: let go · Mouse: look around · RMB: from above · E: step back": "{use}: let go · Mouse: look around · {aim}: from above · {interact}: step back",
	"Keys 1–4 call the valve out": "{slot_1}, {slot_2}, {slot_3}, {slot_4} call the valve out",
}
const GROUP := &"key_texts"
const KEYS := "Q/R|1–6|[1-6]|Space|Shift|Wheel|Mouse|LMB|RMB|Tab|Esc|E|F|G|H|I|Q|R|V|X"
const MEMO := 400

static var _memo := {}
static var _memo_for := &""
static var _rules: Array[RegEx] = []


## Marke, für die gerade übersetzt wird, &"" = der Text stimmt schon
static func _now() -> StringName:
	var dev := InputDevice.shared()
	return dev.brand if dev.pad else (&"" if KeyBinds.plain() else KEYBOARD)


## Nach einer neuen Belegung stimmen die gemerkten Texte nicht mehr.
static func forget() -> void:
	_memo.clear()


## Text, wie er für das Gerät in der Hand dastehen soll.
static func show(text: String) -> String:
	var brand := _now()
	return translate(text, brand) if brand != &"" and text != "" else text


## Kappen für das Gerät in der Hand: ["W", "A", "S", "D"] → ["Left stick"].
static func caps(keys: Array) -> Array:
	var brand := _now()
	return caps_for(keys, brand) if brand != &"" else keys


## Eine einzelne Kappe
static func cap(key: String) -> String:
	return "/".join(caps([key]))


## Fertiger Text für dunklen Grund: Die grauen Tasten bekommen darin einen hellen Rand.
static func on_dark(text: String) -> String:
	for i in text.length():
		if PadMap.icon_at(text[i]) != "":
			text[i] = String.chr(text.unicode_at(i) + PadFont.ON_DARK)
	return text


## Setzt den Text eines Labels und merkt ihn sich, damit er beim Gerätewechsel neu geschrieben wird.
static func follow(label: Label, text: String) -> Label:
	_keep(label, text)
	label.text = show(text)
	return label


## Dasselbe für den Hinweis, der beim Überfahren erscheint (dunkel, siehe KitTheme)
static func follow_tip(c: Control, text: String) -> Control:
	_keep(c, text)
	c.tooltip_text = on_dark(show(text))
	return c


static func _keep(n: Node, text: String) -> void:
	n.set_meta(GROUP, text)
	if not n.is_in_group(GROUP):
		n.add_to_group(GROUP)


## Taste zu einer Eingabe: auf dem Pad ihr Knopf, sonst die genannte Taste oder die eigene dafür ("" bleibt leer).
static func of(action: String, key: String) -> String:
	var brand := _now()
	return key if brand == &"" or brand == KEYBOARD and key == "" else _sign(action, brand)


## Alle angemeldeten Texte neu schreiben. Knoten mit refresh_keys() bauen ihre Kappen selbst neu.
static func refresh(tree: SceneTree) -> void:
	for n: Node in tree.get_nodes_in_group(GROUP):
		if n.has_method(&"refresh_keys"):
			n.call(&"refresh_keys")
		elif n is Label:
			(n as Label).text = show(n.get_meta(GROUP))
		elif n is Control:
			(n as Control).tooltip_text = on_dark(show(n.get_meta(GROUP)))


static func caps_for(keys: Array, brand: StringName) -> Array:
	var whole := " ".join(keys)
	var groups := KEY_GROUPS if brand == KEYBOARD else GROUPS
	if groups.has(whole):
		return Array(_fill(groups[whole], brand).split("|"))
	var out: Array = []
	for k: String in keys:
		out.append_array(Array(_label(k, brand).split("|")))
	return out


static func translate(text: String, brand: StringName) -> String:
	if _memo_for != brand or _memo.size() > MEMO:
		_memo.clear()
		_memo_for = brand
	if not _memo.has(text):
		_memo[text] = _translate(text, brand)
	return _memo[text]


static func _translate(text: String, brand: StringName) -> String:
	var sentences := KEY_SENTENCES if brand == KEYBOARD else SENTENCES
	for s: String in sentences:
		if text == Fmt.t(s):
			return _fill(Fmt.t(sentences[s]), brand)
	if _rules.is_empty():
		_rules = [
			# „E: Drive · Tab: Map“, „Hold R: …“, „hold E: …“, „LMB in the green zone: …“, „   X: …“
			RegEx.create_from_string("(^|· |\\s{2,}|[Hh]old )(%s)(?=( in the green zone)?: )" % KEYS),
			# „Press E …“, „Hold LMB on …“, „Get up with E and …“, „Press 3 for the …“
			RegEx.create_from_string("\\b([Pp]ress |[Hh]old |with )(%s)(?=[ .,]|$)" % KEYS),
			# „E at the bow rack: …“, „Tab to open“, „X again: …“
			RegEx.create_from_string("(^|· )(E|X|Tab)(?= (at|to|again)\\b)"),
			# „Close laptop (Esc)“
			RegEx.create_from_string("(\\()(Esc)(?=\\))"),
		]
	for rule in _rules:
		var out := ""
		var at := 0
		for m in rule.search_all(text):
			out += text.substr(at, m.get_start() - at) + m.get_string(1) + _label(m.get_string(2), brand).replace("|", "/")
			at = m.get_end()
		text = out + text.substr(at)
	return text


static func _label(key: String, brand: StringName) -> String:
	var slot := key.length() == 1 and key >= "1" and key <= "6"
	if brand == KEYBOARD:
		if slot:
			return KeyBinds.sign_of("slot_" + key)
		if key == "1–6":
			return _slots()
		if key == "Wheel" and KeyBinds.sign_of("slot_prev") == "Wheel ↑" and KeyBinds.sign_of("slot_next") == "Wheel ↓":
			return key
		if KEY_GROUPS.has(key):
			return _fill(KEY_GROUPS[key], brand)
	elif slot or GROUPS.has(key):
		return _fill(GROUPS["1–6" if slot else key], brand)
	return _sign(ACTIONS[key], brand) if ACTIONS.has(key) else key


## „1–6“, solange die Ziffern noch darauf liegen
static func _slots() -> String:
	var all := range(1, 7).map(func(i: int) -> String: return KeyBinds.sign_of("slot_%d" % i))
	return "1–6" if "".join(all) == "123456" else "%s…%s" % [all[0], all[5]]


static func _sign(action: String, brand: StringName) -> String:
	if brand == KEYBOARD:
		return KeyBinds.sign_of(action)
	var s := PadMap.sign_of(action, brand)
	return Fmt.t(s) if PadMap.PARTS.has(action) else s


static func _fill(pattern: String, brand: StringName) -> String:
	var parts := pattern.split("{")
	var out := parts[0]
	for i in range(1, parts.size()):
		var end := parts[i].find("}")
		out += _sign(parts[i].left(end), brand) + parts[i].substr(end + 1)
	return out
