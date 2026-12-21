extends Control
## Kleiner gezeichneter Blob (Kandidaten, Team, Telefon, Menü; UiKit.BlobFace).

var color := Color("8fd8d2")


func _init(c := Color("8fd8d2"), s := 44) -> void:
	color = c
	custom_minimum_size = Vector2(s, s)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Tropfenform (oben rund, unten flach) ab der Ecke o in der Größe s. round_r ist der Radius des
## Bogens, foot der halbe Abstand der Füße und ihre Tiefe, alles als Anteil von s.
static func outline(o: Vector2, s: Vector2, round_r: Vector2, foot: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 25:
		var a := PI + i * PI / 24.0
		pts.append(o + Vector2(s.x * 0.5 + cos(a) * s.x * round_r.x, s.y * 0.5 + sin(a) * s.y * round_r.y))
	pts.append(o + Vector2(s.x * (0.5 + foot.x), s.y * foot.y))
	pts.append(o + Vector2(s.x * (0.5 - foot.x), s.y * foot.y))
	return pts


func _draw() -> void:
	var w := size.x
	var h := size.y
	var pts := outline(Vector2.ZERO, size, Vector2(0.4, 0.42), Vector2(0.42, 0.92))
	draw_colored_polygon(pts, color)
	pts.append(pts[0])
	draw_polyline(pts, UiKit.INK, 2.0, true)
	for x: float in [0.38, 0.62]:
		draw_circle(Vector2(w * x, h * 0.52), w * 0.045, UiKit.INK)
	draw_arc(Vector2(w * 0.5, h * 0.6), w * 0.08, 0.2, PI - 0.2, 10, UiKit.INK, 2.0, true)
