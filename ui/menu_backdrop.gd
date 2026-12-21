extends Control
## Hintergrund des Hauptmenüs: Nachtszene mit Garage, gezeichnet auf einer 1280×720-Bühne, die den
## Bildschirm füllt (rechts unten verankert, damit die Garage immer sichtbar bleibt).

const BASE := Vector2(1280, 720)
var player_color := UiKit.BLOBS[1]
var _stars: Array[Vector3] = []
var _t := 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 90:
		_stars.append(Vector3(rng.randf(), rng.randf() * 0.7, rng.randf() * TAU))


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiKit.NIGHT)
	for s in _stars:
		var tw := 0.55 + 0.45 * sin(_t * 1.7 + s.z)
		draw_circle(Vector2(s.x * size.x, s.y * size.y), 1.2 + tw * 0.9, Color(UiKit.MUTE, 0.35 + 0.5 * tw))
	var k := maxf(size.x / BASE.x, size.y / BASE.y)
	var off := size - BASE * k
	# Boden bis an den linken Rand verlängern
	var gy := off.y + 560.0 * k
	draw_rect(Rect2(0, gy, size.x, size.y - gy), UiKit.NIGHT2)
	draw_set_transform(off, 0.0, Vector2(k, k))
	_draw_scene()
	draw_set_transform(Vector2.ZERO)


func _draw_scene() -> void:
	# Mond
	draw_circle(Vector2(1130, 110), 38, UiKit.CREAM)
	draw_circle(Vector2(1146, 100), 36, UiKit.NIGHT)
	# Boden mit Kante
	draw_rect(Rect2(-2000, 560, 3280, 160), UiKit.NIGHT2)
	draw_rect(Rect2(-2000, 558.5, 3280, 3), UiKit.NIGHT3)
	# Straßenlaterne mit Lichtkegel
	var glow := 0.85 + 0.15 * sin(_t * 3.1)
	draw_colored_polygon(PackedVector2Array([Vector2(552, 404), Vector2(568, 404), Vector2(640, 560), Vector2(480, 560)]), Color(UiKit.BUTTER, 0.08 * glow))
	draw_rect(Rect2(556, 400, 8, 160), UiKit.NIGHT3)
	draw_rect(Rect2(540, 392, 40, 10), UiKit.NIGHT3)
	for r: float in [44.0, 28.0, 16.0]:
		draw_circle(Vector2(560, 404), r, Color(UiKit.BUTTER, 0.07 * glow))
	draw_circle(Vector2(560, 404), 8, UiKit.BUTTER)
	# Garage
	draw_colored_polygon(PackedVector2Array([Vector2(690, 330), Vector2(930, 210), Vector2(1180, 330)]), UiKit.NIGHT3)
	draw_rect(Rect2(710, 328, 450, 232), Color("33365c"))
	draw_rect(Rect2(710, 328, 450, 232), UiKit.INK, false, 3.0)
	# Offenes Tor mit warmem Licht und hochgerolltem Rolltor
	draw_rect(Rect2(760, 390, 300, 170), UiKit.BUTTER)
	draw_rect(Rect2(760, 390, 300, 170), Color(UiKit.CORAL, 0.18 + 0.04 * sin(_t * 2.0)))
	for i in 3:
		draw_rect(Rect2(760, 390 + i * 8, 300, 6), UiKit.SAND)
	draw_rect(Rect2(760, 390, 300, 170), UiKit.INK, false, 3.0)
	# Rack mit blinkenden LEDs
	draw_rect(Rect2(950, 410, 70, 150), UiKit.INK)
	var leds: Array[Color] = [UiKit.NEON, UiKit.BUTTER, UiKit.ALARM]
	for row in 6:
		var y := 424.0 + row * 22.0
		draw_rect(Rect2(958, y - 6, 54, 14), Color("38354a"))
		var c: Color = leds[(row + int(_t * 2.0)) % 3] if row % 2 == 0 else UiKit.NEON
		var on := sin(_t * (5.0 + row) + row) > -0.3
		draw_circle(Vector2(1002, y + 1), 3, c if on else Color(c, 0.25))
	# Fenster
	draw_rect(Rect2(1090, 380, 46, 40), UiKit.BUTTER_BG)
	draw_line(Vector2(1113, 380), Vector2(1113, 420), Color("33365c"), 3.0)
	draw_rect(Rect2(1090, 380, 46, 40), UiKit.INK, false, 3.0)
	# Van vor der Garage
	_draw_car(Vector2(600, 560))
	# Blobs im Torlicht, einer in der gewählten Farbe
	_draw_blob(Vector2(830, 560), 54, player_color, 0.0)
	_draw_blob(Vector2(892, 560), 42, UiKit.BLOBS[3] if player_color != UiKit.BLOBS[3] else UiKit.BLOBS[0], 1.7)


func _draw_car(base: Vector2) -> void:
	var cab := PackedVector2Array([base + Vector2(14, -42), base + Vector2(30, -70), base + Vector2(116, -70), base + Vector2(132, -42)])
	draw_colored_polygon(cab, UiKit.SKY)
	draw_polyline(cab, UiKit.INK, 3.0, true)
	draw_rect(Rect2(base + Vector2(36, -64), Vector2(34, 16)), UiKit.NIGHT2)
	draw_rect(Rect2(base + Vector2(76, -64), Vector2(36, 16)), UiKit.NIGHT2)
	draw_style_box(UiKit.box(UiKit.SKY, 10, 3, UiKit.INK, 0, 0), Rect2(base + Vector2(0, -44), Vector2(140, 30)))
	draw_circle(base + Vector2(134, -32), 4, UiKit.BUTTER)
	for x: float in [32.0, 108.0]:
		draw_circle(base + Vector2(x, -10), 12, UiKit.INK)
		draw_circle(base + Vector2(x, -10), 5, UiKit.MUTE)


func _draw_blob(base: Vector2, s: float, c: Color, phase: float) -> void:
	var hop := absf(sin(_t * 2.4 + phase))
	var sq := 1.0 + (1.0 - hop) * 0.06
	var w := s * sq
	var h := s / sq
	var o := base + Vector2(-w * 0.5, -h - hop * 6.0)
	var pts := UiKit.BlobFace.outline(o, Vector2(w, h), Vector2(0.45, 0.5), Vector2(0.46, 1.0))
	draw_colored_polygon(pts, c)
	pts.append(pts[0])
	draw_polyline(pts, UiKit.INK, 2.5, true)
	var blink := 0.15 if fmod(_t + phase, 3.6) < 0.12 else 1.0
	for ex: float in [0.38, 0.62]:
		draw_rect(Rect2(o + Vector2(w * ex - 2.5, h * 0.48 - 3.0 * blink), Vector2(5, 6.0 * blink)), UiKit.INK)
	draw_arc(o + Vector2(w * 0.5, h * 0.62), w * 0.08, 0.2, PI - 0.2, 10, UiKit.INK, 2.0, true)
