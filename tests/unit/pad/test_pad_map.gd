extends GutTest
## Belegung des Gamepads: jede Eingabe hat eine Taste, und in keiner Lage tut eine Taste zweierlei.


func before_all() -> void:
	Controls.ensure()
	Van.ensure_input_actions()


func test_jede_eingabe_der_tastatur_geht_auch_mit_dem_pad() -> void:
	var van := ["car_throttle", "car_brake", "car_left", "car_right", "car_handbrake", "car_reset", "car_horn"]
	for action: String in Controls.KEYS.keys() + Controls.MOUSE.keys() + van:
		if action in PadMap.VIA_SLOTS:
			continue
		assert_false(PadMap.inputs_of(action).is_empty(), action)
	for slot: String in PadMap.VIA_SLOTS:
		assert_true(Controls.KEYS.has(slot), slot)


func test_in_keiner_lage_liegt_eine_taste_doppelt() -> void:
	for where: StringName in PadMap.CONTEXTS:
		var taken := {}
		for action: String in PadMap.CONTEXTS[where]:
			var inputs := PadMap.inputs_of(action)
			assert_false(inputs.is_empty(), "%s: %s hat keine Taste" % [where, action])
			for i in inputs:
				assert_false(taken.has(i), "%s: %s und %s teilen sich %s" % [where, action, taken.get(i, ""), i])
				taken[i] = action


func test_jede_belegte_eingabe_gehoert_zu_einer_lage() -> void:
	var used := []
	for where: StringName in PadMap.CONTEXTS:
		used.append_array(PadMap.CONTEXTS[where])
	for action: String in PadMap.BUTTONS.keys() + PadMap.AXES.keys() + PadMap.VAN_BUTTONS.keys() + PadMap.VAN_AXES.keys() + PadMap.TRIGGERS.keys():
		assert_has(used, action)


func test_die_inputmap_kennt_die_belegung_fuer_jedes_geraet() -> void:
	for table: Dictionary in [PadMap.BUTTONS, PadMap.VAN_BUTTONS]:
		for action: String in table:
			for button: int in table[action]:
				for device in [0, 1, 5]:
					var ev := InputEventJoypadButton.new()
					ev.device = device
					ev.button_index = button
					ev.pressed = true
					assert_true(ev.is_action_pressed(action), "%s an Gerät %d" % [action, device])


func test_schultertasten_loesen_benutzen_nicht_selbst_aus() -> void:
	# Sonst meldet jede kleine Bewegung des Triggers noch einmal „gerade gedrückt“; das macht PadRig
	for axis: int in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		var ev := InputEventJoypadMotion.new()
		ev.axis = axis
		ev.axis_value = 1.0
		assert_false(ev.is_action("use"))
		assert_false(ev.is_action("aim"))


func test_tastatur_bleibt_wie_sie_war() -> void:
	for action: String in Controls.KEYS:
		for k: int in Controls.KEYS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			ev.pressed = true
			assert_true(ev.is_action_pressed(action), action)


func test_marken() -> void:
	assert_eq(PadMap.brand_of("DualSense Wireless Controller", 0), PadMap.PLAYSTATION)
	assert_eq(PadMap.brand_of("PS5 Controller", 0), PadMap.PLAYSTATION)
	assert_eq(PadMap.brand_of("Wireless Controller", 0x054C), PadMap.PLAYSTATION, "Sony am Hersteller erkannt")
	assert_eq(PadMap.brand_of("Xbox Series Controller", 0x045E), PadMap.XBOX)
	assert_eq(PadMap.brand_of("", 0), PadMap.XBOX, "Unbekanntes bekommt die üblichen Namen")


func test_beschriftungen() -> void:
	var ps := PadMap.PLAYSTATION
	assert_eq(["jump", "drop", "interact", "inspect"].map(PadMap.label_of.bind(ps)), ["✕", "◯", "△", "□"])
	assert_eq(["use", "aim", "slot_prev", "slot_next"].map(PadMap.label_of.bind(ps)), ["R2", "L2", "L1", "R1"])
	assert_eq(["sprint", "camera", "pause", "phone"].map(PadMap.label_of.bind(ps)), ["L3", "R3", "Options", "D-pad ↑"])
	assert_eq(PadMap.label_of("ragdoll", ps), "D-pad ↓")
	assert_eq(["car_throttle", "car_brake"].map(PadMap.label_of.bind(ps)), ["R2", "L2"])
	assert_eq(PadMap.label_of("car_horn", ps), "L3", "hupen wie in GTA 6")
	assert_eq(PadMap.label_of("map", ps), "Touchpad")
	assert_eq(PadMap.label_of("map", PadMap.XBOX), "View", "das Xbox-Pad hat kein Touchpad")
	assert_eq(PadMap.label_of("slot_1", ps), "")


func test_jede_belegte_taste_hat_einen_namen() -> void:
	for brand: StringName in [PadMap.PLAYSTATION, PadMap.XBOX]:
		for table: Dictionary in [PadMap.BUTTONS, PadMap.VAN_BUTTONS]:
			for action: String in table:
				for b: int in table[action]:
					assert_ne(PadMap.button_name(b, brand), "?", action)


# --- Icons ----------------------------------------------------------------------------------

## Alles, was in einem Hinweis stehen kann
func _named() -> Array:
	return PadMap.BUTTONS.keys() + PadMap.VAN_BUTTONS.keys() + ["car_throttle", "car_brake"] + PadMap.TRIGGERS.keys() + ["sprint"] + PadMap.PARTS.keys()


func test_jede_playstation_taste_hat_ein_icon() -> void:
	for action: String in _named():
		var icon := PadMap.icon_of(action, PadMap.PLAYSTATION)
		assert_ne(icon, "", action)
		assert_not_null(UiKit.icon_tex(icon, 28), "%s: %s" % [action, icon])
		var c := PadMap.sign_of(action, PadMap.PLAYSTATION)
		assert_eq(PadMap.icon_at(c), icon, "Zeichen und Icon gehören zusammen")


func test_jeder_knopf_mit_namen_hat_ein_icon() -> void:
	for b: int in PadMap.NAMES[PadMap.PLAYSTATION]:
		assert_true(ResourceLoader.exists(UiKit.ICON_DIR % PadMap.icon_at(PadMap.sign_of_button(b, PadMap.PLAYSTATION))), str(b))


func test_xbox_und_tastatur_bekommen_keine_icons() -> void:
	for action: String in _named():
		assert_eq(PadMap.icon_of(action, PadMap.XBOX), "", action)
		assert_eq(PadMap.sign_of(action, PadMap.XBOX), PadMap.label_of(action, PadMap.XBOX))
	for k: String in ["E", "Space", "Tab", "LMB", "1–6", "", "✕"]:
		assert_eq(PadMap.icon_at(k), "", k)


func test_kein_icon_liegt_unbenutzt_herum() -> void:
	for f in ResourceLoader.list_directory("res://assets/ui/icons"):
		if f.begins_with("pad-ps-") and f.ends_with(".svg"):
			assert_has(PadMap.all_icons(), f.trim_suffix(".svg"))
