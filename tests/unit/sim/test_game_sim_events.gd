extends GutTest
## Ereignisse in der Simulation: Netzausfall, Preise, Nachfrage, Regulierung, Personal.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")


func _events() -> Array:
	return [
		{"id": &"heat_wave", "name": "Heat wave", "duration_min_h": 10.0, "duration_max_h": 10.0,
			"effects": {&"outside_temp": 8.0, &"power_price": 1.5}},
		{"id": &"blackout", "name": "Grid outage", "effects": {&"blackout": 1.0}},
		{"id": &"gpu_shortage", "name": "GPU shortage", "duration_min_h": 48.0, "duration_max_h": 48.0,
			"effects": {&"delivery": 2.0, &"gpu_price": 1.3, &"gpu_stock": 0.5}},
		{"id": &"viral_moment", "name": "Viral", "duration_min_h": 10.0, "duration_max_h": 10.0,
			"effects": {&"demand": 3.0}},
		{"id": &"regulation", "name": "Regulation", "duration_min_h": 50.0, "duration_max_h": 50.0,
			"effects": {&"regulation": 1.0}},
		{"id": &"press_outage", "name": "Press", "effects": {&"credits_days": 1.0, &"churn": 0.1}},
		{"id": &"investor_visit", "name": "Investors", "duration_min_h": 5.0, "duration_max_h": 5.0,
			"effects": {&"grant": 20000.0}},
		{"id": &"conference", "name": "Conference", "duration_min_h": 24.0, "duration_max_h": 24.0,
			"effects": {&"recruit": 1.0}},
		{"id": &"poaching", "name": "Poaching", "effects": {&"poach": 1.0}},
	]


func _sim(hall := false) -> GameSim:
	var c := Fixture.config_with_hall() if hall else Fixture.config()
	c.cash = 100000.0
	c.events = _events()
	c.events_enabled = false
	if hall:
		c.sites[0].backup_power = true
	c.candidates.append({"id": &"noor", "name": "Noor", "role": &"researcher", "skill": 4, "salary": 4200.0,
		"motivation": 0.85, "unlock": &"conference", "specialty": &"efficiency"})
	var s := GameSim.new(c)
	s.take_events()
	return s


func _types(s: GameSim) -> Array:
	return s.take_events().map(func(e: Dictionary) -> StringName: return e.type)


func test_netzausfall_trifft_garage_aber_nicht_die_halle_mit_usv() -> void:
	var s := _sim(true)
	s.funding.seed_done = true
	assert_true(s.rent_site(&"hall").ok)
	s.add_server(1, &"server_racklord_2u", 0)
	s.add_gpu(2, 1, &"gpu_verdia", 80.0)
	s.add_server(3, &"server_racklord_2u", 0, &"hall")
	s.add_gpu(4, 3, &"gpu_verdia", 80.0)
	s.step(0.1)
	assert_true(s.pool.servers[1].powered and s.pool.servers[3].powered)
	s.take_events()
	assert_true(s.force_event(&"blackout").ok)
	var types := _types(s)
	assert_has(types, &"blackout")
	assert_has(types, &"breaker_tripped")
	assert_true(s.grid.main_tripped, "Garage ohne USV ist dunkel")
	assert_false((s.sites.get_site(&"hall").grid as PowerGrid).main_tripped, "Halle hat eine USV")
	assert_false(s.pool.servers[1].powered, "Server in der Garage steht")
	assert_true(s.pool.servers[3].powered, "Server in der Halle läuft weiter")


func test_hitzewelle_macht_strom_teurer_und_draussen_waermer() -> void:
	var s := _sim()
	s.step(0.05)
	var price := s.power_price()
	var outside: float = s.stats().outside
	s.force_event(&"heat_wave")
	assert_almost_eq(s.power_price(), price * 1.5, 0.0001)
	s.step(0.05)
	assert_gt(float(s.stats().outside), outside + 6.0)
	assert_eq((s.stats().events as Array).size(), 1)
	s.step(11.0)
	assert_eq((s.stats().events as Array).size(), 0, "nach zehn Stunden vorbei")


func test_gpu_knappheit_verteuert_und_verzoegert() -> void:
	var s := _sim()
	var base := float(s.find_offer(&"gpu_verdia").price)
	s.force_event(&"gpu_shortage")
	assert_almost_eq(float(s.find_offer(&"gpu_verdia").price), base * 1.3, 0.01)
	assert_almost_eq(float(s.find_offer(&"fan_frostbyte").price), 90.0, 0.01, "nur GPUs")
	assert_eq(int(s.find_offer(&"gpu_verdia").stock), 1, "halber Bestand")
	var o: Dictionary = s.order(&"gpu_verdia").order
	assert_gte(float(o.eta_h) - s.time_h, 6.0 - 0.01, "doppelte Lieferzeit")
	s.step(50.0)
	assert_almost_eq(float(s.find_offer(&"gpu_verdia").price), base, 0.01, "Preis wieder normal")


func test_viraler_moment_verdreifacht_die_nachfrage() -> void:
	var s := _sim()
	var p := s.market.potential_users()
	s.force_event(&"viral_moment")
	assert_almost_eq(s.market.potential_users(), p * 3.0, 0.01)


func test_regulierung_blockiert_neue_generation_ohne_evaluierung() -> void:
	var s := _sim()
	s.force_event(&"regulation")
	assert_true(s.stats().regulation)
	s.training = TrainingRun.new()
	s.training.major = 0
	assert_true(s.regulation_blocks())
	var r := s.release_model()
	assert_false(r.ok)
	s.training.evaluated = true
	assert_false(s.regulation_blocks(), "Evaluierung reicht")


func test_schlechte_presse_kostet_gutschriften_und_kunden() -> void:
	var s := _sim()
	s.market.released = true
	s.market.users = 1000.0
	s.market.subscribers = 100.0
	s.ledger.book(500.0, &"abo", "Subs", s.time_h)
	var cash := s.ledger.cash
	s.force_event(&"press_outage")
	assert_almost_eq(s.market.users, 900.0, 0.01)
	assert_almost_eq(s.market.subscribers, 90.0, 0.01)
	assert_lt(s.ledger.cash, cash, "Gutschrift gebucht")
	assert_has(_types(s), &"press_fallout")


func test_konferenz_bringt_kandidatin() -> void:
	var s := _sim()
	assert_true(s.event_flags()[&"recruit"])
	assert_eq(s.available_candidates().size(), 0)
	s.force_event(&"conference")
	assert_eq(s.available_candidates().size(), 1)
	assert_eq(s.available_candidates()[0].id, &"noor")
	assert_false(s.event_flags()[&"recruit"], "nur einmal")


func test_abwerben_nimmt_unmotivierte_mit() -> void:
	var s := _sim()
	s.staff.hire({"id": &"jonas", "name": "Jonas", "role": &"researcher", "skill": 3, "salary": 1500.0, "motivation": 0.0})
	var gone := false
	for i in 10:
		s.force_event(&"poaching")
		if not s.staff.has(&"jonas"):
			gone = true
			break
		s.staff.members[0].motivation = 0.0
	assert_true(gone, "bei Motivation 0 klappt es meistens")
	s._unlocked[&"jonas"] = true
	assert_eq(s.available_candidates().filter(func(c: Dictionary) -> bool: return c.id == &"jonas").size(), 0,
		"kommt nicht wieder")


func test_investor_zahlt_nur_bei_gutem_service() -> void:
	var s := _sim()
	s.add_server(1, &"server_racklord_2u", 0)
	s.add_gpu(2, 1, &"gpu_verdia", 80.0)
	s.force_event(&"investor_visit")
	s.market.service = 1.0
	s.take_events()
	s.step(6.0)
	var res: Array = s.take_events().filter(func(e: Dictionary) -> bool: return e.type == &"investor_result")
	assert_eq(res.size(), 1)


func test_speichern_und_laden() -> void:
	var s := _sim()
	s.force_event(&"gpu_shortage")
	s._gone[&"jonas"] = true
	var d := JSON.parse_string(JSON.stringify(s.to_dict())) as Dictionary
	var t := _sim()
	t.load_dict(d)
	assert_true(t.events.is_active(&"gpu_shortage"))
	assert_true(t._gone.has(&"jonas"))
	assert_almost_eq(float(t.find_offer(&"gpu_verdia").price), 2800.0 * 1.3, 0.01)
