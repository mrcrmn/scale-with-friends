extends Control
## Kleine Verlaufslinie ohne Achsen: gestrichelt der Normalwert, Punkt auf dem neuesten Wert.

const PAD := 8.0

var values: Array = []
## Bezugswert, der immer im Bild liegt
var base := 1.0
var color := UiKit.CORAL


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(120, 64)


func _draw() -> void:
	var lo := base * 0.85
	var hi := base * 1.15
	for v: Variant in values:
		lo = minf(lo, float(v))
		hi = maxf(hi, float(v))
	var y := func(v: float) -> float: return remap(v, lo, hi, size.y - PAD, PAD)
	draw_dashed_line(Vector2(PAD, y.call(base)), Vector2(size.x - PAD, y.call(base)), UiKit.SOFT, 2.0, 6.0)
	if values.is_empty():
		return
	var pts := PackedVector2Array()
	for i in values.size():
		pts.append(Vector2(remap(i, 0, maxi(values.size() - 1, 1), PAD, size.x - PAD), y.call(float(values[i]))))
	if pts.size() == 1:
		pts[0].x = size.x - PAD
	else:
		draw_polyline(pts, UiKit.INK, 6.0, true)
		draw_polyline(pts, color, 3.0, true)
	var last := pts[pts.size() - 1]
	draw_circle(last, 6.0, UiKit.INK, true, -1.0, true)
	draw_circle(last, 4.0, color, true, -1.0, true)
