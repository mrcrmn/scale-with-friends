extends Control
## Verlauf über einen Tag (0–24 Uhr): gestapelte Flächen und/oder eine Linie, waagerecht eine Grenze,
## senkrecht die jetzige Uhrzeit. Beschriftet sind nur die Stunden; Werte nennt der Text daneben.

const HOURS := [0, 6, 12, 18, 24]
const AXIS := 22.0                 ## Platz für die Stunden unten
const TOP := 6.0

## Gestapelte Flächen, unten zuerst: [[Werte], Farbe]
var areas: Array = []
## Linie darüber: Werte und Farbe
var line: Array = []
var line_color := UiKit.CORAL
var limit := 0.0                   ## 0 = keine Grenzlinie
var low := 0.0                     ## Wert am unteren und oberen Rand
var high := 1.0
var now := -1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(240, 120)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _draw() -> void:
	var r := Rect2(1.0, TOP, size.x - 2.0, size.y - AXIS - TOP)
	draw_style_box(UiKit.box(UiKit.CREAM, 8, 0), r)
	for h: int in HOURS:
		var x := _x(h, r)
		if h > 0 and h < 24:
			draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), UiKit.SAND, 1.5)
		var text := "%02d" % (h % 24)
		var font := UiKit.font(&"mono")
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(font, Vector2(clampf(x - w * 0.5, 0.0, size.x - w), size.y - 5.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiKit.SOFT)
	var floor_values: Array = []
	for a: Array in areas:
		floor_values = _draw_area(a[0], a[1], floor_values, r)
	if limit > 0.0:
		var y := _y(limit, r)
		draw_dashed_line(Vector2(r.position.x, y), Vector2(r.end.x, y), UiKit.RED, 2.0, 7.0)
	if line.size() > 1:
		draw_polyline(_points(line, r), UiKit.INK, 5.0, true)
		draw_polyline(_points(line, r), line_color, 2.5, true)
	if now >= 0.0:
		var x := _x(now, r)
		draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), UiKit.INK, 2.0)
		var top := _value(line if not line.is_empty() else floor_values, now)
		draw_circle(Vector2(x, _y(top, r)), 6.0, UiKit.INK, true, -1.0, true)
		draw_circle(Vector2(x, _y(top, r)), 4.0, UiKit.PAPER, true, -1.0, true)
	draw_style_box(UiKit.box(Color(0, 0, 0, 0), 8), r)


## Fläche auf dem bisherigen Stapel; liefert den neuen Stapel zurück.
func _draw_area(values: Array, color: Color, below: Array, r: Rect2) -> Array:
	var sum: Array = []
	for i in values.size():
		sum.append(float(values[i]) + (float(below[i]) if i < below.size() else 0.0))
	if sum.size() < 2:
		return sum
	var upper := _points(sum, r)
	var lower := _points(below, r) if below.size() == sum.size() else PackedVector2Array([Vector2(r.position.x, r.end.y), r.end])
	for i in range(1, upper.size()):
		# Streifen statt eines großen Vielecks: Wo die Fläche dünn wird, scheitert sonst die Zerlegung
		var a := lower[i - 1] if lower.size() == upper.size() else Vector2(upper[i - 1].x, r.end.y)
		var b := lower[i] if lower.size() == upper.size() else Vector2(upper[i].x, r.end.y)
		if a.y - upper[i - 1].y > 0.3 and b.y - upper[i].y > 0.3:
			draw_colored_polygon(PackedVector2Array([upper[i - 1], upper[i], b, a]), color)
	draw_polyline(upper, UiKit.INK, 2.0, true)
	return sum


func _points(values: Array, r: Rect2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in values.size() + 1:
		# Der letzte Punkt ist Mitternacht und gleicht dem ersten
		out.append(Vector2(_x(24.0 * i / values.size(), r), _y(float(values[i % values.size()]), r)))
	return out


func _value(values: Array, hour: float) -> float:
	if values.is_empty():
		return low
	var at := fposmod(hour, 24.0) / 24.0 * values.size()
	var i := int(at)
	return lerpf(float(values[i % values.size()]), float(values[(i + 1) % values.size()]), at - i)


func _x(hour: float, r: Rect2) -> float:
	return r.position.x + r.size.x * hour / 24.0


func _y(value: float, r: Rect2) -> float:
	return r.end.y - r.size.y * clampf(inverse_lerp(low, high, value), 0.0, 1.0)
