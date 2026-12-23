extends GutTest
## Tastenhilfe am Spielanfang: nur Tasten, die gerade etwas bewirken, und jede nur, bis man sie benutzt hat.


func _ids(k: StarterKeys, w: Dictionary) -> Array:
	return k.rows(w).map(func(r: Dictionary) -> StringName: return r.id)


func _press(actions: Array) -> Callable:
	return func(a: String) -> bool: return a in actions


func test_am_anfang_stehen_laufen_und_rennen_da() -> void:
	assert_eq(_ids(StarterKeys.new(), {"step": 1}), [&"move", &"sprint"])


func test_benutzen_erscheint_erst_vor_einem_gegenstand() -> void:
	var k := StarterKeys.new()
	assert_does_not_have(_ids(k, {"step": 1}), &"interact")
	assert_has(_ids(k, {"step": 1, "focus": true}), &"interact")


func test_benutzte_taste_verschwindet() -> void:
	var k := StarterKeys.new()
	k.note({"step": 1, "focus": true}, _press(["interact"]), 0.02)
	assert_does_not_have(_ids(k, {"step": 1, "focus": true}), &"interact")


func test_e_ins_leere_zaehlt_nicht_als_gelernt() -> void:
	var k := StarterKeys.new()
	k.note({"step": 1}, _press(["interact"]), 0.02)
	assert_has(_ids(k, {"step": 1, "focus": true}), &"interact")


func test_laufen_braucht_etwas_uebung() -> void:
	var k := StarterKeys.new()
	k.note({"step": 1}, _press(["move_forward"]), 0.5)
	assert_has(_ids(k, {"step": 1}), &"move", "ein kurzer Tipp reicht nicht")
	k.note({"step": 1}, _press(["move_left"]), 1.1)
	assert_does_not_have(_ids(k, {"step": 1}), &"move")


func test_im_van_gelten_andere_tasten() -> void:
	var k := StarterKeys.new()
	assert_eq(_ids(k, {"step": 1, "in_van": true, "driver": true}), [&"drive", &"steer", &"map", &"exit"])
	assert_eq(_ids(k, {"step": 1, "in_van": true}), [&"map", &"exit", &"camera"], "Beifahrer lenkt nicht")


func test_nie_mehr_als_vier_zeilen_und_nach_dem_aufbau_keine() -> void:
	var w := {"step": 5, "focus": true, "carrying": true, "has_items": true, "tool_ready": true}
	assert_eq(StarterKeys.new().rows(w).size(), StarterKeys.MAX_ROWS)
	w.step = 6
	assert_eq(StarterKeys.new().rows(w), [])


func test_jede_eingabe_gibt_es_wirklich() -> void:
	Controls.ensure()
	Van.ensure_input_actions()
	for r: Array in StarterKeys.FOOT + StarterKeys.VAN:
		for a: String in r[3]:
			assert_true(InputMap.has_action(a), a)
