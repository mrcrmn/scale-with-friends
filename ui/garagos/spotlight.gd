class_name Spotlight
extends Control
## Pulsierender Rahmen um die Knöpfe, die der nächste Schritt braucht. Liegt über ganz GaragOS und
## nimmt keine Maus an. Rollt ein Ziel aus dem Bild, zeigt ein Pfeil am Rand, wohin man rollen muss.

const PULSE_S := 1.3
const GAP := 4.0

## Bereich, in dem Ziele der App sichtbar sind (Rollbereich); Ziele außerhalb davon zeigt der Pfeil
var viewport_of: ScrollContainer
var targets: Array[Control] = []

var _t := 0.0


func _init() -> void:
	name = "Spotlight"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	if targets.is_empty() and _t == 0.0:
		return
	_t = fmod(_t + delta, PULSE_S) if not targets.is_empty() else 0.0
	queue_redraw()


func _draw() -> void:
	var beat := 0.5 - 0.5 * cos(_t / PULSE_S * TAU)
	for c in targets:
		if not is_instance_valid(c) or not c.is_visible_in_tree():
			continue
		var r := c.get_global_rect()
		var inside := viewport_of != null and viewport_of.is_ancestor_of(c)
		var seen := viewport_of.get_global_rect() if inside else Rect2(Vector2.ZERO, size)
		var hidden := hidden_side(r, seen)
		if hidden != 0:
			_arrow(Vector2(r.get_center().x, seen.end.y - 26.0 if hidden > 0 else seen.position.y + 26.0), hidden, beat)
			continue
		_ring((r.grow(GAP + beat * 3.0)).intersection(seen), beat)


## Wo ein Ziel liegt: 0 = sichtbar, 1 = unterhalb, -1 = oberhalb des sichtbaren Bereichs.
static func hidden_side(target: Rect2, seen: Rect2) -> int:
	var mid := target.get_center().y
	if mid > seen.end.y:
		return 1
	return -1 if mid < seen.position.y else 0


func _ring(r: Rect2, beat: float) -> void:
	# Nur der Rand, keine Fläche: Schrift und Farben darunter bleiben unverändert
	draw_style_box(_outline(UiKit.INK, 6), r.grow(1.0))
	# Mit dem Pad in der Hand ist Gelb die Auswahl (PadFrame)
	draw_style_box(_outline((UiKit.CORAL_BG if InputDevice.on_pad() else UiKit.BUTTER).lerp(UiKit.CORAL, beat), 4), r)


static func _outline(col: Color, width: int) -> StyleBoxFlat:
	var s := UiKit.box(Color(0, 0, 0, 0), 18, width, col, 0, 0)
	s.draw_center = false
	return s


func _arrow(at: Vector2, side: int, beat: float) -> void:
	var p := at + Vector2(0, side * beat * 6.0)
	draw_circle(p, 20.0, UiKit.INK, true, -1.0, true)
	draw_circle(p, 17.0, UiKit.BUTTER, true, -1.0, true)
	var tip := PackedVector2Array([p + Vector2(-8, -4 * side), p + Vector2(8, -4 * side), p + Vector2(0, 8 * side)])
	draw_colored_polygon(tip, UiKit.INK)
