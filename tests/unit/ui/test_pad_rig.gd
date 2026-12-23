extends GutTest
## Das Gamepad auf dem ganzen Weg: erzeugte Pad-Ereignisse gehen durch Input, PadRig macht daraus
## Eingaben, Zeiger und Klicks.

const Fixture := preload("res://tests/unit/ui/ui_fixture.gd")


## Zählt, was hinter PadRig ankommt.
class Ear extends Node:
	var pressed := {}
	var released := {}
	var raw := 0

	func _unhandled_input(e: InputEvent) -> void:
		if e is InputEventJoypadButton:
			raw += 1
		for a: String in ["use", "aim", "sprint", "jump", "interact", "drop", "pause", "phone", "ragdoll", "pad_up"]:
			if e.is_action_pressed(a):
				pressed[a] = pressed.get(a, 0) + 1
			elif e.is_action_released(a):
				released[a] = released.get(a, 0) + 1


class FakeWorld extends Node3D:
	signal leave_requested(quit: bool)
	var van: Van
	var local_blob: Blob


var rig: PadRig
var ear: Ear
var _size: Vector2i


func before_all() -> void:
	Controls.ensure()
	Van.ensure_input_actions()


func before_each() -> void:
	var root := get_tree().root
	_size = root.size
	root.size = Vector2i(1600, 900)
	ear = Ear.new()
	add_child_autofree(ear)
	rig = PadRig.new()
	root.add_child(rig)
	InputDevice.grab(true)
	await wait_process_frames(1)


func after_each() -> void:
	for b in JOY_BUTTON_DPAD_RIGHT + 1:
		if Input.is_joy_button_pressed(0, b):
			_button(b, false)
	for a: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		_axis(a, 0.0)
	await wait_process_frames(2)
	rig.free()
	InputDevice.shared().pad = false
	InputDevice.grab(false)
	get_tree().root.size = _size
	get_tree().paused = false


func _button(index: JoyButton, down := true) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = index
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _tap(index: JoyButton) -> void:
	_button(index)
	await wait_process_frames(2)
	_button(index, false)
	await wait_process_frames(2)


func _axis(which: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = which
	e.axis_value = value
	Input.parse_input_event(e)
	Input.flush_buffered_events()


# --- Im Spiel -------------------------------------------------------------------------------

func test_trigger_drueckt_genau_einmal() -> void:
	for v: float in [0.1, 0.3, 0.5, 0.8, 1.0, 0.7, 0.5]:
		_axis(JOY_AXIS_TRIGGER_RIGHT, v)
	await wait_process_frames(2)
	assert_eq(ear.pressed.get("use", 0), 1)
	assert_true(Input.is_action_pressed("use"), "gehalten")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await wait_process_frames(2)
	assert_eq(ear.released.get("use", 0), 1)
	assert_false(Input.is_action_pressed("use"))


func test_knoepfe_kommen_als_eingaben_an() -> void:
	for pair: Array in [[JOY_BUTTON_A, "jump"], [JOY_BUTTON_X, "interact"], [JOY_BUTTON_B, "drop"], [JOY_BUTTON_TOUCHPAD, "phone"],
			[JOY_BUTTON_START, "pause"], [JOY_BUTTON_DPAD_DOWN, "ragdoll"]]:
		await _tap(pair[0])
		assert_eq(ear.pressed.get(pair[1], 0), 1, pair[1])
	assert_true(InputDevice.on_pad())


func test_stick_laeuft_mit_weg() -> void:
	_axis(JOY_AXIS_LEFT_Y, -0.6)
	var v := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	assert_between(v.y, -0.7, -0.3, "halber Stick, halbes Tempo")
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	assert_almost_eq(Input.get_vector("move_left", "move_right", "move_forward", "move_back").y, -1.0, 0.01)


func test_rennen_rastet_ein_bis_der_stick_loslaesst() -> void:
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	await _tap(JOY_BUTTON_LEFT_STICK)
	assert_true(Input.is_action_pressed("sprint"), "nach dem Loslassen von L3")
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	await wait_seconds(PadRig.WALK_REST_S + 0.15)
	assert_false(Input.is_action_pressed("sprint"))


func test_beim_wechsel_zur_tastatur_laesst_es_alles_los() -> void:
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await wait_process_frames(2)
	var k := InputEventKey.new()
	k.physical_keycode = KEY_W
	k.pressed = true
	Input.parse_input_event(k)
	await wait_process_frames(3)
	assert_false(Input.is_action_pressed("use"))
	assert_false(InputDevice.on_pad())
	k = InputEventKey.new()
	k.physical_keycode = KEY_W
	Input.parse_input_event(k)
	await wait_process_frames(1)


func test_van_gas_und_lenkung_sind_analog() -> void:
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.55)
	_axis(JOY_AXIS_LEFT_X, -0.55)
	assert_between(Input.get_action_strength("car_throttle"), 0.4, 0.6)
	assert_between(Input.get_action_strength("car_left"), 0.4, 0.6)
	assert_eq(Input.get_action_strength("car_brake"), 0.0)


# --- Zeiger ---------------------------------------------------------------------------------

func _pause_menu() -> PauseMenu:
	var world: FakeWorld = add_child_autofree(FakeWorld.new())
	var m := PauseMenu.new(null, world)
	world.add_child(m)
	m.open()
	get_tree().paused = false   # sonst steht auch der Test
	InputDevice.grab(false)
	_button(JOY_BUTTON_DPAD_UP)
	_button(JOY_BUTTON_DPAD_UP, false)
	await wait_seconds(PadRig.SETTLE_S + 0.1)
	return m


func _under(m: Node) -> Button:
	for b: Button in m.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.get_global_rect().has_point(rig.at):
			return b
	return null


func test_pausenmenue_ohne_maus() -> void:
	var m := await _pause_menu()
	var closed := [0]
	m.closed.connect(func() -> void: closed[0] += 1)
	assert_not_null(_under(m), "der Zeiger springt auf einen Knopf")
	var first := _under(m)
	await _tap(JOY_BUTTON_DPAD_DOWN)
	assert_ne(_under(m), first)
	assert_eq(ear.pressed.get("ragdoll", 0), 0, "das Steuerkreuz gehört dem Menü")
	assert_eq(ear.raw, 0)
	# „Controls“ anklicken, ○ geht einen Schritt zurück, noch einmal ○ schließt
	var controls: Button = m.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Controls")[0]
	rig._move(controls.get_global_rect().get_center())
	await _tap(JOY_BUTTON_A)
	assert_true(m._keys.visible)
	assert_eq(m._columns.get_child_count(), 3, "mit dem Pad auch die Spalte für Menüs")
	await _tap(JOY_BUTTON_B)
	assert_false(m._keys.visible)
	assert_eq(closed[0], 0)
	await _tap(JOY_BUTTON_B)
	assert_eq(closed[0], 1)


func test_zeiger_faehrt_mit_dem_stick() -> void:
	await _pause_menu()
	rig._move(Vector2(400, 300))
	_axis(JOY_AXIS_LEFT_X, 1.0)
	await wait_seconds(0.2)
	_axis(JOY_AXIS_LEFT_X, 0.0)
	assert_gt(rig.at.x, 500.0)
	assert_almost_eq(rig.at.y, 300.0, 0.5)


func test_regler_mit_dem_steuerkreuz() -> void:
	var box := CanvasLayer.new()
	add_child_autofree(box)
	var s := UiKit.slider(50.0, 0.0, 100.0, 5.0, UiKit.MINT)
	s.position = Vector2(300, 300)
	s.size = Vector2(200, 30)
	box.add_child(s)
	InputDevice.grab(false)
	_axis(JOY_AXIS_LEFT_X, 0.9)
	_axis(JOY_AXIS_LEFT_X, 0.0)
	await wait_process_frames(2)
	rig._move(s.get_global_rect().get_center())
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	assert_eq(s.value, 55.0)
	await _tap(JOY_BUTTON_DPAD_LEFT)
	assert_eq(s.value, 50.0)


func test_textfeld_oeffnet_die_tastatur() -> void:
	var box := CanvasLayer.new()
	add_child_autofree(box)
	var e := LineEdit.new()
	e.position = Vector2(300, 200)
	e.size = Vector2(300, 40)
	e.text = "Blo"
	box.add_child(e)
	InputDevice.grab(false)
	_axis(JOY_AXIS_LEFT_X, 0.9)
	_axis(JOY_AXIS_LEFT_X, 0.0)
	await wait_process_frames(2)
	rig._move(e.get_global_rect().get_center())
	await _tap(JOY_BUTTON_A)
	assert_true(rig.keyboard.is_open())
	rig.keyboard.keys.at = Vector2i(4, 3)     # b
	await _tap(JOY_BUTTON_A)
	assert_eq(e.text, "Blob")
	await _tap(JOY_BUTTON_X)
	assert_eq(e.text, "Blo", "□ löscht")
	await _tap(JOY_BUTTON_Y)
	assert_eq(e.text, "Blo ")
	await _tap(JOY_BUTTON_DPAD_LEFT)
	assert_eq(rig.keyboard.keys.letter(), "v")
	await _tap(JOY_BUTTON_B)
	assert_false(rig.keyboard.is_open())
	assert_false(e.has_focus(), "nirgends hängen bleiben")
	assert_eq(ear.pressed.get("pause", 0), 0, "○ schließt nur die Tastatur")


func test_verdeckte_knoepfe_sind_kein_ziel() -> void:
	var low := CanvasLayer.new()
	add_child_autofree(low)
	var under := Button.new()
	under.position = Vector2(100, 100)
	under.size = Vector2(100, 40)
	low.add_child(under)
	var free_one := Button.new()
	free_one.position = Vector2(700, 100)
	free_one.size = Vector2(100, 40)
	low.add_child(free_one)
	var top := CanvasLayer.new()
	top.layer = 5
	add_child_autofree(top)
	var sheet := ColorRect.new()
	sheet.position = Vector2(50, 50)
	sheet.size = Vector2(300, 200)
	top.add_child(sheet)
	await wait_process_frames(1)
	var found := PadTargets.collect(get_tree().root).map(func(t: Dictionary) -> Control: return t.control)
	assert_does_not_have(found, under)
	assert_has(found, free_one)
	free_one.disabled = true
	assert_does_not_have(PadTargets.collect(get_tree().root).map(func(t: Dictionary) -> Control: return t.control), free_one)


func test_laptop_mit_dem_pad() -> void:
	Fixture.start_game()
	var laptop := Laptop.new()
	add_child_autofree(laptop)
	laptop.user = autofree(Blob.new())
	laptop._cam = Camera3D.new()
	laptop._cam.top_level = true
	laptop._cam.fov = Laptop.CAM_FOV
	laptop.add_child(laptop._cam)
	laptop._cam.global_transform = laptop._docked_transform()
	laptop._docked = true
	InputDevice.grab(false)
	_button(JOY_BUTTON_A, false)
	_axis(JOY_AXIS_LEFT_X, 0.9)
	_axis(JOY_AXIS_LEFT_X, 0.0)
	await wait_process_frames(3)
	var p := Vector2(300, 500)
	assert_almost_eq(laptop._to_os(laptop._to_screen(p)) as Vector2, p, Vector2.ONE)
	# App-Leiste: Zeiger auf den Shop, ✕ öffnet ihn; R1 blättert weiter
	var shop: Button = laptop.os._app_buttons[&"shop"][0]
	rig._move(laptop._to_screen(shop.get_global_rect().get_center()))
	await _tap(JOY_BUTTON_A)
	assert_eq(laptop.os.app, &"shop")
	await _tap(JOY_BUTTON_RIGHT_SHOULDER)
	assert_eq(laptop.os.app, &"deliveries")
	await _tap(JOY_BUTTON_LEFT_SHOULDER)
	assert_eq(laptop.os.app, &"shop")
	await wait_process_frames(3)
	# Rechter Stick rollt, das Steuerkreuz findet Ziele auf dem Display
	rig._move(laptop._to_screen(laptop.os._scroll.get_global_rect().get_center()))
	_axis(JOY_AXIS_RIGHT_Y, 1.0)
	await wait_seconds(0.25)
	_axis(JOY_AXIS_RIGHT_Y, 0.0)
	assert_gt(laptop.os._scroll.scroll_vertical, 60)
	var before := rig.at
	await _tap(JOY_BUTTON_DPAD_UP)
	assert_ne(rig.at, before)
	assert_true(PadTargets.clickable(laptop.viewport.gui_get_hovered_control()))
	laptop.user = null
	Game.stop()


func test_abstecken_laesst_los() -> void:
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await wait_process_frames(2)
	rig._plugged(0, false)
	await wait_process_frames(2)
	assert_false(Input.is_action_pressed("use"))
	assert_false(InputDevice.on_pad())


# --- Vibration ------------------------------------------------------------------------------

func test_vibration_nur_mit_pad_und_regler() -> void:
	var s := FxSettings.shared()
	var was: float = s.values[&"rumble"]
	Rumble.last = []
	InputDevice.shared().pad = false
	Rumble.thump()
	assert_eq(Rumble.last, [], "Tastatur in der Hand")
	InputDevice.shared().pad = true
	s.put(&"rumble", 0.0)
	Rumble.thump()
	assert_eq(Rumble.last, [], "abgeschaltet")
	s.put(&"rumble", 0.5)
	Rumble.play(1.0, 0.4, 0.1)
	assert_eq(Rumble.last, [0.5, 0.2, 0.1])
	s.put(&"rumble", was)
