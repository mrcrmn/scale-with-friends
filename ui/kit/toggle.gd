extends Button
## Kippschalter (UiKit.Toggle).


func _init() -> void:
	toggle_mode = true
	flat = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(52, 30)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	toggled.connect(func(_on: bool) -> void: queue_redraw())
	UiKit.juice(self, &"ui_toggle", 1.06)
	UiKit.bare(self)


func _draw() -> void:
	var r := Rect2(Vector2(0, (size.y - 30) / 2.0), Vector2(52, 30))
	draw_style_box(UiKit.box(UiKit.MINT if button_pressed and not disabled else UiKit.CREAM, 15), r)
	var c := Vector2(r.end.x - 15.0 if button_pressed else r.position.x + 15.0, r.get_center().y)
	draw_circle(c, 10.0, UiKit.PAPER)
	draw_arc(c, 10.0, 0, TAU, 32, UiKit.INK, 2.0, true)
