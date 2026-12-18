extends GutTest


func test_leichtes_ohne_belastung() -> void:
	var c := CarryModel.new(5.0)
	assert_lt(c.load_ratio(), 1.0)
	for i in 600:
		assert_false(c.update(1.0 / 60.0, 1.0, true))
	assert_eq(c.strain, 0.0)


func test_schwerer_server_bremst() -> void:
	var light := CarryModel.new(2.0)
	var heavy := CarryModel.new(28.0)
	assert_lt(heavy.speed_factor(), light.speed_factor())
	assert_lt(heavy.turn_factor(), light.turn_factor())
	assert_lt(heavy.jump_factor(), 0.3)
	assert_gt(heavy.sway(), light.sway())


func test_zu_zweit_traegt_sich_leichter() -> void:
	var solo := CarryModel.new(28.0, 1)
	var duo := CarryModel.new(28.0, 2)
	assert_gt(solo.load_ratio(), 1.0)
	assert_lt(duo.load_ratio(), 1.0)
	assert_gt(duo.speed_factor(), solo.speed_factor())


func test_allein_rennen_kippt() -> void:
	var c := CarryModel.new(28.0)
	var toppled := false
	var t := 0.0
	while t < 10.0 and not toppled:
		toppled = c.update(1.0 / 60.0, 1.0, true)
		t += 1.0 / 60.0
	assert_true(toppled, "Rennen mit 28 kg kippt irgendwann")
	assert_lt(t, 6.0)


func test_allein_gehen_reicht_fuer_kurze_wege() -> void:
	var c := CarryModel.new(28.0)
	for i in 8 * 60:
		assert_false(c.update(1.0 / 60.0, 1.0, false), "8 s gehen ohne Umfallen")
	assert_gt(c.strain, 0.2)


func test_stehen_erholt() -> void:
	var c := CarryModel.new(28.0)
	c.strain = 0.8
	for i in 60:
		c.update(1.0 / 60.0, 0.0, false)
	assert_lt(c.strain, 0.5)


func test_springen_mit_last_belastet() -> void:
	var c := CarryModel.new(28.0)
	c.update(1.0 / 60.0, 1.0, false, true)
	assert_gt(c.strain, 0.25)


func test_haltekraft_traegt_leichtes_gewicht() -> void:
	var f := CarryModel.hold_force(Vector3.ZERO, Vector3.ZERO, 2.0, CarryModel.max_hold_force(1))
	assert_almost_eq(f.y, 2.0 * 9.8, 0.01, "in Ruhe genau das Gewicht")


func test_haltekraft_ist_begrenzt() -> void:
	var limit := CarryModel.max_hold_force(1)
	var f := CarryModel.hold_force(Vector3(0, 0, -2), Vector3(0, -3, 0), 28.0, limit)
	assert_almost_eq(f.length(), limit, 0.01)
	# Zu zweit ist mehr Kraft da
	assert_gt(CarryModel.max_hold_force(2), limit)


func test_server_allein_hebbar_aber_knapp() -> void:
	var limit := CarryModel.max_hold_force(1)
	var server_weight := 28.0 * 9.8
	assert_gt(limit, server_weight, "ein Blob kann den Server gerade so halten")
	assert_lt(limit - server_weight, server_weight * 0.5, "aber mit wenig Reserve")
