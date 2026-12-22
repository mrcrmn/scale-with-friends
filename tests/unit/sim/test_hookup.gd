extends GutTest
## Netzanschluss in Stufen: bestellen, warten, mehr Leistung.


func _hookup() -> Hookup:
	return Hookup.new([{"kw": 500.0}, {"kw": 1000.0, "cost": 250000.0, "hours": 24.0}, {"kw": 2000.0, "cost": 500000.0, "hours": 36.0}])


func test_without_stages_there_is_nothing_to_order() -> void:
	var h := Hookup.new()
	assert_false(h.exists())
	assert_ne(h.problem(), "")
	assert_false(h.order(0.0))


func test_order_takes_time_and_then_carries_more() -> void:
	var h := _hookup()
	assert_eq(h.kw(), 500.0)
	assert_true(h.order(10.0))
	assert_ne(h.problem(), "", "immer nur ein Ausbau")
	assert_false(h.order(11.0))
	assert_almost_eq(h.progress(22.0), 0.5, 0.001)
	assert_false(h.step(33.9))
	assert_eq(h.kw(), 500.0)
	assert_true(h.step(34.0))
	assert_false(h.step(34.1), "nur einmal fertig")
	assert_eq(h.kw(), 1000.0)


func test_popular_companies_wait_less() -> void:
	var h := _hookup()
	h.order(0.0, 0.5)
	assert_true(h.step(12.0))


func test_ends_at_the_biggest_connection() -> void:
	var h := _hookup()
	for i in 2:
		assert_true(h.order(i * 100.0))
		assert_true(h.step(i * 100.0 + 50.0))
	assert_eq(h.kw(), 2000.0)
	assert_eq(h.next(), {})
	assert_false(h.order(500.0))


func test_saves_a_running_upgrade() -> void:
	var h := _hookup()
	h.order(10.0)
	var h2 := _hookup()
	h2.load_dict(JSON.parse_string(JSON.stringify(h.to_dict())))
	assert_true(h2.is_pending())
	assert_almost_eq(h2.progress(22.0), 0.5, 0.001)
	assert_true(h2.step(34.0))
	assert_eq(h2.kw(), 1000.0)
