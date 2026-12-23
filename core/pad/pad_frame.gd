class_name PadFrame
extends Control
## Rahmen um das, was mit dem Gamepad gerade ausgewählt ist. Gleitet zum nächsten Ziel; gelb mit dunklem
## Rand, damit man ihn auf hellen Karten und auf dunklem Grund sieht.

const GAP := 5.0             ## Luft zwischen Ziel und Rahmen
const WIDTH := 4
const GLIDE := 26.0
const FAR := 700.0           ## weiter weg springt er, statt zu gleiten

var goal := Rect2()          ## dort sitzt das Ziel
var pressed := false
var _now := Rect2()
var _press := 0.0
var _outer := StyleBoxFlat.new()
var _inner := StyleBoxFlat.new()


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	for s: StyleBoxFlat in [_outer, _inner]:
		s.draw_center = false
		s.set_corner_radius_all(16)
		s.anti_aliasing = true
	_outer.border_color = UiKit.INK
	_outer.set_border_width_all(WIDTH + 4)
	_inner.border_color = UiKit.BUTTER
	_inner.set_border_width_all(WIDTH)


func show_at(rect: Rect2) -> void:
	goal = rect
	if not visible or _now.get_center().distance_to(goal.get_center()) > FAR:
		_now = goal.grow(8.0)
		visible = true


func step(delta: float) -> void:
	if not visible:
		return
	var k := 1.0 - exp(-GLIDE * delta)
	_now = Rect2(_now.position.lerp(goal.position, k), _now.size.lerp(goal.size, k))
	_press = lerpf(_press, 1.0 if pressed else 0.0, 1.0 - exp(-40.0 * delta))
	queue_redraw()


func _draw() -> void:
	var r := _now.grow(GAP - _press * 3.0)
	draw_style_box(_outer, r.grow(WIDTH + 2.0))
	draw_style_box(_inner, r.grow(WIDTH))
