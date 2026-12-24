class_name CaptchaOverlay
extends CardOverlay
## CAPTCHA eines Robotaxis: neun Kacheln, zwei Aufgaben. Alle am Taxi sehen dieselbe Auswahl, der Rahmen trägt die
## Farbe dessen, der geklickt hat. Geprüft wird auf dem Host (TaxiSync), hier steht nur, was er schickt.

const TILE := Vector2(168, 122)
const DONE_S := 1.1              ## so lange bleibt „You are human“ stehen
const HEAD := Color("4f86c6")

var taxis: TaxiSync
var tiles: Array[Button] = []
var verify: Button
var _task: Label
var _note: Label
var _count: Label
var _shown := []                 ## zuletzt gezeichnete Kacheln
var _done := false


func _init(who: Blob, t: TaxiSync) -> void:
	super(who, "Captcha")
	taxis = t


func _ready() -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	for i in CaptchaRound.GRID:
		var b := Button.new()
		b.custom_minimum_size = TILE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(_pick.bind(i))
		UiKit.juice(b, &"ui_click", 1.02)
		grid.add_child(b)
		tiles.append(b)
	if not tiles.is_empty():
		tiles[0].set_meta(PadRig.FIRST, true)
	var head := UiKit.framed(UiKit.box(HEAD, 14, 2, UiKit.INK, 0, 14))
	_task = UiKit.label("", 24, Palette.WHITE, &"bold")
	_task.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_child(UiKit.vbox(0, [UiKit.label(tr("Select all squares with"), 15, Palette.WHITE), _task]))
	_note = UiKit.para("", 14, UiKit.INK)
	_note.custom_minimum_size.y = 40
	_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_count = UiKit.mono("", 15)
	verify = UiKit.button("", &"primary", "check", 46, taxis.submit)
	verify.custom_minimum_size.x = 190
	UiKit.add_all(_build_card(Control.PRESET_CENTER, 0, 580, "robotaxi", UiKit.MINT, tr("Are you a robot?"),
		tr("The taxi has to prove it is not one. It asked you to click.")), [
		head, grid,
		UiKit.hbox(12, [UiKit.expand(_note), _count, verify]),
		_hint(tr("Everybody at the taxi can click. Esc closes the tablet."))])
	taxis.round_changed.connect(_redraw)
	_redraw()


func _process(_delta: float) -> void:
	if not _done and (taxis.waiting() == null or not is_instance_valid(blob)):
		done()


func _pick(i: int) -> void:
	if not _done:
		taxis.toggle(i)


func _redraw() -> void:
	if _done:
		return
	var r := taxis.round
	_task.text = tr(r.task)
	_note.text = tr(r.note)
	_note.add_theme_color_override("font_color", UiKit.INK if r.good else UiKit.ALARM)
	if _shown != r.tiles:
		_shown = r.tiles.duplicate(true)
		for i in tiles.size():
			_fill(tiles[i], r.tiles[i][0], tr(r.tiles[i][1]))
	for i in tiles.size():
		_frame(tiles[i], r.picked.get(i, 0))
	_count.text = tr("%d of %d") % [r.solved, CaptchaRound.NEED]
	verify.text = tr("Verify") if not r.picked.is_empty() else tr("None of these")


static func _fill(b: Button, icon: String, text: String) -> void:
	for c in b.get_children():
		c.queue_free()
	var pic := UiKit.icon(icon, 58)
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var label := UiKit.label(text, 13, UiKit.INK, &"bold")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.y = 34
	var v := UiKit.vbox(2, [pic, label])
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	for c: Control in [v, pic, label]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)


static func _frame(b: Button, who: int) -> void:
	var color := Net.player_color(who) if who != 0 else UiKit.INK
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var s := UiKit.box(UiKit.MINT_BG if who != 0 else UiKit.CREAM, 12, 5 if who != 0 else 2, color, 0, 6)
		if state == "hover" and who == 0:
			s.bg_color = UiKit.PAPER
		b.add_theme_stylebox_override(state, s)


## Geschafft (oder das Taxi ist weg): kurz stehen lassen, dann schließen.
func done() -> void:
	if _done:
		return
	_done = true
	var c := taxis.call_now()
	if c == null or c.stage != TaxiCall.Stage.FREE:
		close()
		return
	_note.text = tr("Verified. You are human. Probably.")
	_note.add_theme_color_override("font_color", UiKit.INK)
	for b in tiles + [verify]:
		b.disabled = true
	get_tree().create_timer(DONE_S).timeout.connect(close)


func _closes(event: InputEvent) -> bool:
	return event.is_action_pressed("pause")
