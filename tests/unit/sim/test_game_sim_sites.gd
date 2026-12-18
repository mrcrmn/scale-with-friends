extends GutTest
## Gewerbehalle: mieten, Miete, eigener Strom und Klima, Großhandel, v2-Freischaltung.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")


func _sim() -> GameSim:
	var c := Fixture.config_with_hall()
	c.cash = 100000.0
	(c.models[&"v2_pro"] as Dictionary).requires = []
	return GameSim.new(c)


func _types(s: GameSim) -> Array:
	return s.take_events().map(func(e: Dictionary) -> StringName: return e.type)


func test_hall_needs_seed_round() -> void:
	var s := _sim()
	assert_false(s.rent_site(&"hall").ok)
	assert_eq(s.site_tier, 1)


func test_hall_announced_after_seed() -> void:
	var s := _sim()
	s.take_events()
	s.funding.seed_done = true
	s.step(0.1)
	assert_has(_types(s), &"site_available")
	s.step(0.1)
	assert_does_not_have(_types(s), &"site_available", "nur einmal")


func test_rent_costs_deposit_and_unlocks_tier_2() -> void:
	var s := _sim()
	s.funding.seed_done = true
	s.lineup[1] = {"minor": 0, "quality": 70.0}
	assert_eq(s.version_spec(&"v2_pro").lock, &"site")
	var cash := s.ledger.cash
	assert_true(s.rent_site(&"hall").ok)
	assert_almost_eq(s.ledger.cash, cash - 18000.0, 0.01)
	assert_eq(s.site_tier, 2)
	assert_true(s.version_spec(&"v2_pro").available)
	assert_has(_types(s), &"site_rented")
	assert_false(s.rent_site(&"hall").ok, "zweimal geht nicht")


func test_rent_runs_every_day() -> void:
	var s := _sim()
	s.funding.seed_done = true
	s.rent_site(&"hall")
	var before := s.ledger.cash
	s.step(24.0)
	var rent := 0.0
	for e: Dictionary in s.ledger.entries:
		if e.category == &"miete":
			rent += float(e.amount)
	assert_almost_eq(rent, -6000.0 * GameSim.ECON_SCALE / 30.0, 1.0, "eine Monatsmiete je Spieltag")
	assert_lt(s.ledger.cash, before)


func test_server_in_hall_uses_hall_grid() -> void:
	var s := _sim()
	s.funding.seed_done = true
	s.rent_site(&"hall")
	assert_true(s.add_server(1, &"server_racklord_2u", 4, &"hall").ok, "Halle hat 6 Kreise")
	s.add_gpu(2, 1, &"gpu_verdia", 80.0)
	s.step(0.1)
	assert_gt(s.sites.grid_of(&"hall").total_kw, 0.0)
	assert_almost_eq(s.grid.total_kw, 0.0, 0.0001, "Garage bleibt leer")
	assert_gt(s.ce_total, 0.0)
	assert_eq(s.pool.site_counts(&"hall").gpus, 1)


func test_hall_without_rent_has_no_power() -> void:
	var s := _sim()
	s.add_server(1, &"server_racklord_2u", 0, &"hall")
	s.add_gpu(2, 1, &"gpu_verdia", 80.0)
	s.step(0.1)
	assert_almost_eq(s.ce_total, 0.0, 0.0001, "ungemietete Halle liefert nichts")


func test_garage_and_hall_share_compute() -> void:
	var s := _sim()
	s.funding.seed_done = true
	s.rent_site(&"hall")
	s.add_server(1, &"server_racklord_2u", 0)
	s.add_gpu(2, 1, &"gpu_verdia", 80.0)
	s.add_server(3, &"server_racklord_2u", 0, &"hall")
	s.add_gpu(4, 3, &"gpu_verdia", 80.0)
	s.step(0.1)
	var one := s.pool.site_ce(&"garage")
	assert_gt(one, 0.0)
	assert_almost_eq(s.ce_total, one * 2.0, 0.01)


func test_breaker_and_door_per_site() -> void:
	var s := _sim()
	s.funding.seed_done = true
	s.rent_site(&"hall")
	s.sites.grid_of(&"hall").circuits[1].tripped = true
	assert_false(s.reset_breaker(1).ok, "Garage ist in Ordnung")
	assert_true(s.reset_breaker(1, &"hall").ok)
	s.set_door(true, &"hall")
	assert_true(s.sites.cooling_of(&"hall").door_open)
	assert_false(s.cooling.door_open)


func test_moving_a_server_to_the_hall() -> void:
	var s := _sim()
	s.funding.seed_done = true
	s.rent_site(&"hall")
	s.add_server(1, &"server_racklord_2u", 0)
	assert_true(s.plug(1, 5, &"hall").ok)
	assert_eq(StringName(s.pool.servers[1].site), &"hall")
	assert_false(s.plug(1, 9).ok, "Kreis 9 gibt es auch in der Halle nicht")


func test_wholesale_replaces_garage_offer() -> void:
	var s := _sim()
	assert_almost_eq(float(s.find_offer(&"gpu_verdia").price), 2800.0, 0.01)
	var n := s.shop_offers().size()
	s.funding.seed_done = true
	s.rent_site(&"hall")
	var o := s.find_offer(&"gpu_verdia")
	assert_almost_eq(float(o.price), 2550.0, 0.01)
	assert_eq(s.shop_offers().size(), n, "ersetzt, nicht zusätzlich")
	assert_true(s.order(&"gpu_verdia", 10).ok, "Großhandel hat 24 auf Lager")


func test_save_and_load_keeps_hall() -> void:
	var s := _sim()
	s.funding.seed_done = true
	s.rent_site(&"hall")
	s.add_server(1, &"server_racklord_2u", 2, &"hall")
	s.add_device(5, &"fan", 1, &"hall")
	var d: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict()))
	var s2 := _sim()
	s2.load_dict(d)
	assert_true(s2.sites.is_rented(&"hall"))
	assert_eq(s2.site_tier, 2)
	assert_eq(StringName(s2.pool.servers[1].site), &"hall")
	assert_eq(StringName(s2.devices[5].site), &"hall")
