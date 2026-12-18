extends GutTest
## Tests für die Spieluhr (Tag-Nacht-Zyklus).


func test_ein_tag_dauert_zwanzig_minuten() -> void:
	var c := DayClock.new(0.0, 20.0)
	c.advance(600.0)
	assert_almost_eq(c.hours, 12.0, 0.001)
	c.advance(600.0)
	assert_almost_eq(c.hours, 0.0, 0.001)
	assert_eq(c.day, 2, "Mitternacht zählt den Tag hoch")


func test_angehalten_bleibt_stehen() -> void:
	var c := DayClock.new(9.0)
	c.running = false
	c.advance(300.0)
	assert_eq(c.hours, 9.0)


func test_kuerzester_weg_ueber_mitternacht() -> void:
	assert_almost_eq(DayClock.wrapped_delta(23.5, 0.5), 1.0, 0.0001)
	assert_almost_eq(DayClock.wrapped_delta(0.5, 23.5), -1.0, 0.0001)
	assert_almost_eq(DayClock.wrapped_delta(10.0, 12.0), 2.0, 0.0001)


func test_abgleich_weich_und_mit_sprung() -> void:
	var c := DayClock.new(10.0)
	assert_false(c.sync_to(10.1), "kleine Abweichung wird angeglichen")
	assert_almost_eq(c.hours, 10.05, 0.0001)
	assert_true(c.sync_to(15.0, 3), "große Abweichung springt")
	assert_eq(c.hours, 15.0)
	assert_eq(c.day, 3)


func test_nacht_und_uhrzeit() -> void:
	var c := DayClock.new(22.0)
	assert_true(c.is_night())
	c.sync_to(12.0)
	assert_false(c.is_night())
	c.hours = 7.755
	assert_eq(c.clock_text(), "07:45")


func test_spielstunden_vorruecken() -> void:
	var c := DayClock.new(22.0)
	c.advance_hours(3.5)
	assert_almost_eq(c.hours, 1.5, 0.0001)
	assert_eq(c.day, 2)
	assert_almost_eq(c.total_hours(), 25.5, 0.0001)
