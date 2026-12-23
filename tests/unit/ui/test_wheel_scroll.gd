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
func test_geste_folgt_den_fingern_gedaempft() -> void:
	var one := WheelScroll.glide(Vector2(0, 0.1)).y
	for i in 40:
		_pan(Vector2(0, 0.1))
	assert_almost_eq(float(box.scroll_vertical), one * 40.0, 1.0, "nichts geht verloren")
	# 40 × 0,1 sind 133 Punkte Fingerweg: Der Inhalt läuft höchstens gut halb so weit
	assert_between(box.scroll_vertical, 50, 75)
	var before := box.scroll_vertical
	_pan(Vector2(0, -0.5))
	assert_almost_eq(float(box.scroll_vertical), before + WheelScroll.glide(Vector2(0, -0.5)).y, 1.0, "zurück wirkt sofort")


func test_schneller_wisch_bleibt_unter_einer_raste() -> void:
	var last := 0.0
	for units: float in [0.05, 0.3, 1.0, 3.0, 10.0, 500.0]:
		var way := WheelScroll.glide(Vector2(0, units)).y
		assert_gt(way, last, "schneller rollt weiter")
		assert_lt(way, WheelScroll.NOTCH)
		assert_lte(way, units * WheelScroll.GESTURE)
		last = way
	_pan(Vector2(0, 500))
	assert_lt(box.scroll_vertical, int(WheelScroll.NOTCH) + 1)


func test_waagerecht_nur_wo_es_erlaubt_ist() -> void:
	(box.get_child(0) as Control).custom_minimum_size.x = 2000
	await wait_process_frames(2)
	_pan(Vector2(2, 1))
	assert_eq(box.scroll_horizontal, 0)
	var down := box.scroll_vertical
	assert_gt(down, 0)
	box.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	await wait_process_frames(2)
	_pan(Vector2(2, 0))
	var side := WheelScroll.glide(Vector2(2, 0)).x
	assert_almost_eq(float(box.scroll_horizontal), side, 1.0)
	# Waagerechtes Rad (Trackpad unter Windows) und Umschalt mit Mausrad
	for i in 20:
		_wheel(MOUSE_BUTTON_WHEEL_RIGHT, 0.05)
	assert_almost_eq(float(box.scroll_horizontal), side + WheelScroll.NOTCH, 1.0)
	_wheel(MOUSE_BUTTON_WHEEL_LEFT, 1.0)
	_wheel(MOUSE_BUTTON_WHEEL_UP, 1.0, true)
	assert_almost_eq(float(box.scroll_horizontal), maxf(side - WheelScroll.NOTCH, 0.0), 1.0)
	assert_eq(box.scroll_vertical, down, "die andere Richtung bleibt stehen")


func _wheel(button: MouseButton, factor: float, shift := false) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = true
	e.factor = factor
	e.shift_pressed = shift
	box._gui_input(e)
