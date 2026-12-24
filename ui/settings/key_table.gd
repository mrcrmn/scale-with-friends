class_name KeyTable
extends VBoxContainer
## Tabelle der Tastenbelegung: je Eingabe eine Zeile mit einem Feld für Tastatur und Maus und einem fürs
## Gamepad. Ein Feld anklicken, dann die neue Taste drücken. Was erlaubt ist und wer mit wem tauscht,
## entscheidet KeyBinds.

## Hinweis oder Ergebnis; das Fenster zeigt es unter der Tabelle
signal said(text: String, color: Color)

const CELL_W := 168.0
const CELL_H := 42.0
const FLASH_S := 1.4
const HOLD := "Pick a field, then press the new key."
const HEADS := ["Keyboard and mouse", "Controller"]      ## Reihenfolge wie KeyBinds.Device
const FIXED_TEXT := "Set in stone: both sticks, the arrow keys as a second choice, Esc and the menu buttons."

var _cells := {}                 ## [Zeile, Gerät] → Button
var last := ""                   ## zuletzt gesagt
var _waiting: Array = []         ## [Zeile, Gerät], solange eine neue Taste aufgenommen wird


func _init() -> void:
	add_theme_constant_override("separation", 8)
	add_to_group(KeyText.GROUP)


func _ready() -> void:
	for g: Array in KeyBinds.GROUPS:
		var head := UiKit.hbox(12, [UiKit.expand(UiKit.caps(tr(g[0]), UiKit.SOFT, 13))])
		for d: KeyBinds.Device in KeyBinds.SECTIONS:
			var l := UiKit.caps(tr(HEADS[d]), UiKit.SOFT, 12)
			l.custom_minimum_size.x = CELL_W
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			head.add_child(l)
		add_child(UiKit.margin(0, 12, 0, 0, head))
		for r: Array in g[1]:
			add_child(_line(KeyBinds.row(r[0])))
	add_child(UiKit.margin(0, 8, 0, 0, UiKit.hbox(16, [UiKit.expand(UiKit.para(tr(FIXED_TEXT), 14)),
		UiKit.button(tr("Reset all keys"), &"secondary", "", 38, _reset)])))
	refresh_keys()


func greet() -> void:
	_tell(tr(HOLD))


func _exit_tree() -> void:
	stop()


func _line(r: KeyBinds.Row) -> Control:
	var h := UiKit.hbox(12, [UiKit.expand(UiKit.label(tr(r.name), 16, UiKit.INK, &"bold"))])
	for d: KeyBinds.Device in KeyBinds.SECTIONS:
		if r.on[d]:
			var b := UiKit.button("", &"secondary", "", int(CELL_H), _listen.bind(r, d))
			b.custom_minimum_size.x = CELL_W
			_cells[[r.id, d]] = b
			h.add_child(b)
		else:
			# Bewegen und Lenken übernimmt der Stick, die Gegenstände 1 bis 6 die Schultertasten
			var l := UiKit.label(tr("Left stick") if r.id != &"" and not String(r.id).begins_with("slot") else "–", 15, UiKit.SOFT)
			l.custom_minimum_size.x = CELL_W
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			h.add_child(l)
	return h


## Beschriftet alle Felder neu, auch nach einem Wechsel des Gamepads (KeyText.refresh).
func refresh_keys() -> void:
	for id: Array in _cells:
		var b: Button = _cells[id]
		for c in b.get_children():
			b.remove_child(c)
			c.queue_free()
		var waits := id == _waiting
		b.text = (tr("Press a key …") if id[1] == KeyBinds.Device.KEYS else tr("Press a button …")) if waits else ""
		UiKit.recolor(b, &"primary" if waits else &"secondary")
		if waits:
			continue
		var code := KeyBinds.main(KeyBinds.row(id[0]), id[1])
		var cap := KeyCap.new(KeyBinds.name_of(code) if id[1] == KeyBinds.Device.KEYS else PadMap.sign_of(KeyBinds.row(id[0]).actions[0], InputDevice.shared().brand), 13, false)
		var mid := CenterContainer.new()
		mid.set_anchors_preset(Control.PRESET_FULL_RECT)
		mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mid.add_child(cap)
		b.add_child(mid)


# --- Aufnehmen ------------------------------------------------------------------------------

func _listen(r: KeyBinds.Row, device: KeyBinds.Device) -> void:
	_waiting = [r.id, device]
	PadRig.catch = _hear
	_tell("%s %s" % [tr("Waiting for the new key: %s.") % tr(r.name), tr("%s cancels.") % KeyText.of("pause", KeyBinds.name_of("k%d" % KEY_ESCAPE))])
	refresh_keys()


## Aufnahme abbrechen, falls eine läuft
func stop() -> void:
	if _waiting.is_empty():
		return
	_waiting = []
	PadRig.catch = Callable()
	if is_inside_tree():
		_tell(tr(HOLD))
		refresh_keys()


func listening() -> bool:
	return not _waiting.is_empty()


## Jedes Ereignis, solange aufgenommen wird (von PadRig)
func _hear(event: InputEvent) -> void:
	if event.device == InputDevice.OWN or _waiting.is_empty():
		return
	var device: KeyBinds.Device = _waiting[1]
	var other := KeyBinds.Device.PAD if device == KeyBinds.Device.KEYS else KeyBinds.Device.KEYS
	var code := KeyBinds.code_of(event, device)
	if code == "":
		# Esc, Options und jede Taste des anderen Geräts brechen ab
		if KeyBinds.code_of(event, other) != "":
			stop()
		return
	if code in ["k%d" % KEY_ESCAPE, "b%d" % JOY_BUTTON_START]:
		stop()
		return
	var r := KeyBinds.row(_waiting[0])
	var done := KeyBinds.assign(r, device, code)
	if not done.ok:
		_tell(tr(done.why), UiKit.RED)
		UiKit.deny(_cells[_waiting])
		return
	_waiting = []
	PadRig.catch = Callable()
	Sfx.play("ui_toggle", null, -8.0)
	KeyText.refresh(get_tree())          # auch diese Tabelle
	_flash(r, device)
	if (done.moved as Array).is_empty():
		_tell(tr("Got it."))
	else:
		for m: KeyBinds.Row in done.moved:
			_flash(m, device)
		_tell(tr("That one was taken, so they swapped: %s") % " · ".join((done.moved as Array).map(func(m: KeyBinds.Row) -> String: return tr(m.name))))


func _reset() -> void:
	stop()
	KeyBinds.reset()
	KeyText.refresh(get_tree())
	_tell(tr("All keys are back to normal."))


func _tell(text: String, color := UiKit.INK) -> void:
	last = text
	said.emit(text, color)


## Zeigt kurz, welche Felder sich gerade geändert haben.
func _flash(r: KeyBinds.Row, device: KeyBinds.Device) -> void:
	var b: Button = _cells.get([r.id, device])
	if b == null:
		return
	b.self_modulate = UiKit.BUTTER
	b.create_tween().tween_property(b, "self_modulate", Color.WHITE, FLASH_S).set_ease(Tween.EASE_IN)
