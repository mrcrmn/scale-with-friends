extends Control
## Gestrichelter Rahmen mit runden Ecken (UiKit.DashedFrame).

const RADIUS := 14.0
const DASH := 7.0
const GAP := 5.0

## Innenabstand des Kastens: Der Container legt den Rahmen in den Innenbereich, gezeichnet wird außen herum
var pad := 0.0


func _draw() -> void:
	var r := Rect2(Vector2(1, 1), size - Vector2(2, 2)).grow(pad)
	var pts := PackedVector2Array()
	# Abgerundetes Rechteck als Punktfolge
	for corner in 4:
		var c: Vector2 = [r.position + Vector2(RADIUS, RADIUS), Vector2(r.end.x - RADIUS, r.position.y + RADIUS),
			r.end - Vector2(RADIUS, RADIUS), Vector2(r.position.x + RADIUS, r.end.y - RADIUS)][corner]
		for i in 7:
			var a := PI + corner * PI / 2.0 + i * PI / 12.0
			pts.append(c + Vector2(cos(a), sin(a)) * RADIUS)
	pts.append(pts[0])
	var acc := 0.0
	var on := true
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var len := a.distance_to(b)
		var pos := 0.0
		while pos < len:
			var step := minf((DASH if on else GAP) - acc, len - pos)
			if on:
				draw_line(a.lerp(b, pos / len), a.lerp(b, (pos + step) / len), UiKit.SOFT, 2.0, true)
			pos += step
			acc += step
			if acc >= (DASH if on else GAP) - 0.01:
				acc = 0.0
				on = not on
