class_name PitchCard
extends CanvasLayer
## Karte zu Pitch & Guess am rechten Rand: Mitspieler und Punkte, Restzeit, für den Zeichner der
## Begriff, für die Ratenden sechs Antworten mit den Tasten 1–6. Zeigt nur, was PitchTable.seen weiß,
## und fängt keine Klicks ab. Ohne eigene Teilnahme bleibt sie weg.

const S := PitchRound.Stage
const WIDTH := 348
const EDGE := 24
const SLIDE := 0.3

var table: PitchTable
var hidden: Callable               ## Laptop, Telefon, Minigame: Karte wartet

var _root := Control.new()
var _card: PanelContainer
var _body: VBoxContainer
var _bar: UiKit.Bar
var _time: Label
var _in := 0.0                     ## 0 draußen, 1 drinnen
var _missed := 0


func _init(t: PitchTable, hide_when: Callable) -> void:
	table = t
	hidden = hide_when
	name = "PitchCard"
	layer = 5


func _ready() -> void:
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiKit.theme()
	add_child(_root)
	_card = UiKit.panel(UiKit.PAPER, 22, 6, 16)
	_card.custom_minimum_size.x = WIDTH
	_card.visible = false
	_root.add_child(_card)
	show_table()


func showing() -> bool:
	return table.plays(table.me())


func _process(delta: float) -> void:
	visible = not hidden.call()
	_in = move_toward(_in, 1.0 if showing() else 0.0, delta / SLIDE)
	_card.visible = _in > 0.0
	if not _card.visible:
		return
	if _in < 1.0 or not showing():
		_place()
	# Umbrochene Texte kennen ihre Höhe erst, wenn die Breite steht
	if _card.size.y > _card.get_combined_minimum_size().y + 1.0:
		_card.reset_size()
	if _time:
		_show_time()


func _place() -> void:
	_card.position = Vector2(_root.size.x - (WIDTH + EDGE) * ease(_in, 0.4) + EDGE * (1.0 - _in), TrainingBar.TOP + TrainingBar.HEIGHT + 14.0)


func _show_time() -> void:
	var left := table.clock
	var hurry := left <= PitchTable.HURRY_S
	_time.text = str(ceili(left))
	_time.add_theme_color_override("font_color", UiKit.RED if hurry else UiKit.INK)
	_time.pivot_offset = _time.size * 0.5
	_time.scale = Vector2.ONE * (1.0 + (0.18 * maxf(0.0, 1.0 - fposmod(-left, 1.0) * 3.0) if hurry else 0.0))
	_bar.fraction = left / PitchRound.DRAW_S
	_bar.fill = UiKit.CORAL if hurry else UiKit.MINT


## Stand neu aufbauen. Kommt nur, wenn sich etwas getan hat.
func show_table() -> void:
	if _card == null or not showing():
		return
	if _body:
		_card.remove_child(_body)
		_body.queue_free()
	_time = null
	_body = UiKit.vbox(9, [_head()])
	match table.stage():
		S.LOBBY:
			_body.add_child(UiKit.para(table.tr("One draws, the others guess. No talking with your hands!"), 14))
		S.READY:
			_add_ready()
		S.DRAW:
			_bar = UiKit.bar(1.0, UiKit.MINT, 12)
			_body.add_child(_bar)
			_show_time()
			if table.draws(table.me()):
				_body.add_child(_word_box(table.tr("Draw this"), UiKit.BUTTER_BG, table.tr("No letters, no numbers!")))
			else:
				_add_options()
		S.REVEAL:
			_body.add_child(_word_box(table.tr("It was"), UiKit.MINT_BG if not (table.seen.solved as Array).is_empty() else UiKit.CORAL_BG))
		S.OVER:
			_add_verdict()
	_body.add_child(UiKit.rule())
	_add_players()
	_body.add_child(_hint())
	_card.add_child(_body)
	_pass_through(_card)
	_card.reset_size()
	_place()
	var missed: int = (table.seen.get("wrong", []) as PackedInt32Array).size() if table.seen.has("wrong") else 0
	if missed > _missed:
		UiKit.deny(_card)
	_missed = missed


func _head() -> Control:
	var sub := table.tr("Who's in?")
	if table.live():
		sub = table.tr("Round %d of %d") % [table.seen.round, table.seen.rounds]
	elif table.stage() == S.OVER:
		sub = table.tr("Final score")
	var row := UiKit.hbox(12, [UiKit.icon_tile("marker-blue", UiKit.SKY_BG, 42),
		UiKit.expand(UiKit.vbox(0, [UiKit.caps(table.tr("Pitch & Guess")), UiKit.line(sub, 18)]))])
	if table.stage() == S.DRAW:
		_time = UiKit.mono("", 30)
		_time.custom_minimum_size.x = 44
		_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(_time)
	return row


func _add_ready() -> void:
	if table.draws(table.me()):
		_body.add_child(_word_box(table.tr("You draw"), UiKit.BUTTER_BG, table.tr("Quick, to the board!")))
		return
	var who: int = table.seen.drawer
	_body.add_child(UiKit.put(UiKit.card(UiKit.CREAM, 14, 2, 10), UiKit.hbox(12, [UiKit.BlobFace.new(table.color_of(who), 40),
		UiKit.expand(UiKit.vbox(0, [UiKit.line(table.tr("%s draws") % table.name_of(who), 18), UiKit.para(table.tr("Eyes on the board!"), 14)]))])))


## Der Begriff, groß genug für einen Blick aus dem Augenwinkel.
func _word_box(caption: String, bg: Color, note := "") -> Control:
	var word := UiKit.title(table.tr(table.seen.word), 27)
	word.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	word.custom_minimum_size.x = WIDTH - 32 - 28
	return UiKit.put(UiKit.card(bg, 14, 2, 12), UiKit.vbox(1, [UiKit.caps(caption), word, UiKit.para(note, 13) if note != "" else null]))


func _add_options() -> void:
	var seen := table.seen
	var wrong: Variant = seen.get("wrong", [])
	var open := table.may_guess()
	var solved: bool = table.me() in seen.solved
	for i in (seen.options as PackedStringArray).size():
		var bad: bool = i in wrong
		var hit := solved and i == table.last_guess
		var row := UiKit.card(UiKit.MINT_BG if hit else UiKit.BUTTER_BG if i == table.picked else UiKit.PAPER if open and not bad else UiKit.CREAM, 11, 2, 5)
		var text := UiKit.line(table.tr(seen.options[i]), 17, UiKit.INK if open and not bad or hit else UiKit.SOFT)
		if bad:
			text.draw.connect(func() -> void:
				var wide := UiKit.font(&"bold").get_string_size(text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
				text.draw_line(Vector2(-3, text.size.y * 0.55), Vector2(minf(wide + 3.0, text.size.x), text.size.y * 0.5), UiKit.RED, 2.5, true))
		row.add_child(UiKit.hbox(10, [_key(str(i + 1), bad or not open and not hit), UiKit.expand(text),
			UiKit.icon("check", 20) if hit else UiKit.icon("close", 18) if bad else null]))
		_body.add_child(row)
	if solved:
		_add_pill(table.tr("Got it!"), &"ok", "check", 14)
	elif table.me() in seen.out:
		_add_pill(table.tr("Out of tries"), &"alarm", "", 14)
	elif (wrong as PackedInt32Array).size() > 0 if seen.has("wrong") else false:
		_add_pill(table.tr("Last try, half the points"), &"warn", "", 14)


func _add_pill(text: String, tone: StringName, icon: String, size: int) -> void:
	var p := UiKit.pill(text, tone, icon, size)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_body.add_child(p)


## Taste wie auf der Tastatur
func _key(text: String, faint := false) -> Control:
	var l := UiKit.mono(text, 16, UiKit.SOFT if faint else UiKit.PAPER)
	l.custom_minimum_size = Vector2(28, 28)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return UiKit.framed(UiKit.box(UiKit.SAND if faint else UiKit.INK, 8, 0, UiKit.INK, 0, 0), l)


func _add_verdict() -> void:
	var rank := table.fest.verdict()
	_body.add_child(UiKit.put(UiKit.card([UiKit.LILAC_BG, UiKit.SKY_BG, UiKit.MINT_BG, UiKit.BUTTER_BG][rank], 14, 2, 12), UiKit.vbox(1, [
		UiKit.caps(table.tr("The investors say")), UiKit.title(table.tr(PitchFest.VERDICTS[rank]), 25)])))


func _add_players() -> void:
	var seen := table.seen
	var order: Array = table.players().duplicate()
	if table.stage() != S.LOBBY:
		order.sort_custom(func(a: int, b: int) -> bool: return seen.scores.get(a, 0) > seen.scores.get(b, 0))
	for p: int in order:
		var gain: int = seen.get("gains", {}).get(p, 0)
		var mark := ""
		if table.stage() == S.OVER:
			mark = "crown" if p in seen.winners else ""
		elif table.draws(p):
			mark = "marker-blue"
		elif p in seen.get("solved", []):
			mark = "check"
		elif p in seen.get("out", []):
			mark = "close"
		_body.add_child(UiKit.hbox(8, [UiKit.BlobFace.new(table.color_of(p), 26),
			UiKit.expand(UiKit.line(table.name_of(p), 16)), UiKit.icon(mark, 20) if mark != "" else null,
			UiKit.tag("+%d" % gain, &"ok") if gain > 0 else null,
			UiKit.mono(str(seen.scores.get(p, 0)), 18) if table.stage() != S.LOBBY else null]))


func _hint() -> Control:
	var text := ""
	if table.leaving():
		text = table.tr("X again: Leave the game")
	elif table.stage() == S.REVEAL or table.live() and not table.draws(table.me()) and not table.may_guess():
		text = table.tr("X: Leave")
	elif table.live():
		text = table.tr("LMB: Draw · X: Leave") if table.draws(table.me()) else table.tr("1–6: Guess · X: Leave")
	elif table.players().size() < 2:
		text = table.tr("Waiting for a second player · X: Leave")
	else:
		text = table.tr("X: Play again") if table.stage() == S.OVER else table.tr("X: Start")
	var l := KeyText.follow(UiKit.para("", 13, UiKit.RED if table.leaving() else UiKit.SOFT, &"bold"), text)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## Die Karte darf keine Klicks schlucken
func _pass_through(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in c.get_children():
		if child is Control:
			_pass_through(child)
