class_name LoadingScreen
extends Control
## Ladebildschirm im Stil „Soft Toy Tech“: Nachthimmel mit Punktraster, Fortschrittsbalken,
## hüpfender Blob und wechselnde Tipps. Der Fortschritt ist geschätzt: Er läuft auf ein Ziel zu,
## das der Aufrufer mit set_target() setzt, und springt bei finish() auf 100 %. Den Aufbau der Welt schätzt
## er nach der Dauer beim letzten Mal (begin_build). Dabei steht das Spiel still und nichts wird neu
## angeordnet: Alle Tipps und Schritte liegen deshalb fertig übereinander und werden nur ein- und
## ausgeblendet, Balken und Prozentzahl malt paint_now() direkt.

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
const BUILD_S := 18.0          ## geschätzter Aufbau beim allerersten Mal
const BUILT := 0.97            ## so weit füllt der Aufbau den Balken
const GRID := 80.0             ## Abstand der Punkte im Hintergrund

var progress := 0.0
var target := 0.7
var detail := ""

var _bar: UiKit.Bar
var _blob: UiKit.BlobFace
var _bar_holder: Control
var _dots: Control
var _steps: Array[Control] = []
var _tips: Array[Control] = []
var _pct_label: Label
var _detail_label: Label
var _tip := 0
var _tip_t := 0.0
var _t := 0.0
var _done := false
var _build_from := -1.0        ## Fortschritt zu Beginn des Aufbaus, -1 = gerade keiner
var _build_t := 0.0
var _build_s := BUILD_S


func _init(blob_color := UiKit.BLOBS[1]) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiKit.theme()
	_tip = randi() % TIPS.size()
	_build(blob_color)


func _build(blob_color: Color) -> void:
	_dots = Control.new()
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots.draw.connect(_draw_dots)
	add_child(_dots)
	resized.connect(func() -> void: _dots.size = size + Vector2.ONE * GRID * 2.0)   # ohne Größe zeichnet Godot sie nicht
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var col := UiKit.vbox(30)
	col.custom_minimum_size.x = BAR_W
	center.add_child(col)

	var head := UiKit.logo_head(64, 44, -12, 18)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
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

	var steps := MarginContainer.new()
	for text: String in STEPS:
		_steps.append(UiKit.label(tr(text), 20, UiKit.PAPER, &"bold"))
		steps.add_child(_steps[-1])
	_pct_label = UiKit.mono("100%", 18, UiKit.NEON)
	_pct_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(UiKit.hbox(12, [UiKit.expand(steps), _pct_label]))

	# Tipp-Karte
	var card := UiKit.panel(UiKit.PAPER, 22, 6, 20)
	var stack := MarginContainer.new()
	for i in TIPS.size():
		var text := UiKit.para(tr(TIPS[i][2]), 22, UiKit.INK, &"title")
		text.custom_minimum_size.x = BAR_W - 160
		_tips.append(UiKit.hbox(18, [UiKit.icon_tile(TIPS[i][1], UiKit.BUTTER_BG, 64, 16), UiKit.expand(UiKit.vbox(6, [
			UiKit.hbox(8, [UiKit.expand(UiKit.caps(tr(TIPS[i][0]), UiKit.CORAL, 13)), UiKit.mono("%d / %d" % [i + 1, TIPS.size()], 13, UiKit.SOFT)]),
			text]))]))
		stack.add_child(_tips[-1])
	card.add_child(stack)
	col.add_child(card)

	_detail_label = UiKit.mono("", 13, UiKit.MUTE)
	_detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_detail_label)
	_pick(_tips, _tip)
	_pick(_steps, 0)


func set_target(v: float, text := "") -> void:
	target = clampf(v, 0.0, 0.97)
	if text != "":
		detail = text


## Jetzt entsteht die Welt. Danach finish() aufrufen.
func begin_build() -> void:
	_build_from = progress
	_build_t = 0.0
	_build_s = maxf(1.0, float(PlayerProfile.value(PlayerProfile.open(), "build_s", BUILD_S))) if PlayerProfile.open() else BUILD_S


## Lädt auf 100 % und meldet sich danach mit finished.
func finish() -> void:
	if _build_from >= 0.0:
		_build_from = -1.0
		PlayerProfile.save({"build_s": snappedf(_build_t, 0.1)})
	_done = true
	target = 1.0


## Anteil des Aufbaus nach t Sekunden, wenn er zuletzt expected Sekunden gedauert hat: gleichmäßig bis
## 80 %, danach immer langsamer, damit der Balken nie steht und nie zu früh voll ist.
static func share(t: float, expected: float) -> float:
	var x := t / expected
	return x if x < 0.8 else 1.0 - 0.2 * exp((0.8 - x) / 0.2)


static func _pick(list: Array[Control], shown: int) -> void:
	for i in list.size():
		list[i].modulate = Color(1, 1, 1, 1 if i == shown else 0)


func _process(delta: float) -> void:
	# Das Bild nach dem Aufbau hat Sekunden gedauert; Balken und Blob sollen trotzdem nicht springen
	_advance(minf(delta, 0.1))
	_pct_label.text = _percent()
	_detail_label.text = detail


## Ein Bild mitten im Aufbau (BuildPulse): Bis er fertig ist, ordnet und malt Godot selbst nichts neu.
func paint_now(delta: float) -> void:
	_build_t += delta
	_advance(delta)
	_bar.paint_now()
	for c: Control in [_blob, _dots]:
		RenderingServer.canvas_item_set_transform(c.get_canvas_item(), c.get_transform())
	var rid := _pct_label.get_canvas_item()
	var font := _pct_label.get_theme_font(&"font")
	var font_size := _pct_label.get_theme_font_size(&"font_size")
	RenderingServer.canvas_item_clear(rid)
	font.draw_string(rid, Vector2(0.0, (_pct_label.size.y - font.get_height(font_size)) * 0.5 + font.get_ascent(font_size)), _percent(),
		HORIZONTAL_ALIGNMENT_RIGHT, _pct_label.size.x, font_size, UiKit.NEON)


func _percent() -> String:
	return "%d%%" % roundi(progress * 100.0)


func _advance(delta: float) -> void:
	_t += delta
	# Fortschritt nähert sich dem Ziel, am Ende zügig
	var speed := 2.5 if _done else 0.6
	if _build_from >= 0.0:
		progress = lerpf(_build_from, BUILT, share(_build_t, _build_s))
	else:
		progress = move_toward(progress, target, delta * speed * maxf(0.08, target - progress + 0.05))
	if _done and progress >= 0.999:
		progress = 1.0
		_done = false
		finished.emit()
	_bar.fraction = progress
	_pick(_steps, mini(int(progress * STEPS.size()), STEPS.size() - 1))
	# Blob hüpft über der Balkenspitze
	var hop := absf(sin(_t * 6.0))
	_blob.position = Vector2(clampf(BAR_W * progress - 26.0, 0.0, BAR_W - 52.0), 2.0 - hop * 14.0)
	_blob.scale = Vector2(1.0 + (1.0 - hop) * 0.08, 1.0 - (1.0 - hop) * 0.08)
	_blob.pivot_offset = Vector2(26, 52)
	_tip_t += delta
	if _tip_t > TIP_TIME:
		_tip_t = 0.0
		_tip = (_tip + 1) % TIPS.size()
		_pick(_tips, _tip)
	_dots.position = Vector2.ONE * (fmod(_t * 6.0, GRID) - GRID)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiKit.NIGHT)


## Ein Raster größer als der Bildschirm, das langsam wandert.
func _draw_dots() -> void:
	for x in ceili(size.x / GRID) + 2:
		for y in ceili(size.y / GRID) + 2:
			_dots.draw_circle(Vector2(x, y) * GRID, 2.0, UiKit.NIGHT3)
