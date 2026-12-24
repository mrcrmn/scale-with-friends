class_name MinigameOverlay
extends Control
## Bildschirm-Overlay für ein Einbau-Minigame. Die Logik (MinigameLogic) rechnet,
## dieses Control sammelt nur Eingaben und zeichnet den Zustand.
## Mit bot_skill >= 0 spielt ein simulierter Spieler (für --autotest).

signal finished(result: MinigameResult)
signal aborted

const PANEL_SIZE := Vector2(620, 520)
const STAGE_SIZE := Vector2(560, 320)
const RESULT_TIME := 1.8
const SERVER_FACE := Vector2(400, 73)     ## Blende ohne Bild (2 HE)
const FACE_Y := 128.0                     ## Mitte der Serverblende auf der Bühne
const FACE_SCALE := 833.0                 ## Pixel der Bühne je Meter Gehäuse
const FACE_MAX_HEIGHT := 158.0            ## höher wird eine Blende nicht gezeigt
const RACK_VIEW := 105.0                  ## halbe Höhe des Rack-Ausschnitts

var logic: MinigameLogic
var kind: StringName
var title := ""
var bot_skill := -1.0
## Wird jeden Schritt gefragt; false bricht ab (z. B. Server losgelassen, umgefallen)
var valid := Callable()
## Die Karte, die eingesetzt wird; ihr Modell erscheint im Minigame. Ohne Angabe eine gezeichnete.
var card: ItemData
var _portrait: CardPortrait

var input := MinigameInput.new()
var _result: MinigameResult
var _result_t := 0.0
var _shake := 0.0
var _flash := Color(0, 0, 0, 0)
var _t := 0.0

var _panel: PanelContainer
var _title: Label
var _phase: Label
var _stage: Control
var _bar: ProgressBar
var _hint: Label
var _face: ServerFace


func _init(game: MinigameLogic, game_kind: StringName, game_title: String) -> void:
	logic = game
	kind = game_kind
	title = game_title
	name = "Minigame"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiTheme.make()
	logic.event.connect(_on_event)


## Welcher Server eingebaut wird: Seine Blende ist im Minigame zu sehen.
func show_server(hw: HardwareData) -> void:
	_face = ServerFace.new(hw)
	add_child(_face)


func _ready() -> void:
	if card:
		_portrait = CardPortrait.new(card)
		add_child(_portrait)
	var dim := ColorRect.new()
	dim.color = Color(Palette.INK, 0.28)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = PANEL_SIZE
	center.add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_panel.add_child(v)
	_title = _label(title, 26)
	v.add_child(_title)
	_phase = _label("", 18, Palette.INK.lightened(0.3))
	v.add_child(_phase)
	_stage = Control.new()
	_stage.custom_minimum_size = STAGE_SIZE
	_stage.draw.connect(_draw_stage)
	v.add_child(_stage)
	_bar = ProgressBar.new()
	_bar.max_value = 1.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 16)
	_bar.add_theme_stylebox_override("background", UiTheme.box(Palette.CREAM, 8, 0))
	_bar.add_theme_stylebox_override("fill", UiTheme.box(Palette.PCB, 8, 0))
	v.add_child(_bar)
	_hint = _label("", 17)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_hint)
	v.add_child(KeyText.follow(_label("", 14, Palette.INK.lightened(0.45)), tr("Esc: cancel")))
	_refresh()


func _label(text: String, size: int, color := Palette.INK) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


# ---------------------------------------------------------------------------
# Eingabe und Ablauf
# ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if _result != null:
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause") or PadMap.pressed(event, "drop"):
		get_viewport().set_input_as_handled()
		_abort()
		return
	if bot_skill >= 0.0:
		return
	if event is InputEventMouseMotion:
		input.add_mouse((event as InputEventMouseMotion).relative)
	elif event.is_action_pressed("use") or PadMap.pressed(event, "jump"):
		input.press()
	elif event.is_action_pressed("rotate_left"):
		input.rotate(-1)
	elif event.is_action_pressed("rotate_right"):
		input.rotate(1)
	elif event.is_action_pressed("interact") or event.is_action_pressed("drop") or event.is_action_pressed("jump"):
		pass
	else:
		return
	get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	_t += delta
	_shake = maxf(0.0, _shake - delta * 3.0)
	_flash.a = maxf(0.0, _flash.a - delta * 2.5)
	if _result != null:
		_result_t -= delta
		if _result_t <= 0.0:
			set_physics_process(false)
			finished.emit(_result)
		return
	if valid.is_valid() and not valid.call():
		_abort()
		return
	var inp: Dictionary
	if bot_skill >= 0.0:
		inp = logic.bot_input(bot_skill)
	else:
		var stick := PadLook.shape(InputDevice.shared().right_stick())
		input.held = Input.is_action_pressed("use") or InputDevice.on_pad() and Input.is_action_pressed("jump")
		input.keys = Input.get_vector("move_left", "move_right", "move_back", "move_forward") + Vector2(stick.x, -stick.y)
		inp = input.take(delta)
	logic.step(delta, inp)
	if logic.is_done():
		_result = logic.result()
		_result_t = RESULT_TIME if bot_skill < 0.0 else 0.4
	_refresh()


func _abort() -> void:
	if _result != null or not is_physics_processing():
		return
	set_physics_process(false)
	Sfx.play("squeak", null, -6.0, 0.8)
	aborted.emit()


func _refresh() -> void:
	if _phase == null:
		return
	if _result != null:
		_phase.text = tr("Done")
		var notes := PackedStringArray()
		for n: String in _result.notes:
			notes.append(tr(n))
		_hint.text = "  ".join(notes) if not notes.is_empty() else tr("Clean work!")
		_bar.value = 1.0
	else:
		_phase.text = tr(logic.phase_name())
		_hint.text = KeyText.show(tr(logic.hint()))
		_bar.value = logic.progress()
	_stage.queue_redraw()


func _on_event(what: String) -> void:
	match what:
		"jam":
			Rumble.thump()
			_shake = 1.0
			_flash = Color(Palette.LED_RED, 0.5)
			Sfx.play("thud", null, -4.0, 0.7)
		"slip", "wrong":
			_shake = 0.6
			_flash = Color(Palette.LED_RED, 0.4)
			Sfx.play("squeak" if what == "slip" else "fail", null, -6.0)
		"screw":
			Sfx.play("drill", null, -6.0, 1.0 + 0.1 * randf())
			Rumble.drill((logic as ServerSlideLogic).driving)
		"rotate":
			Sfx.play("click", null, -2.0)
			Rumble.tick()
		"click":
			_seated()
		"done":
			_flash = Color(Palette.LED_GREEN, 0.5)
			var score := logic.result().score
			Sfx.play("success" if score >= 60.0 else "fail", null, -3.0)


## Etwas sitzt (Server, Schraube, Karte): Funken genau dort und ein kleiner Ruck.
func _seated() -> void:
	_shake = maxf(_shake, 0.35)
	var to_screen := _stage.get_global_transform()
	var server := logic as ServerSlideLogic
	if server == null:
		Fx.snap(to_screen * Vector2(_stage.size.x * 0.5, 190.0), "gpu_in")
	elif server.screws_done > 0:
		Fx.screw(to_screen * _screw_at(server.screws_done - 1))
	else:
		Fx.reset_screws()
		Fx.snap(to_screen * Vector2(_stage.size.x * 0.5, FACE_Y), "latch")
	Rumble.thump()   # nach dem Wackeln, das sonst seinen eigenen, schwächeren Stoß schickt


# ---------------------------------------------------------------------------
# Zeichnen
# ---------------------------------------------------------------------------

func _draw_stage() -> void:
	var s := _stage
	var r := Rect2(Vector2.ZERO, s.size)
	s.draw_style_box(UiTheme.box(Palette.CREAM.lightened(0.35), 20, 0), r)
	var shake := Vector2(sin(_t * 70.0), cos(_t * 53.0)) * 7.0 * _shake
	s.draw_set_transform(shake)
	if logic is ServerSlideLogic:
		_draw_server(s, logic as ServerSlideLogic)
	elif logic is GpuInsertLogic:
		_draw_gpu(s, logic as GpuInsertLogic)
	s.draw_set_transform(Vector2.ZERO)
	if _flash.a > 0.0:
		s.draw_style_box(UiTheme.box(_flash, 20, 0), r)
	if _result != null:
		_draw_result(s, r)


func _draw_result(s: Control, r: Rect2) -> void:
	s.draw_style_box(UiTheme.box(Color(Palette.WHITE, 0.88), 20, 0), r)
	var font := get_theme_default_font()
	var score := _result.score
	var col := Palette.PCB.darkened(0.2) if score >= 80.0 else (Palette.TAPE.darkened(0.25) if score >= 60.0 else Palette.LED_RED.darkened(0.2))
	var big := "%s · %d %%" % [tr(QualityScore.grade(score)), roundi(score)]
	s.draw_string(font, Vector2(0, r.size.y * 0.45), big, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 54, col)
	var sub := tr("Failure rate ×%.2f") % _result.failure_multiplier()
	if _result.damaged:
		sub = tr("Damaged!") + " " + sub
	s.draw_string(font, Vector2(0, r.size.y * 0.45 + 46), sub, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, Palette.INK)


## Zeitbalken: grüne Zone in der Mitte, Zeiger pendelt hin und her.
func _draw_timing(s: Control, center: Vector2, ring: float, zone: float, wide := 3.0) -> void:
	var w := 440.0
	var bar := Rect2(center - Vector2(w * 0.5, 14), Vector2(w, 28))
	s.draw_style_box(UiTheme.box(Palette.RACK.lightened(0.55), 14, 0), bar)
	var y := Rect2(center.x - zone * wide * w, bar.position.y, zone * wide * 2.0 * w, 28)
	s.draw_style_box(UiTheme.box(Palette.ZONE, 10, 0), y)
	var g := Rect2(center.x - zone * w, bar.position.y, zone * 2.0 * w, 28)
	s.draw_style_box(UiTheme.box(Palette.LED_GREEN, 10, 0), g)
	var x := bar.position.x + ring * w
	s.draw_line(Vector2(x, bar.position.y - 8), Vector2(x, bar.end.y + 8), Palette.INK, 5.0, true)
	s.draw_circle(Vector2(x, bar.position.y - 10), 7.0, Palette.INK)


func _draw_server(s: Control, g: ServerSlideLogic) -> void:
	var c := Vector2(s.size.x * 0.5, FACE_Y)
	var font := get_theme_default_font()
	var body := _face_rect()
	# Hohe Gehäuse passen nicht in Originalgröße ins Bild: dann rückt die Kamera weiter weg
	var zoom := minf(1.0, FACE_MAX_HEIGHT / body.size.y)
	# Rack-Öffnung von vorn: Rahmen, Schienen, dunkles Fach
	var hole := Vector2(380, body.size.y + 10.0)
	var half := RACK_VIEW / zoom
	s.draw_set_transform(c, 0.0, Vector2.ONE * zoom)
	s.draw_style_box(UiTheme.box(Palette.RACK, 18, 0), Rect2(Vector2(-240, -half), Vector2(480, half * 2.0)))
	s.draw_style_box(UiTheme.box(Palette.RACK.darkened(0.45), 10, 0), Rect2(-hole * 0.5, hole))
	for sx: float in [-1.0, 1.0]:
		var rail := Rect2(Vector2(sx * 207 - 16, 5 - half), Vector2(32, half * 2.0 - 10))
		s.draw_style_box(UiTheme.box(Palette.RACK_RAIL, 8, 0), rail)
		var holes := floori(half / 28.0)
		for i in range(-holes, holes + 1):
			s.draw_circle(Vector2(sx * 214, i * 28), 3.5, Palette.RACK.darkened(0.3))
	if g.phase == ServerSlideLogic.Phase.SLIDE:
		# Der Server schwebt davor: Abweichung als Versatz und Neigung, Nähe als Größe
		var mis := clampf(g.misalignment(), 0.0, 1.5)
		var scale := lerpf(1.3, 1.0, g.depth) * zoom
		var alarm := Color.WHITE.lerp(Palette.LED_RED, clampf(mis - 0.45, 0.0, 0.55) * 1.4)
		var off := Vector2(0, -g.height * 55.0)
		s.draw_set_transform(c + off + Vector2(sin(_t * 70.0), 0) * 7.0 * _shake, g.tilt * 0.32, Vector2.ONE * scale)
		s.draw_style_box(UiTheme.box(Color(Palette.INK, 0.45), 10, 0), Rect2(body.position + Vector2(0, 7), body.size))
		_server_face(s, alarm)
		s.draw_set_transform(Vector2.ZERO)
		# Seitliche Tiefenanzeige
		var bar := Rect2(Vector2(s.size.x - 34, 30), Vector2(14, 200))
		s.draw_style_box(UiTheme.box(Palette.RACK.lightened(0.55), 7, 0), bar)
		s.draw_style_box(UiTheme.box(Palette.PCB, 7, 0), Rect2(bar.position + Vector2(0, bar.size.y * (1.0 - g.depth)), Vector2(14, bar.size.y * g.depth)))
		var who := tr("alone") if g.helpers == 0 else tr("with help")
		s.draw_string(font, Vector2(20, s.size.y - 14), "%d kg · %s" % [roundi(g.weight_kg), who], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK)
		if g.jams > 0:
			s.draw_string(font, Vector2(0, s.size.y - 14), tr("Jammed ×%d") % g.jams, HORIZONTAL_ALIGNMENT_RIGHT, s.size.x - 20, 16, Palette.LED_RED.darkened(0.25))
	else:
		# Eingeschoben: Ohren mit Schraublöchern, darunter der Zeitbalken
		_server_face(s, Color.WHITE)
		s.draw_set_transform(Vector2.ZERO)
		for i in g.screw_count:
			var p := _screw_at(i)
			var done := i < g.screws_done
			var active := i == g.screws_done and g.driving > 0.0
			s.draw_circle(p, 11.0, Palette.RACK_RAIL.darkened(0.2))
			if done:
				s.draw_circle(p, 9.0, Palette.TAPE)
				s.draw_line(p - Vector2(5, 0), p + Vector2(5, 0), Palette.INK, 2.5)
			elif active:
				var a := _t * 25.0
				s.draw_circle(p, 9.0, Palette.TAPE.lerp(Palette.RACK, 0.5))
				s.draw_line(p - Vector2(cos(a), sin(a)) * 6.0, p + Vector2(cos(a), sin(a)) * 6.0, Palette.INK, 2.5)
			else:
				s.draw_circle(p, 6.0, Palette.RACK.darkened(0.4))
		if g.phase == ServerSlideLogic.Phase.SCREW:
			_draw_timing(s, Vector2(c.x, 268), g.ring, g.zone_half())
			if g.tool:
				s.draw_string(font, Vector2(20, s.size.y - 10), (g.tool as ToolData).display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK)


## Mitte der Schraube i auf der Bühne (Rack-Ohren im Maßstab der Blende).
func _screw_at(i: int) -> Vector2:
	var height := _face_rect().size.y
	return Vector2(_stage.size.x * 0.5, FACE_Y) + screw_place(i, (logic as ServerSlideLogic).screw_count, height) * minf(1.0, FACE_MAX_HEIGHT / height)


## Schraube i von n auf den Rack-Ohren, ab Mitte der Blende: abwechselnd links und rechts,
## gleichmäßig über die Höhe des Gehäuses verteilt.
static func screw_place(i: int, count: int, height: float) -> Vector2:
	var rows := ceili(count / 2.0)
	var row := floori(i / 2.0)
	var y := 0.0 if rows < 2 else (float(row) / (rows - 1) - 0.5) * height * 0.8
	return Vector2(-193.0 if i % 2 == 0 else 193.0, y)


## Fläche der Serverblende um den Ursprung, in Pixeln der Bühne.
func _face_rect() -> Rect2:
	return _face.rect(FACE_SCALE) if _face else Rect2(-SERVER_FACE * 0.5, SERVER_FACE)


## Blende von vorn um den Ursprung: ein Bild des echten Modells (ServerFace).
func _server_face(s: Control, tone: Color) -> void:
	if _face:
		s.draw_texture_rect(_face.get_texture(), _face_rect(), false, tone)
	else:
		s.draw_style_box(UiTheme.box(Palette.SERVER_FRONT * tone, 12, 0), _face_rect())


func _draw_gpu(s: Control, g: GpuInsertLogic) -> void:
	var font := get_theme_default_font()
	var c := Vector2(s.size.x * 0.5, 190)
	# Mainboard von schräg oben mit PCIe-Slot
	s.draw_style_box(UiTheme.box(Palette.PCB, 18, 0), Rect2(Vector2(30, 120), Vector2(s.size.x - 60, 160)))
	for i in 9:
		s.draw_line(Vector2(50 + i * 55, 140), Vector2(50 + i * 55, 260), Palette.PCB.darkened(0.12), 2.0)
	var wide := 160.0 if _portrait else 340.0
	var slot := Rect2(c - Vector2(wide * 0.5, 9), Vector2(wide, 18))
	s.draw_style_box(UiTheme.box(Palette.INK, 6, 0), slot)
	var lim := GpuInsertLogic.HIT_LIMIT * 150.0
	if g.phase == GpuInsertLogic.Phase.ALIGN:
		s.draw_line(Vector2(c.x - lim, 128), Vector2(c.x - lim, 270), Color(Palette.WHITE, 0.5), 2.0)
		s.draw_line(Vector2(c.x + lim, 128), Vector2(c.x + lim, 270), Color(Palette.WHITE, 0.5), 2.0)
		var x := g.offset * 150.0
		var lift := (1.0 - g.lower) * (52.0 if _portrait else 120.0)
		var miss := absf(g.offset) > GpuInsertLogic.HIT_LIMIT
		# Schatten auf dem Board zeigt, wo die Karte landen wird
		s.draw_style_box(UiTheme.box(Color(Palette.INK, 0.15 + 0.3 * g.lower), 10, 0), Rect2(c + Vector2(x - wide * 0.5 - 5, -14), Vector2(wide + 10, 28)))
		var scale := lerpf(1.2, 1.0, g.lower)
		s.draw_set_transform(c + Vector2(x, -lift - 50), 0.0, Vector2.ONE * scale)
		var body := Palette.GPU.lerp(Palette.LED_RED, 0.45) if miss and g.lower > 0.35 else Palette.GPU
		_gpu_card(s, body)
		s.draw_set_transform(Vector2.ZERO)
	else:
		s.draw_set_transform(c + Vector2(0, -50))
		_gpu_card(s, Palette.GPU)
		s.draw_set_transform(Vector2.ZERO)
		if g.phase == GpuInsertLogic.Phase.CLIP:
			_draw_timing(s, Vector2(c.x, 40), g.ring, g.zone_half(), 2.0)
		elif g.phase == GpuInsertLogic.Phase.PLUG:
			_draw_plug(s, Vector2(s.size.x - 110, 62), g.orientation)
	if not g.esd_protected:
		var chip := Rect2(Vector2(14, 14), Vector2(170, 30))
		s.draw_style_box(UiTheme.box(Palette.LED_RED, 12, 0), chip)
		s.draw_string(font, chip.position + Vector2(0, 21), tr("⚡ No wrist strap!"), HORIZONTAL_ALIGNMENT_CENTER, chip.size.x, 16, Palette.WHITE)


func _gpu_card(s: Control, body: Color) -> void:
	if _portrait:
		_portrait.paint(s, Vector2(-10, 52), Color.WHITE if body == Palette.GPU else Palette.LED_RED.lightened(0.5))
		return
	s.draw_style_box(UiTheme.box(body.darkened(0.25), 12, 0), Rect2(Vector2(-175, -32), Vector2(350, 72)))
	s.draw_style_box(UiTheme.box(body, 12, 0), Rect2(Vector2(-175, -40), Vector2(350, 72)))
	# Zwei Lüfter mit Schaufeln, dazwischen der gelbe Streifen, links das Slotblech
	for fx: float in [-80.0, 86.0]:
		var hub := Vector2(fx, -4)
		s.draw_circle(hub, 31.0, Palette.RACK_RAIL)
		s.draw_circle(hub, 28.0, Palette.INK)
		for i in 7:
			var a := TAU * i / 7.0
			var blade := PackedVector2Array()
			for p: Vector2 in [Vector2(7, 0.0), Vector2(17, 0.25), Vector2(26, 0.55), Vector2(26, 1.05), Vector2(17, 0.8), Vector2(7, 0.55)]:
				blade.append(hub + Vector2.from_angle(a + p.y) * p.x)
			s.draw_colored_polygon(blade, Palette.SERVER_FRONT)
		s.draw_circle(hub, 9.0, Palette.RACK_RAIL)
		s.draw_circle(hub, 6.0, Palette.TAPE)
	s.draw_colored_polygon(PackedVector2Array([Vector2(-4, -38), Vector2(10, -38), Vector2(5, -4), Vector2(10, 30), Vector2(-4, 30), Vector2(1, -4)]), Palette.TAPE)
	s.draw_style_box(UiTheme.box(Palette.RACK_RAIL.lightened(0.2), 2, 0), Rect2(Vector2(-181, -44), Vector2(8, 84)))
	s.draw_style_box(UiTheme.box(Palette.TAPE, 3, 0), Rect2(Vector2(-150, 32), Vector2(300, 10)))


## Stromstecker: Buchse fest, Stecker dreht sich in 90°-Schritten. Nase oben = richtig.
func _draw_plug(s: Control, at: Vector2, orientation: int) -> void:
	var ok := orientation == 0
	s.draw_style_box(UiTheme.box(Palette.INK, 10, 0), Rect2(at - Vector2(40, 40), Vector2(80, 80)))
	s.draw_style_box(UiTheme.box(Palette.ZONE, 4, 0), Rect2(at + Vector2(-10, -46), Vector2(20, 12)))
	s.draw_set_transform(at, orientation * PI * 0.5)
	var col := Palette.LED_GREEN if ok else Palette.SHOP_SIGN
	s.draw_style_box(UiTheme.box(col, 8, 0), Rect2(Vector2(-30, -30), Vector2(60, 60)))
	s.draw_style_box(UiTheme.box(col.darkened(0.2), 4, 0), Rect2(Vector2(-9, -40), Vector2(18, 12)))
	for i in 4:
		s.draw_circle(Vector2(-12 + (i % 2) * 24, -10 + floori(i / 2.0) * 20), 5.0, Palette.INK)
	s.draw_set_transform(Vector2.ZERO)
	var font := get_theme_default_font()
	s.draw_string(font, at + Vector2(-80, 64), "%s ⟲   %s ⟳" % [KeyText.of("rotate_left", "Q"), KeyText.of("rotate_right", "R")], HORIZONTAL_ALIGNMENT_CENTER, 160, 16, Palette.INK)

