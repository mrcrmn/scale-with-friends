extends Control
## Der Tag in 24 Balken: was die Stadt je Stunde für Strom zahlt. Die Stunde, die gerade läuft, leuchtet.

const GAP := 3.0
const FOOT := 18.0

var values: Array = []
var hour := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(240, 92)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _draw() -> void:
	if values.is_empty():
		return
	var top := 0.001
	for v: Variant in values:
		top = maxf(top, float(v))
	var w := (size.x + GAP) / values.size()
	var floor_y := size.y - FOOT
	for i in values.size():
		var h := maxf(floor_y * float(values[i]) / top, 4.0)
		var now := int(hour) == i
		draw_style_box(UiKit.box(UiKit.CORAL if now else UiKit.MINT, 4, 2 if now else 0),
			Rect2(i * w, floor_y - h, maxf(w - GAP, 2.0), h))
	draw_line(Vector2(0, floor_y + 1.0), Vector2(size.x, floor_y + 1.0), UiKit.INK, 2.0)
	var f := UiKit.font(&"mono")
	for i in range(0, 24, 6):
		draw_string(f, Vector2(i * w, size.y - 2.0), "%02d" % i, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiKit.SOFT)
