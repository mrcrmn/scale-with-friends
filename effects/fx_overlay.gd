class_name FxOverlay
extends Node
## Effekte auf dem Bildschirm: Tempolinien und Randleuchten (unter dem HUD), darüber Münzen zur
## Geldanzeige, Stempel, Funken über Minigames und das Banner der Meilensteine. Alles lässt die
## Bildmitte frei und Mausklicks durch. Ist nichts los, wird nichts gezeichnet.

const BANNER_TIME := {Milestones.Tier.BIG: 2.6, Milestones.Tier.HUGE: 3.6}
const STAMP_TIME := 1.15
const COIN_TIME := 0.75

var cash := CashMeter.new()
var cash_at := Vector2.ZERO       ## Münzsymbol der Geldanzeige (vom HUD gemeldet)
var rush := 0.0                   ## gewünschte Stärke der Tempolinien (0..1)
var _cash_seen := false           ## HUD hat in diesem Bild die Geldanzeige gezeichnet
var _screen := ColorRect.new()
var _mat := ShaderMaterial.new()
var _paint := Control.new()
var _rush := 0.0
var _glow := Color(0, 0, 0, 0)
var _t := 0.0
var _coins: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _stamp := {}
var _banner := {}
var _queue: Array[Dictionary] = []   ## weitere Banner warten, bis das laufende fertig ist
var _pulse := 0.0
var _coin_combo := Combo.new(1.2, 9)
var _gate: FlashGate              ## gemeinsame Bremse mit den Lichtblitzen der Bühne


func _init(gate: FlashGate) -> void:
	_gate = gate


func _ready() -> void:
	name = "FxOverlay"
	process_priority = 1001
	var below := CanvasLayer.new()
	below.layer = 3
	add_child(below)
	_mat.shader = load("res://effects/shaders/screen.gdshader")
	_screen.material = _mat
	_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.visible = false
	below.add_child(_screen)
	var above := CanvasLayer.new()
	above.layer = 6   # über dem HUD samt Minigame (5), unter Telefon (15) und Intro (20)
	add_child(above)
	_paint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paint.visible = false
	_paint.draw.connect(_draw_paint)
	above.add_child(_paint)


# ---------------------------------------------------------------------------
# Auslösen
# ---------------------------------------------------------------------------

## Rand kurz einfärben.
func glow(color: Color, strength: float) -> void:
	strength *= FxSettings.amount(&"flash")
	if strength > _glow.a and _gate.allow(Time.get_ticks_msec() / 1000.0):
		_glow = Color(color, strength)


func stamp(text: String, color: Color) -> void:
	_stamp = {"text": text, "color": color, "t": 0.0}


func banner(kicker: String, headline: String, color: Color, tier: int) -> void:
	var b := {"kicker": kicker, "headline": headline, "color": color, "tier": tier, "t": 0.0}
	if _banner.is_empty():
		_banner = b
	elif _queue.size() < 3:
		_queue.append(b)


## Münzen fliegen von from zur Geldanzeige.
func coins(count: int, from: Vector2, spread := 40.0) -> void:
	if cash_at == Vector2.ZERO or FxSettings.amount(&"particles") <= 0.0:
		return
	for i in mini(count, CashMeter.MAX_COINS):
		var start := from + Vector2(randf_range(-spread, spread), randf_range(-spread, spread) * 0.6)
		_coins.append({"from": start, "bend": start + Vector2(randf_range(-60, 60), randf_range(60, 150)),
			"t": -i * 0.045 - randf() * 0.02, "spin": randf() * TAU})


## Funken im Minigame (Bildschirmkoordinaten).
func sparks(at: Vector2, color: Color, count := 12, speed := 320.0) -> void:
	if FxSettings.amount(&"particles") <= 0.0:
		return
	for i in count:
		var a := TAU * (i + randf() * 0.7) / count
		_sparks.append({"pos": at, "vel": Vector2.from_angle(a) * speed * randf_range(0.45, 1.0),
			"t": 0.0, "life": randf_range(0.28, 0.5), "color": color, "size": randf_range(2.5, 4.5)})
	_sparks.append({"pos": at, "vel": Vector2.ZERO, "t": 0.0, "life": 0.3, "color": color, "size": 0.0})
	if _sparks.size() > 90:
		_sparks = _sparks.slice(_sparks.size() - 90)


## Vom HUD: Kontostand hinein, gezeigte Zahl heraus.
func count_cash(value: float) -> float:
	_cash_seen = true
	var fly := cash.step(value, get_process_delta_time())
	if fly > 0:
		var size := _paint.get_viewport_rect().size
		if fly >= CashMeter.MAX_COINS:
			coins(fly, Vector2(size.x * 0.5, size.y * 0.2), 170.0)
			Sfx.play("cash_big", null, -4.0)
		else:
			coins(fly, Vector2(size.x - 60.0, size.y * 0.66), 26.0)
	return cash.shown


# ---------------------------------------------------------------------------
# Ablauf und Zeichnen
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	var want := rush * FxSettings.amount(&"flash")
	_rush = move_toward(_rush, want, delta * (2.5 if want > _rush else 4.0))
	_glow.a = maxf(_glow.a - delta * 1.7, 0.0)
	var on := _rush > 0.01 or _glow.a > 0.01
	if on != _screen.visible:
		_screen.visible = on
	if on:
		_mat.set_shader_parameter(&"rush", _rush)
		_mat.set_shader_parameter(&"glow", _glow)
		_mat.set_shader_parameter(&"aspect", _screen.size.x / maxf(_screen.size.y, 1.0))
		_mat.set_shader_parameter(&"clock", _t)
	_step_coins(delta)
	_step_sparks(delta)
	_pulse = maxf(_pulse - delta * 4.0, 0.0)
	if not _stamp.is_empty():
		_stamp.t += delta
		if _stamp.t > STAMP_TIME:
			_stamp = {}
	if not _banner.is_empty():
		_banner.t += delta
		if _banner.t > BANNER_TIME[_banner.tier]:
			_banner = {} if _queue.is_empty() else _queue.pop_front()
	var busy := not (_coins.is_empty() and _sparks.is_empty() and _stamp.is_empty() and _banner.is_empty()) or _pulse > 0.0
	if busy or _paint.visible:
		_paint.visible = busy
		_paint.queue_redraw()


func _step_coins(delta: float) -> void:
	if _coins.is_empty():
		return
	var left: Array[Dictionary] = []
	for c in _coins:
		c.t += delta
		if c.t < COIN_TIME:
			left.append(c)
			continue
		_pulse = 1.0
		var step := _coin_combo.hit(_t)
		Sfx.play("coin", null, -15.0, Combo.pitch(step) * 0.75)
	_coins = left


func _step_sparks(delta: float) -> void:
	if _sparks.is_empty():
		return
	var left: Array[Dictionary] = []
	for s in _sparks:
		s.t += delta
		s.pos += s.vel * delta
		s.vel = s.vel * exp(-delta * 4.0) + Vector2(0.0, 520.0 * delta)
		if s.t < s.life:
			left.append(s)
	_sparks = left


func _draw_paint() -> void:
	var size := _paint.size
	if not _banner.is_empty():
		_draw_banner(size)
	if not _stamp.is_empty():
		_draw_stamp(size)
	for s in _sparks:
		var k: float = 1.0 - s.t / s.life
		if s.size <= 0.0:
			_paint.draw_arc(s.pos, 8.0 + 46.0 * (1.0 - k * k), 0.0, TAU, 40, Color(s.color, k * 0.8), 5.0 * k + 1.0, true)
			continue
		var tail: Vector2 = s.pos - s.vel * 0.035
		_paint.draw_line(tail, s.pos, Color(s.color, k), s.size * k + 0.5, true)
		_paint.draw_circle(s.pos, s.size * k, Color(s.color.lightened(0.5), k), true, -1.0, true)
	if _pulse > 0.0 and cash_at != Vector2.ZERO:
		_paint.draw_arc(cash_at, 14.0 + (1.0 - _pulse) * 12.0, 0.0, TAU, 32, Color(UiKit.BUTTER, _pulse), 3.0, true)
	for c in _coins:
		if c.t >= 0.0:
			_draw_coin(c)


## Münze mit Rand; dreht sich beim Fliegen um die Hochachse.
func _draw_coin(c: Dictionary) -> void:
	var k := ease(clampf(c.t / COIN_TIME, 0.0, 1.0), 1.8)
	var a: Vector2 = (c.from as Vector2).lerp(c.bend, k)
	var at := a.lerp((c.bend as Vector2).lerp(cash_at, k), k)
	var wide := maxf(absf(cos(c.spin + c.t * 11.0)), 0.18)
	var r := lerpf(13.0, 8.0, k) * smoothstep(0.0, 0.12, c.t)
	_paint.draw_set_transform(at, 0.0, Vector2(wide, 1.0))
	_paint.draw_circle(Vector2.ZERO, r + 2.0, UiKit.INK, true, -1.0, true)
	_paint.draw_circle(Vector2.ZERO, r, Color("f2b632"), true, -1.0, true)
	_paint.draw_circle(Vector2.ZERO, r * 0.68, Color("ffd65c"), true, -1.0, true)
	_paint.draw_set_transform(Vector2.ZERO)


func _draw_stamp(size: Vector2) -> void:
	var t: float = _stamp.t
	var font := UiKit.font(&"title")
	const FS := 38
	var text: String = _stamp.text
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FS).x
	# Schlägt von groß auf klein auf und bleibt kurz kleben
	var hit := clampf(t / 0.09, 0.0, 1.0)
	var scale := lerpf(2.1, 1.0, hit * hit) + (0.07 * exp(-(t - 0.09) * 14.0) * cos((t - 0.09) * 40.0) if t > 0.09 else 0.0)
	var alpha := hit * (1.0 - smoothstep(STAMP_TIME - 0.3, STAMP_TIME, t))
	var col := Color(_stamp.color, alpha)
	_paint.draw_set_transform(Vector2(size.x - w * 0.5 - 90.0, size.y * 0.27), deg_to_rad(-9.0), Vector2.ONE * scale)
	var r := Rect2(Vector2(-w * 0.5 - 22.0, -31.0), Vector2(w + 44.0, 62.0))
	_paint.draw_style_box(UiKit.box(Color(UiKit.PAPER, alpha * 0.94), 12, 5, col, 0, 0), r)
	_paint.draw_style_box(UiKit.box(Color(0, 0, 0, 0), 8, 2, Color(col, alpha * 0.7), 0, 0), r.grow(-8.0))
	_paint.draw_string(font, Vector2(-w * 0.5, FS * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, FS, col)
	_paint.draw_set_transform(Vector2.ZERO)


## Banner im oberen Drittel: Band mit Überzeile und großer Zeile, dahinter ein Strahlenkranz.
func _draw_banner(size: Vector2) -> void:
	var t: float = _banner.t
	var total: float = BANNER_TIME[_banner.tier]
	var huge: bool = _banner.tier == Milestones.Tier.HUGE
	var out := smoothstep(total - 0.35, total, t)
	var pop := (1.0 - exp(-t * 11.0) * cos(t * 17.0)) * (1.0 - out)
	if pop <= 0.01:
		return
	var alpha := clampf(t / 0.1, 0.0, 1.0) * (1.0 - out)
	var col: Color = _banner.color
	var at := Vector2(size.x * 0.5, size.y * (0.27 if huge else 0.25))
	var title := UiKit.font(&"title")
	var fs := 60 if huge else 42
	var limit := size.x * 0.62
	var headline: String = _banner.headline
	while fs > 22 and title.get_string_size(headline, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > limit:
		fs -= 4
	var hw := title.get_string_size(headline, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	const KS := 19
	var kicker: String = _banner.kicker
	var kw := title.get_string_size(kicker, HORIZONTAL_ALIGNMENT_LEFT, -1, KS).x
	var w := maxf(hw, kw) + 110.0
	var h := fs + 44.0
	# Strahlen: nur neben und über dem Band, laufen weich aus
	if huge:
		_paint.draw_set_transform(at, t * 0.25, Vector2.ONE * pop)
		for i in 14:
			var a := TAU * i / 14.0
			var reach := w * 0.62
			var side := Vector2.from_angle(a + 0.11) * reach
			var other := Vector2.from_angle(a - 0.11) * reach
			_paint.draw_polygon([Vector2.ZERO, side, other],
				[Color(col, 0.42 * alpha), Color(col, 0.0), Color(col, 0.0)])
	_paint.draw_set_transform(at, deg_to_rad(-1.2), Vector2(pop, pop))
	var band := Rect2(Vector2(-w * 0.5, -h * 0.5), Vector2(w, h))
	# Umgeschlagene Bandenden
	for sx: float in [-1.0, 1.0]:
		var x := sx * (w * 0.5 - 14.0)
		_paint.draw_colored_polygon(PackedVector2Array([Vector2(x, -h * 0.5 + 16.0), Vector2(x + sx * 52.0, -h * 0.5 + 16.0),
			Vector2(x + sx * 36.0, 8.0), Vector2(x + sx * 52.0, h * 0.5 + 12.0), Vector2(x, h * 0.5 + 12.0)]), Color(col.darkened(0.32), alpha))
	_paint.draw_style_box(UiKit.box(Color(col, alpha), 16, 4, Color(UiKit.INK, alpha), 6, 0), band)
	_paint.draw_style_box(UiKit.box(Color(1, 1, 1, 0.22 * alpha), 10, 0, Color(0, 0, 0, 0), 0, 0),
		Rect2(band.position + Vector2(9.0, 8.0), Vector2(w - 18.0, h * 0.34)))
	_paint.draw_string(title, Vector2(-hw * 0.5, fs * 0.36), headline, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(UiKit.INK, alpha))
	var tag := Rect2(Vector2(-kw * 0.5 - 18.0, -h * 0.5 - 19.0), Vector2(kw + 36.0, 34.0))
	_paint.draw_style_box(UiKit.box(Color(UiKit.INK, alpha), 17, 0, UiKit.INK, 0, 0), tag)
	_paint.draw_string(title, Vector2(-kw * 0.5, tag.position.y + 24.0), kicker, HORIZONTAL_ALIGNMENT_LEFT, -1, KS, Color(col.lightened(0.25), alpha))
	_paint.draw_set_transform(Vector2.ZERO)
