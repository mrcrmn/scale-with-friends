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


func _pan(delta: Vector2) -> void:
	var e := InputEventPanGesture.new()
	e.delta = delta
	box._gui_input(e)


## Mac-Trackpad: ein Wisch besteht aus vielen kleinen Gesten.
func test_geste_folgt_den_fingern() -> void:
	for i in 40:
		_pan(Vector2(0, 0.1))
	assert_almost_eq(float(box.scroll_vertical), WheelScroll.GESTURE * 4.0, 1.0)
	_pan(Vector2(0, -0.5))
	assert_almost_eq(float(box.scroll_vertical), WheelScroll.GESTURE * 3.5, 1.0, "zurück wirkt sofort")
	_pan(Vector2(0, 500))
	assert_lt(box.scroll_vertical, 1000, "höchstens eine Seite auf einmal")


func test_waagerecht_nur_wo_es_erlaubt_ist() -> void:
	(box.get_child(0) as Control).custom_minimum_size.x = 2000
	await wait_process_frames(2)
	_pan(Vector2(2, 1))
	assert_eq(box.scroll_horizontal, 0)
	assert_eq(box.scroll_vertical, int(WheelScroll.GESTURE))
	box.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	await wait_process_frames(2)
	_pan(Vector2(2, 0))
	assert_eq(box.scroll_horizontal, int(WheelScroll.GESTURE * 2.0))
	# Waagerechtes Rad (Trackpad unter Windows) und Umschalt mit Mausrad
	for i in 20:
		_wheel(MOUSE_BUTTON_WHEEL_RIGHT, 0.05)
	assert_almost_eq(float(box.scroll_horizontal), WheelScroll.GESTURE * 2.0 + WheelScroll.NOTCH, 1.0)
	_wheel(MOUSE_BUTTON_WHEEL_LEFT, 1.0)
	_wheel(MOUSE_BUTTON_WHEEL_UP, 1.0, true)
	assert_almost_eq(float(box.scroll_horizontal), WheelScroll.GESTURE * 2.0 - WheelScroll.NOTCH, 1.0)
	assert_eq(box.scroll_vertical, int(WheelScroll.GESTURE), "die andere Richtung bleibt stehen")


func _wheel(button: MouseButton, factor: float, shift := false) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = true
	e.factor = factor
	e.shift_pressed = shift
	box._gui_input(e)
