extends GutTest
## Welches Gerät zuletzt benutzt wurde: Drift und Zittern schalten nicht um, ein Tastendruck sofort.

var dev: InputDevice
var changes := 0


func before_each() -> void:
	dev = InputDevice.new()
	dev.describe = func(id: int) -> Dictionary:
		return {"name": "DualSense Wireless Controller" if id == 3 else "Xbox Controller", "vendor": 0}
	changes = 0
	dev.changed.connect(func() -> void: changes += 1)


static func button(id: int, index: JoyButton, pressed := true) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = id
	e.button_index = index
	e.pressed = pressed
	return e


static func axis(id: int, which: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.device = id
	e.axis = which
	e.axis_value = value
	return e


static func mouse(way: float) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.relative = Vector2(way, 0)
	return e


static func key() -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_W
	e.pressed = true
	return e


func test_am_anfang_gilt_die_tastatur() -> void:
	assert_false(dev.pad)


func test_ein_knopf_schaltet_um_und_merkt_sich_geraet_und_marke() -> void:
	assert_true(dev.note(button(3, JOY_BUTTON_A), 0.0))
	assert_true(dev.pad)
	assert_eq(dev.id, 3)
	assert_eq(dev.brand, PadMap.PLAYSTATION)
	assert_eq(changes, 1)
	assert_false(dev.note(button(3, JOY_BUTTON_B), 0.1), "schon dran")


func test_anderes_pad_andere_namen() -> void:
	dev.note(button(3, JOY_BUTTON_A), 0.0)
	assert_true(dev.note(button(0, JOY_BUTTON_A), 1.0))
	assert_eq([dev.id, dev.brand], [0, PadMap.XBOX])


func test_loslassen_schaltet_nicht_um() -> void:
	assert_false(dev.note(button(3, JOY_BUTTON_A, false), 0.0))


func test_stickdrift_schaltet_nicht_um() -> void:
	for i in 200:
		dev.note(axis(3, JOY_AXIS_LEFT_X, 0.14), i * 0.016)
	assert_false(dev.pad)
	assert_true(dev.note(axis(3, JOY_AXIS_LEFT_X, -0.8), 4.0))


func test_mauszittern_schaltet_nicht_um() -> void:
	dev.note(button(3, JOY_BUTTON_A), 0.0)
	for i in 100:
		dev.note(mouse(1.0), i * 0.1)
	assert_true(dev.pad, "ein Pixel alle 0,1 s ist Zittern")
	for i in 6:
		dev.note(mouse(6.0), 20.0 + i * 0.016)
	assert_false(dev.pad)


func test_taste_und_mausklick_schalten_sofort_zurueck() -> void:
	dev.note(button(3, JOY_BUTTON_A), 0.0)
	assert_true(dev.note(key(), 1.0))
	dev.note(button(3, JOY_BUTTON_A), 2.0)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	assert_true(dev.note(click, 3.0))


func test_eigene_mausereignisse_zaehlen_nicht() -> void:
	dev.note(button(3, JOY_BUTTON_A), 0.0)
	var m := mouse(500.0)
	m.device = InputDevice.OWN
	dev.note(m, 1.0)
	assert_true(dev.pad)


func test_touchpad_als_maus_schaltet_nicht_um() -> void:
	dev.note(button(3, JOY_BUTTON_TOUCHPAD), 1.0)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	assert_false(dev.note(click, 1.05))
	assert_true(dev.pad)
	assert_true(dev.note(click, 2.0), "später ist es die echte Maus")


func test_abstecken() -> void:
	dev.note(button(3, JOY_BUTTON_A), 0.0)
	assert_false(dev.unplug(1), "ein anderes Pad")
	assert_true(dev.unplug(3))
	assert_false(dev.pad)


func test_erzwungene_marke_bleibt() -> void:
	dev.force(PadMap.PLAYSTATION)
	dev.note(key(), 0.0)
	assert_true(dev.pad, "--pad: Bilder ohne Pad")
	dev.note(button(0, JOY_BUTTON_A), 1.0)
	assert_eq(dev.brand, PadMap.PLAYSTATION)
