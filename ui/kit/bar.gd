extends Control
## Fortschrittsbalken mit Rand, optional mehreren Segmenten und Markierungen (UiKit.Bar).

var fraction := 0.0:
	set(v):
		fraction = clampf(v, 0.0, 1.0)
		queue_redraw()
var fill := UiKit.MINT
## Mehrere Segmente: [[Anteil, Farbe], …] statt fraction/fill
var segments: Array = []
## Markierungen bei Anteilen 0–1
var marks: Array = []
var track := UiKit.CREAM


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Sofort neu malen, auch mitten in einem Bild (Ladebildschirm). Nur für Balken ohne Segmente und Marken.
func paint_now() -> void:
	var rid := get_canvas_item()
	var r := Rect2(Vector2.ZERO, size)
	var inner := r.grow(-2.0)
	var rad := int(size.y / 2.0)
	RenderingServer.canvas_item_clear(rid)
	UiKit.box(track, rad, 0).draw(rid, r)
	if fraction > 0.0:
		UiKit.box(fill, rad, 0).draw(rid, Rect2(inner.position, Vector2(maxf(inner.size.x * fraction, inner.size.y), inner.size.y)))
	UiKit.box(Color(0, 0, 0, 0), rad).draw(rid, r)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var rad := int(size.y / 2.0)
	draw_style_box(UiKit.box(track, rad, 0), r)
	var inner := r.grow(-2.0)
	if not segments.is_empty():
		_draw_segments(inner, rad)
	elif fraction > 0.0:
		var w := maxf(inner.size.x * fraction, inner.size.y)
		draw_style_box(UiKit.box(fill, rad, 0), Rect2(inner.position, Vector2(w, inner.size.y)))
	for m in marks:
		var mx := inner.position.x + inner.size.x * float(m)
		draw_line(Vector2(mx, 2), Vector2(mx, size.y - 2), Color(UiKit.INK, 0.35), 2.0)
	draw_style_box(UiKit.box(Color(0, 0, 0, 0), rad), r)


func _draw_segments(inner: Rect2, rad: int) -> void:
	var x := inner.position.x
	for i in segments.size():
		var seg: Array = segments[i]
		var w := inner.size.x * clampf(float(seg[0]), 0.0, 1.0)
		if w <= 0.5:
			continue
		var sb := UiKit.box(seg[1], 0, 0)
		if i == 0:
			sb.corner_radius_top_left = rad
			sb.corner_radius_bottom_left = rad
		if i == segments.size() - 1 or x + w >= inner.end.x - 1.0:
			sb.corner_radius_top_right = rad
			sb.corner_radius_bottom_right = rad
		draw_style_box(sb, Rect2(Vector2(x, inner.position.y), Vector2(w, inner.size.y)))
		x += w
		if i < segments.size() - 1 and x < inner.end.x - 1.0:
			draw_line(Vector2(x, inner.position.y), Vector2(x, inner.end.y), UiKit.INK, 2.0)
