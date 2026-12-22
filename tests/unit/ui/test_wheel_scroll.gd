extends GutTest
## Mausrad in den Apps: feste Strecke je Raste, keine unbegrenzte Beschleunigung.

var box: WheelScroll


func before_each() -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(300, 4000)
	box = UiKit.scroll(c) as WheelScroll
	add_child_autofree(box)
	box.size = Vector2(400, 700)
	await wait_process_frames(2)


func _turn(factor: float, down := true) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
	e.pressed = true
	e.factor = factor
	box._gui_input(e)


func test_eine_raste_rollt_eine_feste_strecke() -> void:
	_turn(1.0)
	assert_eq(box.scroll_vertical, int(WheelScroll.NOTCH))
	_turn(1.0, false)
	assert_eq(box.scroll_vertical, 0, "zurück geht es genauso weit")


func test_schnelles_drehen_springt_nicht() -> void:
	_turn(10.0)
	assert_eq(box.scroll_vertical, int(WheelScroll.NOTCH), "höchstens eine Raste je Ereignis")


func test_viele_kleine_schritte_ergeben_eine_raste() -> void:
	for i in 50:
		_turn(0.02)
	assert_almost_eq(float(box.scroll_vertical), WheelScroll.NOTCH, 1.0, "Bruchteile gehen nicht verloren")


func test_richtungswechsel_wirkt_sofort() -> void:
	_turn(1.0)
	_turn(0.02)
	_turn(0.03, false)
	assert_eq(box.scroll_vertical, int(WheelScroll.NOTCH) - 1)
