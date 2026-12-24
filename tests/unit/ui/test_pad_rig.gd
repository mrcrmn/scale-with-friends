extends GutTest
## Das Gamepad auf dem ganzen Weg: erzeugte Pad-Ereignisse gehen durch Input, PadRig macht daraus
## Eingaben, eine Auswahl in den Menüs und Klicks.

const Fixture := preload("res://tests/unit/ui/ui_fixture.gd")


## Zählt, was hinter PadRig ankommt.
class Ear extends Node:
	var pressed := {}
	var released := {}
	var raw := 0

	func _unhandled_input(e: InputEvent) -> void:
		if e is InputEventJoypadButton:
			raw += 1
		for a: String in ["use", "aim", "sprint", "jump", "interact", "drop", "pause", "phone", "ragdoll", "pad_up", "inspect", "map"]:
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
	KeyBinds.reset()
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
	for pair: Array in [[JOY_BUTTON_A, "jump"], [JOY_BUTTON_Y, "interact"], [JOY_BUTTON_X, "inspect"], [JOY_BUTTON_B, "drop"], [JOY_BUTTON_DPAD_UP, "phone"], [JOY_BUTTON_TOUCHPAD, "map"],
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


func test_l3_rennt_im_van_nicht() -> void:
	PadRig.can_run = false
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	await _tap(JOY_BUTTON_LEFT_STICK)
	assert_false(Input.is_action_pressed("sprint"), "dort hupt L3")
	PadRig.can_run = true
	await _tap(JOY_BUTTON_LEFT_STICK)
	assert_true(Input.is_action_pressed("sprint"))
	PadRig.can_run = false
	await wait_process_frames(2)
	assert_false(Input.is_action_pressed("sprint"), "beim Einsteigen hört es auf")
	PadRig.can_run = true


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


# --- Auswahl in Menüs -----------------------------------------------------------------------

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
	assert_not_null(_under(m), "ein Knopf ist gleich ausgewählt")
	var first := _under(m)
	await _tap(JOY_BUTTON_DPAD_DOWN)
	assert_ne(_under(m), first)
	assert_eq(ear.pressed.get("ragdoll", 0), 0, "das Steuerkreuz gehört dem Menü")
	assert_eq(ear.raw, 0)
	# „Controls“ anklicken, ○ geht einen Schritt zurück, noch einmal ○ schließt
	var controls: Button = m.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Controls")[0]
	assert_true(rig.select(controls))
	await _tap(JOY_BUTTON_A)
	assert_true(m._keys.visible)
	assert_eq(m._columns.get_child_count(), 3, "mit dem Pad auch die Spalte für Menüs")
	await _tap(JOY_BUTTON_B)
	assert_false(m._keys.visible)
	assert_eq(closed[0], 0)
	await _tap(JOY_BUTTON_B)
	assert_eq(closed[0], 1)


func test_stick_waehlt_wie_das_steuerkreuz() -> void:
	var m := await _pause_menu()
	var first := rig.selected()
	assert_true(rig._frame.visible, "mit Rahmen")
	_axis(JOY_AXIS_LEFT_Y, 1.0)
	await wait_process_frames(3)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	await wait_process_frames(2)
	assert_ne(rig.selected(), first, "ein Schritt weiter")
	assert_eq(_under(m), rig.selected(), "und nicht frei irgendwohin")


func test_auswahl_folgt_ihrem_knopf_und_sucht_sich_einen_neuen() -> void:
	var box := CanvasLayer.new()
	add_child_autofree(box)
	var a := _knob(box, Vector2(300, 300))
	var b := _knob(box, Vector2(300, 380))
	await _in_menu()
	assert_true(rig.select(a))
	a.position.x = 700.0
	await wait_process_frames(3)
	assert_eq(rig.selected(), a)
	assert_true(a.get_global_rect().has_point(rig.at), "die unsichtbare Maus kommt mit")
	a.visible = false
	await wait_process_frames(3)
	assert_eq(rig.selected(), b)
	b.free()
	await wait_process_frames(3)
	assert_null(rig.selected())
	assert_false(rig._frame.visible, "nichts da, kein Rahmen")


func test_neues_fenster_nimmt_die_auswahl_und_gibt_sie_zurueck() -> void:
	var low := CanvasLayer.new()
	add_child_autofree(low)
	_knob(low, Vector2(300, 300))
	var was := _knob(low, Vector2(300, 380))
	await _in_menu()
	assert_true(rig.select(was))
	var top := CanvasLayer.new()
	top.layer = 5
	add_child(top)
	var sheet := ColorRect.new()
	sheet.size = Vector2(1600, 900)
	top.add_child(sheet)
	_knob(top, Vector2(600, 200))
	var first := _knob(top, Vector2(600, 600))
	first.set_meta(PadRig.FIRST, true)
	await wait_seconds(PadRig.WATCH_S + 0.15)
	assert_eq(rig.selected(), first)
	top.free()
	await wait_process_frames(4)
	assert_eq(rig.selected(), was, "dort, wo man vorher war")


func test_lange_seite_rollt_bis_zum_ende() -> void:
	var box := CanvasLayer.new()
	add_child_autofree(box)
	var top := Button.new()
	top.custom_minimum_size.y = 40
	var text := Control.new()
	text.custom_minimum_size.y = 900
	var end := Button.new()
	end.custom_minimum_size.y = 40
	var page := UiKit.scroll(UiKit.vbox(0, [top, text, end, UiKit.vspace(500)]))
	page.position = Vector2(300, 100)
	page.size = Vector2(400, 300)
	box.add_child(page)
	var below := _knob(box, Vector2(300, 500))
	await _in_menu()
	assert_true(rig.select(top))
	rig._roll(Vector2(0, 50))      # wie das Steuerkreuz
	await wait_process_frames(2)
	assert_eq(page.scroll_vertical, 50, "Gesten kommen nur einmal an")
	_axis(JOY_AXIS_RIGHT_Y, 1.0)
	await wait_seconds(0.3)
	_axis(JOY_AXIS_RIGHT_Y, 0.0)
	assert_gt(page.scroll_vertical, 60)
	assert_eq(rig.selected(), top, "herausgerollt, aber nicht vergessen")
	assert_false(rig._frame.visible)
	for i in 12:
		await _tap(JOY_BUTTON_DPAD_DOWN)
		if rig.selected() == below:
			break
		if rig.selected() == end:
			end.set_meta(&"seen", true)
	assert_true(end.has_meta(&"seen"), "erst der Knopf am Ende")
	assert_eq(rig.selected(), below, "dann, nach dem letzten Rest, der darunter")


## Laptop: Die Auswahl steht auf der Leiste mit den Apps, der rechte Stick meint trotzdem die Seite.
func test_rechter_stick_rollt_die_seite_auch_von_der_leiste_aus() -> void:
	var lists: Array[ScrollContainer] = []
	for i in 2:
		var rows: Array = range(30).map(func(k: int) -> Control: return UiKit.button("%d/%d" % [i, k], &"paper"))
		var s := UiKit.scroll(UiKit.vbox(6, rows))
		s.position = Vector2(40 + i * 160, 40)
		s.size = Vector2(120 + i * 200, 400)
		add_child_autofree(s)
		lists.append(s)
	lists[0].vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	await _in_menu()
	assert_true(rig.select(lists[0].find_children("*", "Button", true, false)[0]))
	_axis(JOY_AXIS_RIGHT_Y, 1.0)
	await wait_seconds(0.15)
	_axis(JOY_AXIS_RIGHT_Y, 0.0)
	assert_eq(lists[0].scroll_vertical, 0, "die Leiste bleibt stehen")
	assert_gt(lists[1].scroll_vertical, 40, "die Seite rollt")


## Karte über einer langen Liste: Steht die Auswahl auf der Karte, bewegt der Stick sie, in jede Richtung.
func test_rechter_stick_bewegt_die_ausgewaehlte_karte_statt_der_seite() -> void:
	var map := MapView.new()
	map.custom_minimum_size = Vector2(300, 300)
	map.look = Vector2.ZERO
	var rows: Array = [map]
	rows.append_array(range(30).map(func(k: int) -> Control: return UiKit.button(str(k), &"paper")))
	var page := UiKit.scroll(UiKit.vbox(6, rows))
	page.position = Vector2(40, 40)
	page.size = Vector2(340, 500)
	add_child_autofree(page)
	await _in_menu()
	assert_true(rig.select(map), "die Karte ist auswählbar")
	_axis(JOY_AXIS_RIGHT_Y, 1.0)
	_axis(JOY_AXIS_RIGHT_X, 0.8)
	await wait_seconds(0.2)
	_axis(JOY_AXIS_RIGHT_Y, 0.0)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	assert_eq(page.scroll_vertical, 0, "die Seite bleibt stehen")
	assert_gt(map.look.y, 20.0, "nach Süden")
	assert_gt(map.look.x, 20.0, "nach Osten")
	var taps := [0]
	map.tapped.connect(func() -> void: taps[0] += 1)
	await _tap(JOY_BUTTON_A)
	assert_eq(taps[0], 1, "✕ macht sie groß")


func test_menueknoepfe_bleiben_auch_wenn_im_spiel_etwas_anderes_darauf_liegt() -> void:
	KeyBinds.assign(KeyBinds.row(&"interact"), KeyBinds.Device.PAD, "b%d" % JOY_BUTTON_A)
	var box := CanvasLayer.new()
	add_child_autofree(box)
	var clicks := [0]
	var a := _knob(box, Vector2(300, 300))
	a.pressed.connect(func() -> void: clicks[0] += 1)
	await _in_menu()
	assert_true(rig.select(a))
	await _tap(JOY_BUTTON_A)
	assert_eq(clicks[0], 1)
	assert_eq(ear.pressed.get("interact", 0), 0, "✕ klickt nur")
	await _tap(JOY_BUTTON_Y)
	assert_eq(ear.pressed.get("interact", 0), 1, "△ benutzt weiter")
	KeyBinds.assign(KeyBinds.row(&"interact"), KeyBinds.Device.PAD, "b%d" % JOY_BUTTON_X)
	await _tap(JOY_BUTTON_X)
	assert_eq(ear.pressed.get("interact", 0), 1, "□ hat im Menü nichts zu tun")


func _knob(on: Node, at: Vector2) -> Button:
	var b := Button.new()
	b.position = at
	b.size = Vector2(200, 50)
	on.add_child(b)
	return b


func _in_menu() -> void:
	InputDevice.grab(false)
	_axis(JOY_AXIS_LEFT_X, 0.55)
	_axis(JOY_AXIS_LEFT_X, 0.0)
	await wait_seconds(PadRig.SETTLE_S + 0.1)


# --- Umgelegte Tasten -------------------------------------------------------------------------

func test_umgelegte_tasten_wirken_im_spiel() -> void:
	KeyBinds.assign(KeyBinds.row(&"jump"), KeyBinds.Device.PAD, "a%d+" % JOY_AXIS_TRIGGER_RIGHT)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await wait_process_frames(2)
	assert_eq(ear.pressed.get("jump", 0), 1, "Springen an R2")
	assert_eq(ear.pressed.get("use", 0), 0)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await wait_process_frames(2)
	assert_false(Input.is_action_pressed("jump"))
	await _tap(JOY_BUTTON_A)
	assert_eq(ear.pressed.get("use", 0), 1, "das Werkzeug ist auf ✕ gerutscht")


func test_rennen_rastet_auch_an_einem_anderen_knopf_ein() -> void:
	KeyBinds.assign(KeyBinds.row(&"sprint"), KeyBinds.Device.PAD, "b%d" % JOY_BUTTON_B)
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	await _tap(JOY_BUTTON_B)
	assert_true(Input.is_action_pressed("sprint"))
	assert_eq(ear.pressed.get("drop", 0), 0)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	await wait_seconds(PadRig.WALK_REST_S + 0.15)
	assert_false(Input.is_action_pressed("sprint"))


# --- Einstellungen ----------------------------------------------------------------------------

func _settings_open(tab: SettingsPanel.Tab) -> SettingsPanel:
	var p := SettingsPanel.new()
	add_child(p)
	p.show_tab(tab)
	await _in_menu()
	return p


func test_einstellungen_mit_dem_pad() -> void:
	var p := await _settings_open(SettingsPanel.Tab.GRAPHICS)
	assert_eq((rig.selected() as Button).text, "Graphics", "der offene Reiter")
	await _tap(JOY_BUTTON_RIGHT_SHOULDER)
	await wait_process_frames(4)
	assert_true(p._pages[SettingsPanel.Tab.SOUND].visible)
	assert_eq((rig.selected() as Button).text, "Sound", "die Auswahl wandert mit")
	await _tap(JOY_BUTTON_DPAD_DOWN)
	assert_eq(rig.selected(), p._sliders[&"master"])
	p.free()


func test_taste_aufnehmen() -> void:
	var p := await _settings_open(SettingsPanel.Tab.CONTROLS)
	var t := p.keys
	var pad_cell: Button = t._cells[[&"jump", KeyBinds.Device.PAD]]
	t._listen(KeyBinds.row(&"jump"), KeyBinds.Device.PAD)
	assert_eq(pad_cell.text, "Press a button …")
	await _tap(JOY_BUTTON_Y)
	assert_false(t.listening())
	assert_eq(PadMap.inputs_of("jump"), ["b%d" % JOY_BUTTON_Y] as Array[String])
	assert_eq(PadMap.inputs_of("interact"), ["b%d" % JOY_BUTTON_A] as Array[String], "getauscht")
	assert_string_contains(t.last, "Use, pick up")
	# Tastatur: Leertaste → J; Esc bricht ab und schließt das Fenster nicht
	t._listen(KeyBinds.row(&"jump"), KeyBinds.Device.KEYS)
	await _key(KEY_ESCAPE)
	assert_false(t.listening())
	assert_true(p.is_open())
	assert_eq(KeyBinds.sign_of("jump"), "Space")
	t._listen(KeyBinds.row(&"jump"), KeyBinds.Device.KEYS)
	await _key(KEY_J)
	assert_eq(KeyBinds.sign_of("jump"), "J")
	assert_true(InputMap.action_get_events("jump").any(func(e: InputEvent) -> bool: return e is InputEventKey and e.physical_keycode == KEY_J))
	t._listen(KeyBinds.row(&"jump"), KeyBinds.Device.KEYS)
	await _key(KEY_F10)
	assert_true(t.listening(), "F10 geht nicht, weiter warten")
	t._reset()
	assert_false(KeyBinds.any_changed())
	p.free()
	assert_false(PadRig.catch.is_valid())


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var k := InputEventKey.new()
		k.physical_keycode = code
		k.keycode = code
		k.pressed = down
		Input.parse_input_event(k)
		await wait_process_frames(1)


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
	assert_true(rig.select(s))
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
	assert_true(rig.select(e))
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


## Die Trigger-Demo bekommt die Knöpfe roh; danach steht die Auswahl wieder auf ihrem Knopf im Hauptmenü.
func test_trigger_demo_nimmt_die_knoepfe_selbst() -> void:
	InputDevice.grab(false)
	var menu: Control = preload("res://ui/main_menu.gd").new()
	add_child_autofree(menu)
	_button(JOY_BUTTON_DPAD_DOWN)
	_button(JOY_BUTTON_DPAD_DOWN, false)
	await wait_seconds(PadRig.SETTLE_S + 0.3)
	var before := rig.selected()
	assert_not_null(before, "im Menü ist ein Knopf ausgewählt")
	menu._open_triggers()
	var lab: TriggerLab = menu.get_child(-1)
	await wait_process_frames(2)
	assert_false(rig._layer.visible, "kein Rahmen über der Demo")
	var mode := lab.mode
	await _tap(JOY_BUTTON_DPAD_DOWN)
	assert_eq(lab.mode, mode + 1)
	assert_eq(rig.selected(), before, "das Menü dahinter rührt sich nicht")
	await _tap(JOY_BUTTON_START)
	await wait_process_frames(2)
	assert_false(is_instance_valid(lab))
	assert_true(rig._layer.visible)
	assert_eq(rig.selected(), before)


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
	# App-Leiste: den Shop auswählen, ✕ öffnet ihn; R1 blättert weiter
	var shop: Button = laptop.os._app_buttons[&"shop"][0]
	assert_true(rig.select(shop))
	await _tap(JOY_BUTTON_A)
	assert_eq(laptop.os.app, &"shop")
	await _tap(JOY_BUTTON_RIGHT_SHOULDER)
	assert_eq(laptop.os.app, &"deliveries")
	await wait_process_frames(3)
	assert_eq(rig.selected(), laptop.os._app_buttons[&"deliveries"][0], "die Auswahl steht auf der offenen App")
	await _tap(JOY_BUTTON_LEFT_SHOULDER)
	assert_eq(laptop.os.app, &"shop")
	await wait_process_frames(3)
	# Rechter Stick rollt, das Steuerkreuz findet Ziele auf dem Display
	_axis(JOY_AXIS_RIGHT_Y, 1.0)
	await wait_seconds(0.25)
	_axis(JOY_AXIS_RIGHT_Y, 0.0)
	assert_gt(laptop.os._scroll.scroll_vertical, 60)
	var before := rig.selected()
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	assert_ne(rig.selected(), before)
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
