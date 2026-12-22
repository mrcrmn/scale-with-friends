extends GutTest
## Bar in der Simulation: Getränke kosten Geld aus der Kasse, nie auf Kredit, und Burn und Runway
## merken davon nichts.


func _sim(cash := 1000.0) -> GameSim:
	return GameSim.new({"seed": 3, "cash": cash, "credit": 8000.0, "events_enabled": false})


func test_karte_steht_in_den_daten() -> void:
	assert_gt(BarTab.MENU.size(), 2)
	for id in BarTab.MENU:
		var d := BarTab.drink(id)
		assert_not_null(d, "data/items/%s.tres" % id)
		assert_between(d.price, 5, 15, "%s: 5 bis 15 €" % id)
		assert_true(d.is_small(), "%s hält man in einer Hand" % id)
		assert_gt(d.sips, 0)


func test_bestellen_bucht_den_preis() -> void:
	var s := _sim()
	var r := s.order_drink(&"beer")
	assert_true(r.ok)
	assert_eq(r.drink, &"beer")
	assert_eq(s.ledger.cash, 1000.0 - BarTab.drink(&"beer").price)


func test_kein_kredit_und_nur_was_auf_der_karte_steht() -> void:
	var s := _sim(4.0)
	assert_false(s.order_drink(&"beer").ok, "Kreditrahmen zählt nicht")
	assert_eq(s.ledger.cash, 4.0)
	s = _sim()
	for id: StringName in [&"", &"lachgas", &"gpu_verdia", &"gibt_es_nicht"]:
		assert_false(s.order_drink(id).ok, String(id))
	assert_eq(s.ledger.cash, 1000.0)


func test_feierabend_aendert_burn_und_runway_nicht() -> void:
	var a := _sim(5000.0)
	var b := _sim(5000.0)
	for i in 20:
		b.order_drink(&"beer")
	for s: GameSim in [a, b]:
		for i in 600:
			s.step(0.02)
	assert_almost_eq(b.ledger.burn_per_day(b.time_h), a.ledger.burn_per_day(a.time_h), 0.001)
	assert_eq(b.ledger.entries.filter(func(e: Dictionary) -> bool: return e.category == BarTab.CATEGORY).size(), 1, "eine Zeile je Stunde")


func test_konto_kennt_die_kategorie() -> void:
	assert_true(Ledger.MERGED.has(BarTab.CATEGORY))
	assert_true(AppViews.CATEGORIES.has(BarTab.CATEGORY))
