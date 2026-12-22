class_name BenchCard
extends CanvasLayer
## Zeugnis eines fertig trainierten Modells: Qualität mit Urteil, woraus sie sich zusammensetzt, und
## die Benchmarks gegen den stärksten Konkurrenten. Schiebt sich rechts herein und geht von selbst
## wieder; sie hält niemanden auf. Solange blocked() wahr ist (Laptop, Minigame), wartet sie.

const WIDTH := 392
const EDGE := 24
const SHOW_TIME := 16.0
const SLIDE := 0.35
## Zeit zwischen zwei Balken, die sich füllen
const STEP := 0.22

var blocked := func() -> bool: return false
var _queue: Array = []      ## Zeugnisse, die noch dran sind
var _card: Control
var _age := 0.0
var _bars: Array = []       ## [{"bar", "score", "row", "lead", "done"}]


func _init() -> void:
	name = "BenchCard"
	layer = 5


## Nimmt das Ergebnis aus dem Ereignis training_done (GameSim.training_result) auf.
func add(result: Dictionary) -> void:
	var d := BenchView.report(result)
	if not d.is_empty():
		_queue.append(d)


func is_showing() -> bool:
	return _card != null


func _process(delta: float) -> void:
	var wait: bool = blocked.call()
	visible = not wait
	if wait:
		return
	if _card == null:
		if not _queue.is_empty():
			_open(_queue.pop_front())
		return
	_age += delta
	var into := clampf(_age / SLIDE, 0.0, 1.0)
	var out := clampf((_age - SHOW_TIME) / SLIDE, 0.0, 1.0)
	if _age < SLIDE:
		_card.reset_size()   # umbrochene Texte kennen ihre Höhe erst, wenn die Breite steht
	_card.position.x = _card.get_parent_control().size.x - WIDTH - EDGE + (ease(1.0 - into, 2.5) + ease(out, 2.5)) * (WIDTH + EDGE + 20.0)
	_fill_bars()
	if out >= 1.0:
		_card.get_parent().queue_free()
		_card = null


func _fill_bars() -> void:
	for i in _bars.size():
		var b: Dictionary = _bars[i]
		var t := clampf((_age - SLIDE - i * STEP) / 0.6, 0.0, 1.0)
		b.bar.fraction = float(b.score) / 100.0 * ease(t, 0.35)
		if t >= 1.0 and not b.done:
			b.done = true
			b.mark.modulate.a = 1.0
			if b.lead:
				Sfx.play("coin", null, -10.0, 1.0 + 0.06 * i)


func _open(d: Dictionary) -> void:
	_age = 0.0
	_bars.clear()
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.theme()
	add_child(root)
	_card = _build(d)
	root.add_child(_card)
	_card.reset_size()
	_card.position = Vector2(root.size.x + 20.0, TrainingBar.TOP + TrainingBar.HEIGHT + 14.0)
	_pass_through(root)
	Sfx.play("ui_open", null, -6.0)


## Die Karte darf keine Klicks schlucken
func _pass_through(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in c.get_children():
		if child is Control:
			_pass_through(child)


func _build(d: Dictionary) -> Control:
	var v := UiKit.vbox(9, [
		UiKit.hbox(12, [UiKit.icon_tile("app-models", UiKit.LILAC_BG, 44),
			UiKit.expand(UiKit.vbox(0, [UiKit.caps(Fmt.t("Training finished")), UiKit.line(d.name, 20)])),
			UiKit.vbox(0, [OsUi.right(UiKit.title(d.quality_text, 26)),
				OsUi.right(UiKit.label(d.delta_text, 12, UiKit.SOFT, &"bold")) if d.delta_text != "" else null])]),
		UiKit.pill(d.verdict, d.tone, "", 14),
		UiKit.flow(6, (d.parts as Array).map(func(p: Dictionary) -> Control:
			return UiKit.tag("%s %s" % [p.label, p.text], p.tone))),
		UiKit.rule()])
	for r: Dictionary in d.rows:
		v.add_child(_row(r))
	v.add_child(UiKit.rule())
	v.add_child(UiKit.para(d.note, 13, UiKit.INK, &"bold"))
	var card := UiKit.panel(UiKit.PAPER, 22, 6, 16)
	card.custom_minimum_size.x = WIDTH
	card.add_child(v)
	return card


func _row(r: Dictionary) -> Control:
	var mark := UiKit.hbox(5, [UiKit.icon("crown", 16) if r.lead else null,
		UiKit.mono("%s · %s" % [r.score_text, r.rank_text], 13)])
	mark.modulate.a = 0.0
	var bar := UiKit.bar(0.0, UiKit.BUTTER if r.lead else UiKit.LILAC, 11, [float(r.best) / 100.0])
	_bars.append({"bar": bar, "score": r.score, "lead": r.lead, "mark": mark, "done": false})
	return UiKit.vbox(2, [
		UiKit.spread([UiKit.label(r.name, 14, UiKit.INK, &"bold"), UiKit.label(r.best_text, 12, UiKit.SOFT)], [mark]), bar])
