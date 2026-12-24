extends GutTest
## Freie Tastenbelegung: Tausch, Ablehnung, Zweittasten, Datei und die Hinweise im Spiel.

const KEYS := KeyBinds.Device.KEYS
const PAD := KeyBinds.Device.PAD
const FILE := "user://_test_controls.cfg"

var _path: String


func before_all() -> void:
	Controls.ensure()
	Van.ensure_input_actions()


func before_each() -> void:
	_path = KeyBinds.path
	KeyBinds.path = FILE
	KeyBinds.reset()


func after_each() -> void:
	KeyBinds.reset()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))
	KeyBinds.path = _path


func _rebind(id: StringName, device: KeyBinds.Device, code: String) -> Dictionary:
	return KeyBinds.assign(KeyBinds.row(id), device, code)


func _physical(action: String) -> Array:
	return InputMap.action_get_events(action).filter(func(e: InputEvent) -> bool: return e is InputEventKey).map(
		func(e: InputEventKey) -> int: return e.physical_keycode)


## Liegt in einer Lage eine Taste auf zwei verschiedenen Zeilen?
func _double(device: KeyBinds.Device) -> Array:
	var out := []
	var contexts: Dictionary = KeyBinds.KEY_CONTEXTS if device == KEYS else PadMap.CONTEXTS
	for where: StringName in contexts:
		var seen := {}
		for a: String in contexts[where]:
			for c in KeyBinds.codes(a, device):
				var r: KeyBinds.Row = KeyBinds._of.get(a)
				if seen.has(c) and seen[c] != r:
					out.append("%s: %s auf %s" % [where, a, c])
				seen[c] = r
	return out


func test_vorgaben_stehen_unveraendert_in_der_inputmap() -> void:
	assert_eq(_physical("jump"), [KEY_SPACE])
	assert_eq(_physical("move_forward"), [KEY_W, KEY_UP])
	assert_true(KeyBinds.plain())
	assert_false(KeyBinds.any_changed())
	assert_eq(_double(KEYS), [])
	assert_eq(_double(PAD), [])


func test_jede_eingabe_mit_taste_steht_in_genau_einer_zeile() -> void:
	var have := {}
	for g: Array in KeyBinds.GROUPS:
		for r: Array in g[1]:
			for a: String in r[2]:
				assert_false(have.has(a), a)
				have[a] = true
				assert_true(InputMap.has_action(a), a)
	for a: String in Controls.KEYS.keys() + Controls.MOUSE.keys() + Controls.VAN_KEYS.keys():
		assert_true(have.has(a) or a in ["pause", "ui_cancel"], "%s fehlt in den Einstellungen" % a)


func test_neue_taste_wirkt_und_die_alte_nicht_mehr() -> void:
	assert_true(_rebind(&"jump", KEYS, "k%d" % KEY_J).ok)
	assert_eq(_physical("jump"), [KEY_J])
	assert_false(KeyBinds.plain())
	assert_true(_rebind(&"jump", KEYS, "m%d" % MOUSE_BUTTON_XBUTTON1).ok, "auch eine Maustaste")
	assert_eq(_physical("jump"), [])
	assert_eq(KeyBinds.sign_of("jump"), "Mouse 4")
	assert_true(_rebind(&"jump", KEYS, "k%d" % KEY_SPACE).ok)
	assert_false(KeyBinds.any_changed(), "zurück auf der Vorgabe gilt als nicht geändert")


func test_belegte_taste_tauscht() -> void:
	var done := _rebind(&"jump", KEYS, "k%d" % KEY_F)
	assert_true(done.ok)
	assert_eq((done.moved as Array).map(func(r: KeyBinds.Row) -> StringName: return r.id), [&"drop"])
	assert_eq(_physical("jump"), [KEY_F])
	assert_eq(_physical("drop"), [KEY_SPACE])
	assert_eq(_physical("car_handbrake"), [KEY_SPACE], "im Van stört es niemanden")
	assert_eq(_double(KEYS), [])


func test_tausch_zieht_weiter_bis_nichts_doppelt_liegt() -> void:
	# E gilt zu Fuß und im Van: Wer H dafür nimmt, schickt die Hupe auf E
	assert_true(_rebind(&"interact", KEYS, "k%d" % KEY_H).ok)
	assert_eq(_physical("car_horn"), [KEY_E])
	assert_eq(_double(KEYS), [])
	seed(7)
	var ids := KeyBinds.rows().keys()
	var typed := ids.filter(func(id: StringName) -> bool: return KeyBinds.row(id).on[KEYS])
	var pad_codes := range(0, 15).map(func(i: int) -> String: return "b%d" % i) + ["a4+", "a5+"]
	for i in 300:
		var r := KeyBinds.row(ids.pick_random())
		var device: KeyBinds.Device = [KEYS, PAD].pick_random()
		var code: String = pad_codes.pick_random() if device == PAD \
			else KeyBinds.codes(KeyBinds.row(typed.pick_random()).actions[0], KEYS)[0]
		var before := KeyBinds.main(r, device)
		var done := KeyBinds.assign(r, device, code)
		assert_eq(KeyBinds.main(r, device), code if done.ok else before)
	assert_eq(_double(KEYS), [])
	assert_eq(_double(PAD), [])


func test_zweittaste_weicht_wenn_jemand_sie_nimmt() -> void:
	assert_true(_rebind(&"jump", KEYS, "k%d" % KEY_UP).ok)
	assert_eq(_physical("jump"), [KEY_UP])
	assert_eq(_physical("move_forward"), [KEY_W])
	assert_eq(_physical("car_throttle"), [KEY_W, KEY_UP], "im Van bleibt der Pfeil")


func test_was_nicht_geht() -> void:
	for bad: Array in [[&"jump", KEYS, "k%d" % KEY_ESCAPE], [&"jump", KEYS, "k%d" % KEY_F10], [&"jump", PAD, "b%d" % JOY_BUTTON_START],
			[&"jump", KEYS, "m%d" % MOUSE_BUTTON_WHEEL_UP], [&"forward", PAD, "b0"], [&"jump", KEYS, ""]]:
		var done := _rebind(bad[0], bad[1], bad[2])
		assert_false(done.ok, str(bad))
		assert_ne(done.why, "")
	assert_false(KeyBinds.any_changed())
	assert_true(_rebind(&"drop", KEYS, "m%d" % MOUSE_BUTTON_WHEEL_UP).ok, "Antippen geht mit dem Mausrad")


func test_schultertaste_nur_beim_fahren_direkt() -> void:
	assert_true(_rebind(&"jump", PAD, "a5+").ok)
	assert_false(InputMap.action_get_events("jump").any(func(e: InputEvent) -> bool: return e is InputEventJoypadMotion), "schickt PadRig")
	assert_true(InputMap.action_get_events("car_throttle").any(func(e: InputEvent) -> bool: return e is InputEventJoypadMotion), "stufenloses Gas")
	assert_eq(PadMap.on_trigger(JOY_AXIS_TRIGGER_RIGHT), ["jump"] as Array[String])


func test_datei() -> void:
	_rebind(&"jump", KEYS, "k%d" % KEY_J)
	_rebind(&"horn", PAD, "b%d" % JOY_BUTTON_DPAD_UP)
	KeyBinds.write()
	KeyBinds.reset()
	KeyBinds.read()
	assert_eq(_physical("jump"), [KEY_J])
	assert_eq(PadMap.inputs_of("car_horn"), ["b%d" % JOY_BUTTON_DPAD_UP] as Array[String])


func test_kaputte_datei_schadet_nicht() -> void:
	var f := ConfigFile.new()
	f.set_value("pad", "jump", "b%d" % JOY_BUTTON_START)
	f.set_value("pad", "warp", "b1")
	f.set_value("pad", "drop", "quatsch")
	f.save(FILE)
	KeyBinds.read()
	assert_false(KeyBinds.any_changed(), "es gelten die Vorgaben")


## Gespeichert, als △ noch die zweite Aktion war und □ benutzte: Die Wünsche bleiben, der Rest weicht.
func test_alte_datei_nach_neuen_vorgaben() -> void:
	var f := ConfigFile.new()
	f.set_value("pad", "drop", "b%d" % JOY_BUTTON_X)
	f.set_value("pad", "interact", "b%d" % JOY_BUTTON_B)
	f.set_value("keys", "jump", "k%d" % KEY_F)           # F hat „drop“
	f.save(FILE)
	KeyBinds.read()
	assert_eq(PadMap.inputs_of("drop"), ["b%d" % JOY_BUTTON_X] as Array[String])
	assert_eq(PadMap.inputs_of("interact"), ["b%d" % JOY_BUTTON_B] as Array[String])
	assert_eq(PadMap.inputs_of("inspect"), ["b%d" % JOY_BUTTON_Y] as Array[String], "△ war übrig")
	assert_eq(_physical("jump"), [KEY_F])
	assert_eq(_physical("drop"), [KEY_SPACE])
	assert_eq(_double(PAD), [])
	assert_eq(_double(KEYS), [])


func test_hinweise_nennen_die_eigenen_tasten() -> void:
	InputDevice.shared().pad = false
	assert_eq(KeyText.show("E: Pick up"), "E: Pick up")
	_rebind(&"interact", KEYS, "k%d" % KEY_J)
	assert_eq(KeyText.show("E: Pick up"), "J: Pick up")
	assert_eq(KeyText.show("Hold LMB on the crate."), "Hold LMB on the crate.")
	assert_eq(KeyText.cap("E"), "J")
	assert_eq(KeyText.caps(["W", "A", "S", "D"]), ["W", "A", "S", "D"])
	_rebind(&"forward", KEYS, "k%d" % KEY_Z)
	assert_eq(KeyText.caps(["W", "A", "S", "D"]), ["Z", "A", "S", "D"])
	assert_eq(KeyText.show("Esc: cancel"), "Esc: cancel")
	var foot: Array = KeyHelp.columns()[0][1]
	assert_true(foot.any(func(r: Array) -> bool: return "J" in r[0]), "auch in der Übersicht")
	assert_false(foot.any(func(r: Array) -> bool: return r[0] == ["E"]))


func test_mit_dem_pad_gilt_die_eigene_taste_des_pads() -> void:
	_rebind(&"interact", PAD, "b%d" % JOY_BUTTON_X)
	assert_eq(KeyText.translate("E: Pick up", PadMap.XBOX), "X: Pick up")
	assert_eq(KeyText.translate("Esc: cancel", PadMap.XBOX), "B: cancel")
	_rebind(&"drop", PAD, "b%d" % JOY_BUTTON_X)
	assert_eq(KeyText.translate("Esc: Back to the game", PadMap.XBOX), "B: Back to the game", "Menüs bleiben bei ○")
