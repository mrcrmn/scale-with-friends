extends GutTest
## Tests für Stromkreise und Sicherungen.


func test_unter_last_bleibt_alles_an() -> void:
	var g := PowerGrid.new(3)
	assert_eq(g.evaluate({0: 2.0, 1: 1.0}, 0.05), [] as Array[int])
	assert_almost_eq(g.total_kw, 3.0, 0.0001)
	assert_true(g.is_powered(0))


func test_kurze_ueberlast_wird_toleriert_lange_nicht() -> void:
	var g := PowerGrid.new(3)
	assert_true(g.evaluate({0: 3.3}, 0.01).is_empty(), "kurz drüber hält die Sicherung")
	var t := g.evaluate({0: 3.3}, 0.05)
	assert_eq(t, [0] as Array[int])
	assert_false(g.is_powered(0))


func test_starke_ueberlast_loest_sofort_aus() -> void:
	var g := PowerGrid.new(3)
	assert_eq(g.evaluate({1: 5.0}, 0.001), [1] as Array[int])


func test_zuruecksetzen() -> void:
	var g := PowerGrid.new(3)
	g.evaluate({2: 9.0}, 0.01)
	assert_true(g.reset(2))
	assert_true(g.is_powered(2))
	assert_false(g.reset(2), "eine Sicherung, die drin ist, lässt sich nicht nochmal einschalten")


func test_hauptsicherung() -> void:
	var g := PowerGrid.new(6)
	var d := {0: 2.9, 1: 2.9, 2: 2.9, 3: 2.9, 4: 2.9, 5: 2.9}
	g.evaluate(d, 0.02)
	var t := g.evaluate(d, 0.02)
	assert_has(t, -1)
	assert_false(g.is_powered(0))
	g.reset(-1)
	assert_true(g.is_powered(0))


func test_ungesteckt_ist_aus() -> void:
	assert_false(PowerGrid.new().is_powered(-1))


func test_strom_abends_teurer_als_nachts() -> void:
	assert_gt(PowerGrid.price_at(19.0), PowerGrid.price_at(12.0))
	assert_gt(PowerGrid.price_at(12.0), PowerGrid.price_at(3.0))
	assert_gt(PowerGrid.price_at(3.0), 0.1)


func test_kreisleistung_ist_einstellbar() -> void:
	var g := PowerGrid.new(2, 2.0, 3.0)
	assert_true(g.evaluate({0: 1.9}, 0.05).is_empty())
	assert_eq(g.evaluate({1: 2.7}, 0.001), [1] as Array[int], "über 1,3 × 2 kW fliegt sie sofort")
