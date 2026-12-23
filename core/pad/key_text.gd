class_name KeyText
extends RefCounted
## Der eine Weg für Tasten in Texten. Die Spieltexte nennen Tasten der Tastatur („E: Pick up“,
## „Hold LMB on the crate.“); show() ersetzt sie durch die Tasten des Pads, sobald eins in der Hand
## liegt, und gibt sie sonst unverändert zurück. cap() macht dasselbe für einzelne Tastenkappen, die
## KeyCap zeichnet. Mit dem PlayStation-Pad stehen dort Icons, als Zeichen der Schrift PadFont.
## Labels, deren Text länger stehen bleibt, meldet man mit follow() an, dann wechseln sie mit.

## Kappe → Eingabe; daraus folgt der Name, damit Hinweis und Belegung nie auseinanderlaufen
const ACTIONS := {
	"E": "interact", "F": "drop", "X": "inspect", "G": "ragdoll", "V": "camera", "I": "invite",
	"R": "van_rescue", "H": "car_horn", "Space": "jump", "Shift": "sprint", "Tab": "phone",
	"LMB": "use", "RMB": "aim", "Esc": "drop", "Q": "rotate_left",
}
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
## Sätze, die sich nicht Taste für Taste übersetzen lassen
const SENTENCES := {
	"Esc closes the wardrobe.": "{drop} closes the wardrobe.",
	"I or Esc closes the list.": "{drop} closes the list.",
	"E: Get up · Esc: Stay in bed": "{interact}: Get up · {drop}: Stay in bed",
	"Drag to move, scroll to zoom": "{stick_r} to move, {aim}/{use} to zoom",
	"Keys 1–4 call the valve out": "{dpad} calls the valve out",
	"Press F10 in the game to get back here.": "In the game: {pause}, then Settings.",
	"Mouse: hold height and tilt · Hold LMB: push": "{stick_l}/{stick_r}: hold height and tilt · Hold {use}: push",
	"Mouse: line it up · Hold LMB: lower": "{stick_l}/{stick_r}: line it up · Hold {use}: lower",
	"Mouse: aim · Hold LMB: power · RMB: from above · Shift: finer · E: step back":
		"{stick_r}: aim · {stick_l}: finer · Hold {use}: power · {aim}: from above · {interact}: step back",
	"1–6: Guess · X: Leave": "{slot_prev}/{slot_next}: Pick · {use}: Guess · {inspect}: Leave",
}
const GROUP := &"key_texts"
const KEYS := "Q/R|1–6|[1-6]|Space|Shift|Wheel|Mouse|LMB|RMB|Tab|Esc|E|F|G|H|I|Q|R|V|X"
const MEMO := 400

static var _memo := {}
static var _memo_for := &""
static var _rules: Array[RegEx] = []


## Text, wie er für das Gerät in der Hand dastehen soll.
static func show(text: String) -> String:
	var dev := InputDevice.shared()
	return for_pad(text, dev.brand) if dev.pad and text != "" else text


## Kappen für das Gerät in der Hand: ["W", "A", "S", "D"] → ["Left stick"].
static func caps(keys: Array) -> Array:
	var dev := InputDevice.shared()
	return caps_for(keys, dev.brand) if dev.pad else keys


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


## Taste zu einer Eingabe: auf dem Pad ihr Knopf, sonst die genannte Taste.
static func of(action: String, key: String) -> String:
	var dev := InputDevice.shared()
	return _sign(action, dev.brand) if dev.pad else key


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
	if GROUPS.has(whole):
		return Array(_fill(GROUPS[whole], brand).split("|"))
	var out: Array = []
	for k: String in keys:
		out.append_array(Array(_label(k, brand).split("|")))
	return out


static func for_pad(text: String, brand: StringName) -> String:
	if _memo_for != brand or _memo.size() > MEMO:
		_memo.clear()
		_memo_for = brand
	if not _memo.has(text):
		_memo[text] = _translate(text, brand)
	return _memo[text]


static func _translate(text: String, brand: StringName) -> String:
	for s: String in SENTENCES:
		if text == Fmt.t(s):
			return _fill(Fmt.t(SENTENCES[s]), brand)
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
	if key.length() == 1 and key >= "1" and key <= "6":
		key = "1–6"
	if GROUPS.has(key):
		return _fill(GROUPS[key], brand)
	return _sign(ACTIONS[key], brand) if ACTIONS.has(key) else key


static func _sign(action: String, brand: StringName) -> String:
	var s := PadMap.sign_of(action, brand)
	return Fmt.t(s) if PadMap.PARTS.has(action) else s


static func _fill(pattern: String, brand: StringName) -> String:
	var out := pattern
	for action: String in PadMap.BUTTONS.keys() + PadMap.VAN_AXES.keys() + PadMap.TRIGGERS.keys() + PadMap.PARTS.keys():
		if out.contains("{%s}" % action):
			out = out.replace("{%s}" % action, _sign(action, brand))
	return out
