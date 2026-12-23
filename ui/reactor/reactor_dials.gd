class_name ReactorDials
extends RefCounted
## Gezeichnete Bausteine der Anzeigen im Kraftwerk: Rundinstrument, Balken, Tastenkappe, Ventilrad,
## Synchronzeiger. Alles statisch und ohne Zustand, Maße in Pixeln der 1600er-Fläche.

const FROM := PI * 0.75                  ## Skala läuft von links unten über oben nach rechts unten
const SPAN := PI * 1.5
const FACE := Color("fff6e4")
const VALVE_COLORS: Array[Color] = [Color("5fce9f"), Color("ffd057"), Color("7cc4ee"), Color("ff8a6b")]     ## Kühlung, Druck, Wasser, Dampf


static func text(c: Control, at: Vector2, what: String, size: int, color := UiKit.INK, kind := &"bold", align := HORIZONTAL_ALIGNMENT_CENTER, width := -1.0) -> void:
	var font := UiKit.font(kind)
	var fs := size
	if width > 0.0:
		while fs > 9 and font.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
			fs -= 1       # Übersetzungen sind länger
	var w := font.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x := at.x - (w * 0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else (w if align == HORIZONTAL_ALIGNMENT_RIGHT else 0.0))
	c.draw_string(font, Vector2(x, at.y + fs * 0.36), what, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


static func width_of(what: String, size: int, kind := &"bold") -> float:
	return UiKit.font(kind).get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


static func panel(c: Control, r: Rect2, bg: Color, radius := 18, shadow := 5, border := 3) -> void:
	c.draw_style_box(UiKit.box(bg, radius, border, UiKit.INK, shadow, 0), r)


static func bar(c: Control, r: Rect2, value: float, fill: Color, marks: Array[float] = []) -> void:
	var rad := int(r.size.y * 0.5)
	c.draw_style_box(UiKit.box(UiKit.CREAM, rad, 2, UiKit.INK, 0, 0), r)
	if value > 0.005:
		c.draw_style_box(UiKit.box(fill, rad, 2, UiKit.INK, 0, 0),
			Rect2(r.position, Vector2(maxf(r.size.x * clampf(value, 0.0, 1.0), r.size.y), r.size.y)))
	for m in marks:
		var x := roundf(r.position.x + r.size.x * m)
		c.draw_line(Vector2(x, r.position.y + 2.0), Vector2(x, r.end.y - 2.0), Color(UiKit.INK, 0.55), 2.0)


## Tastenkappe, gibt ihre Breite zurück
static func key(c: Control, at: Vector2, label: String, down := false, size := 16) -> float:
	var w := KeyCap.wide(label, size, size + 14.0)
	if KeyCap.paint_icon(c, at, label, size, down):
		return w
	var r := Rect2(at - Vector2(w * 0.5, size * 0.9), Vector2(w, size * 1.8))
	if down:
		r.position.y += 2.0
	c.draw_style_box(UiKit.box(UiKit.BUTTER if down else UiKit.PAPER, 8, 2, UiKit.INK, 0 if down else 3, 0), r)
	text(c, r.get_center(), label, size)
	return w


## Rundinstrument. zones: [Vector2(von, bis), Farbe]; ghost = zweiter, blasser Zeiger (−1 = keiner)
static func gauge(c: Control, mid: Vector2, radius: float, value: float, zones: Array, good: bool, ghost := -1.0) -> void:
	c.draw_circle(mid + Vector2(0, 5), radius + 6.0, Color(UiKit.INK, 0.35))
	c.draw_circle(mid, radius + 6.0, UiKit.INK)
	c.draw_circle(mid, radius + 2.0, UiKit.MINT if good else UiKit.SAND)
	c.draw_circle(mid, radius - 5.0, FACE)
	for z: Array in zones:
		var span: Vector2 = z[0]
		c.draw_arc(mid, radius - 17.0, FROM + SPAN * clampf(span.x, 0.0, 1.0), FROM + SPAN * clampf(span.y, 0.0, 1.0), 28, z[1], 15.0, true)
	for i in 11:
		var dir := Vector2.from_angle(FROM + SPAN * i / 10.0)
		c.draw_line(mid + dir * (radius - 9.0), mid + dir * (radius - (27.0 if i % 5 == 0 else 19.0)), Color(UiKit.INK, 0.75), 3.0 if i % 5 == 0 else 2.0, true)
	if ghost >= 0.0:
		var g := Vector2.from_angle(FROM + SPAN * clampf(ghost, 0.0, 1.05))
		var tip := mid + g * (radius - 26.0)
		c.draw_colored_polygon(PackedVector2Array([tip + g * 11.0, tip + g.orthogonal() * 8.0, tip - g.orthogonal() * 8.0]), UiKit.BLUE)
	var dir := Vector2.from_angle(FROM + SPAN * clampf(value, 0.0, 1.05))
	var side := dir.orthogonal() * 5.0
	c.draw_colored_polygon(PackedVector2Array([mid + dir * (radius - 22.0), mid + side - dir * 12.0, mid - side - dir * 12.0]), UiKit.RED)
	c.draw_circle(mid, 9.0, UiKit.INK)
	c.draw_circle(mid, 4.0, UiKit.BUTTER)


## Senkrechter Hebel in einer Schiene, 0 unten bis 1 oben
static func lever(c: Control, r: Rect2, value: float, color: Color, up: bool, down: bool) -> void:
	c.draw_style_box(UiKit.box(UiKit.NIGHT, int(r.size.x * 0.5), 2, UiKit.INK, 0, 0), r)
	var y := lerpf(r.end.y - 12.0, r.position.y + 12.0, clampf(value, 0.0, 1.0))
	c.draw_style_box(UiKit.box(color, 8, 3, UiKit.INK, 3, 0), Rect2(r.position.x - 11.0, y - 11.0, r.size.x + 22.0, 22.0))
	var x := r.get_center().x
	for s: float in [-1.0, 1.0]:
		var on := up if s < 0.0 else down
		var tip := Vector2(x, (r.position.y - 9.0) if s < 0.0 else (r.end.y + 9.0))
		c.draw_colored_polygon(PackedVector2Array([tip + Vector2(0, 8 * s), tip + Vector2(-8, 0), tip + Vector2(8, 0)]), UiKit.BUTTER if on else Color(UiKit.PAPER, 0.35))


## Handrad mit Skala ZU – HALB – OFFEN; want < 0 = keine Ansage
static func wheel(c: Control, mid: Vector2, radius: float, value: float, want: float, color: Color, jam: float, shake: float) -> void:
	c.draw_circle(mid + Vector2(0, 5), radius + 8.0, Color(UiKit.INK, 0.35))
	c.draw_circle(mid, radius + 8.0, UiKit.INK)
	c.draw_circle(mid, radius + 4.0, FACE)
	if want >= 0.0:
		var tol := StartupLogic.TOLERANCE
		c.draw_arc(mid, radius - 8.0, FROM + SPAN * clampf(want - tol, 0.0, 1.0), FROM + SPAN * clampf(want + tol, 0.0, 1.0), 16, UiKit.MINT, 20.0, true)
	for i in 3:
		var dir := Vector2.from_angle(FROM + SPAN * i * 0.5)
		c.draw_line(mid + dir * (radius + 1.0), mid + dir * (radius - 17.0), UiKit.INK, 4.0, true)
	var at := mid + Vector2(sin(shake * 90.0) * 3.0 * jam, 0.0)
	var angle := FROM + SPAN * clampf(value, 0.0, 1.0)
	c.draw_arc(at, radius * 0.62, 0.0, TAU, 40, UiKit.INK, 17.0, true)
	c.draw_arc(at, radius * 0.62, 0.0, TAU, 40, color, 11.0, true)
	for i in 5:
		c.draw_line(at, at + Vector2.from_angle(angle + TAU * i / 5.0) * radius * 0.6, UiKit.INK, 9.0, true)
	for i in 5:
		c.draw_line(at, at + Vector2.from_angle(angle + TAU * i / 5.0) * radius * 0.6, color, 4.0, true)
	c.draw_circle(at, 13.0, UiKit.INK)
	c.draw_circle(at, 8.0, UiKit.BUTTER)
	var tip := mid + Vector2.from_angle(angle) * (radius - 2.0)
	var dir := Vector2.from_angle(angle)
	c.draw_colored_polygon(PackedVector2Array([tip - dir * 16.0, tip + dir * 6.0 + dir.orthogonal() * 9.0, tip + dir * 6.0 - dir.orthogonal() * 9.0]), UiKit.RED)


## Synchronzeiger: läuft im Kreis, oben ist die Lücke zum Umlegen
static func sync_dial(c: Control, mid: Vector2, radius: float, needle: float, hits: int, blink: float) -> void:
	c.draw_circle(mid + Vector2(0, 5), radius + 6.0, Color(UiKit.INK, 0.35))
	c.draw_circle(mid, radius + 6.0, UiKit.INK)
	c.draw_circle(mid, radius + 1.0, UiKit.NIGHT2)
	var w := StartupLogic.SYNC_WINDOW * TAU
	var near := absf(fposmod(needle + 0.5, 1.0) - 0.5) < StartupLogic.SYNC_WINDOW
	c.draw_arc(mid, radius - 14.0, -PI * 0.5 - w, -PI * 0.5 + w, 20, UiKit.NEON if near else UiKit.MINT, 26.0, true)
	for i in 12:
		var d := Vector2.from_angle(TAU * i / 12.0)
		c.draw_line(mid + d * (radius - 4.0), mid + d * (radius - 14.0), Color(UiKit.PAPER, 0.5), 2.0, true)
	var dir := Vector2.from_angle(needle * TAU - PI * 0.5)
	c.draw_line(mid - dir * 16.0, mid + dir * (radius - 8.0), UiKit.INK, 11.0, true)
	c.draw_line(mid - dir * 16.0, mid + dir * (radius - 10.0), UiKit.BUTTER if near else UiKit.CORAL, 6.0, true)
	c.draw_circle(mid, 10.0, UiKit.PAPER)
	for i in StartupLogic.SYNC_HITS:
		var at := mid + Vector2((i - 1) * 34.0, radius * 0.45)
		var on := i < hits
		c.draw_circle(at, 12.0, UiKit.INK)
		c.draw_circle(at, 9.0, UiKit.NEON if on else (UiKit.BUTTER if i == hits and blink > 0.5 else UiKit.NIGHT3))
