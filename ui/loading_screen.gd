class_name LoadingScreen
extends Control
## Ladebildschirm im Stil „Soft Toy Tech“: Nachthimmel mit Punktraster, Fortschrittsbalken,
## hüpfender Blob und wechselnde Tipps. Der Fortschritt ist geschätzt: Er läuft auf ein Ziel zu,
## das der Aufrufer mit set_target() setzt, und springt bei finish() auf 100 %.

signal finished

const TIPS: Array[Array] = [
	["Tip", "temperature", "GPUs slow down above 30 °C. Above 45 °C, the fire brigade slows you down."],
	["Company news", "water-usage", "Rerouting cooling water from the village well. The frogs have been informed."],
	["Company news", "greenwashing", "Relabeling waste heat as “district heating”…"],
	["Company news", "greenwashing", "Rounding the sustainability report up to 100% green*…"],
	["Tip", "seed-offer", "Henrike Hebel doesn't read pitch decks. She reads your MRR."],
	["Tip", "new-candidate", "Your old uni friend works for equity and pizza. Mostly pizza."],
	["Tip", "checkpoint", "A checkpoint at 50% is enough to release. Users will call it a beta."],
	["Tip", "power-price", "Power is cheapest after 23:00. Train at night, sleep never."],
]
const STEPS := ["Plugging in servers…", "Untangling cables…", "Warming up the GPUs…", "Asking the neighbors for an extension cord…"]
const TIP_TIME := 4.5
const BAR_W := 760.0

var progress := 0.0
var target := 0.7
var detail := ""

var _bar: UiKit.Bar
var _blob: UiKit.BlobFace
var _bar_holder: Control
var _step_label: Label
var _pct_label: Label
var _tip_tag: Label
var _tip_icon: TextureRect
var _tip_text: Label
var _tip_count: Label
var _detail_label: Label
var _tip := 0
var _tip_t := 0.0
var _t := 0.0
var _done := false


func _init(blob_color := UiKit.BLOBS[1]) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiKit.theme()
	_tip = randi() % TIPS.size()
	_build(blob_color)


func _build(blob_color: Color) -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var col := UiKit.vbox(30)
	col.custom_minimum_size.x = BAR_W
	center.add_child(col)

	# Logo und Titel
	var head := UiKit.hbox(18)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	var logo := TextureRect.new()
	logo.texture = load("res://assets/icon/icon.svg")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(64, 64)
	head.add_child(logo)
	var title := UiKit.label(tr("Scale with\nFriends"), 44, UiKit.PAPER, &"title")
	title.add_theme_constant_override("line_spacing", -12)
	head.add_child(title)
	col.add_child(head)

	# Balken mit hüpfendem Blob darüber
	_bar_holder = Control.new()
	_bar_holder.custom_minimum_size = Vector2(BAR_W, 24 + 56)
	col.add_child(_bar_holder)
	_bar = UiKit.bar(0.0, UiKit.MINT, 24)
	_bar.position = Vector2(0, 56)
	_bar.track = UiKit.NIGHT3
	_bar.size = Vector2(BAR_W, 24)
	_bar_holder.add_child(_bar)
	_blob = UiKit.BlobFace.new(blob_color, 52)
	_bar_holder.add_child(_blob)

	var row := UiKit.hbox(12)
	_step_label = UiKit.label(tr(STEPS[0]), 20, UiKit.PAPER, &"bold")
	_step_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_step_label)
	_pct_label = UiKit.mono("0%", 18, UiKit.NEON)
	row.add_child(_pct_label)
	col.add_child(row)

	# Tipp-Karte
	var card := UiKit.panel(UiKit.PAPER, 22, 6, 20)
	var h := UiKit.hbox(18)
	var tile := UiKit.icon_tile(TIPS[_tip][1], UiKit.BUTTER_BG, 64, 16)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tip_icon = tile.get_child(0) as TextureRect
	h.add_child(tile)
	var v := UiKit.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := UiKit.hbox(8)
	_tip_tag = UiKit.caps("", UiKit.CORAL, 13)
	_tip_tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_tip_tag)
	_tip_count = UiKit.mono("", 13, UiKit.SOFT)
	top.add_child(_tip_count)
	v.add_child(top)
	_tip_text = UiKit.label("", 22, UiKit.INK, &"title")
	_tip_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_text.custom_minimum_size.x = BAR_W - 160
	v.add_child(_tip_text)
	h.add_child(v)
	card.add_child(h)
	col.add_child(card)

	_detail_label = UiKit.mono("", 13, UiKit.MUTE)
	_detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_detail_label)
	_show_tip()


func set_target(v: float, text := "") -> void:
	target = clampf(v, 0.0, 0.97)
	if text != "":
		detail = text


## Lädt auf 100 % und meldet sich danach mit finished.
func finish() -> void:
	_done = true
	target = 1.0


func _show_tip() -> void:
	var t: Array = TIPS[_tip]
	_tip_tag.text = tr(t[0]).to_upper()
	_tip_text.text = tr(t[2])
	_tip_count.text = "%d / %d" % [_tip + 1, TIPS.size()]
	if _tip_icon:
		_tip_icon.texture = UiKit.icon_tex(t[1])


func _process(delta: float) -> void:
	_t += delta
	# Fortschritt nähert sich dem Ziel, am Ende zügig
	var speed := 2.5 if _done else 0.6
	progress = move_toward(progress, target, delta * speed * maxf(0.08, target - progress + 0.05))
	if _done and progress >= 0.999:
		progress = 1.0
		_done = false
		finished.emit()
	_bar.fraction = progress
	_bar.queue_redraw()
	_pct_label.text = "%d%%" % roundi(progress * 100.0)
	_step_label.text = tr(STEPS[mini(int(progress * STEPS.size()), STEPS.size() - 1)])
	_detail_label.text = detail
	# Blob hüpft über der Balkenspitze
	var hop := absf(sin(_t * 6.0))
	_blob.position = Vector2(clampf(BAR_W * progress - 26.0, 0.0, BAR_W - 52.0), 2.0 - hop * 14.0)
	_blob.scale = Vector2(1.0 + (1.0 - hop) * 0.08, 1.0 - (1.0 - hop) * 0.08)
	_blob.pivot_offset = Vector2(26, 52)
	_tip_t += delta
	if _tip_t > TIP_TIME:
		_tip_t = 0.0
		_tip = (_tip + 1) % TIPS.size()
		_show_tip()
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiKit.NIGHT)
	var off := fmod(_t * 6.0, 80.0)
	var x := -80.0 + off
	while x < size.x + 80.0:
		var y := -80.0 + off
		while y < size.y + 80.0:
			draw_circle(Vector2(x, y), 2.0, UiKit.NIGHT3)
			y += 80.0
		x += 80.0
