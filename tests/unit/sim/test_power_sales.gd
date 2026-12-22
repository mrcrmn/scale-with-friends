extends GutTest
## Stromverkauf in der Simulation: Überschuss wird Geld, zählt für Burn und Runway, entlastet das Netz,
## bewegt die Nachbarn und wird gespeichert. Ohne eigene Quellen passiert nichts.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")


func _sim(surplus := 0.0, hour := 9.0) -> GameSim:
	var c := Fixture.config()
	c.start_hour = hour
	c.events_enabled = false
	c.cash = 2.0e6
	c.valley = SimConfig.valley(load(SimConfig.VALLEY))
	c.power_market = PowerMarketData.config()
	var s := GameSim.new(c)
	Fixture.with_server(s)
	if surplus > 0.0:
		PowerSales.force_surplus(s, surplus)
	return s


func _wait(s: GameSim, hours: float) -> Array:
	for i in roundi(hours / 0.05):
		s.step(0.05)
	return s.take_events()


func _sold(s: GameSim) -> float:
	return s.ledger.entries.filter(func(e: Dictionary) -> bool: return e.category == PowerSales.INCOME).reduce(
		func(sum: float, e: Dictionary) -> float: return sum + float(e.amount), 0.0)


func test_without_sources_nothing_happens() -> void:
	var s := _sim()
	var events := _wait(s, 48.0)
	assert_eq(events.filter(func(e: Dictionary) -> bool: return String(e.type).begins_with("town_")), [])
	assert_eq(_sold(s), 0.0)
	assert_eq(s.valley.feed_in_kw, 0.0)


func test_surplus_becomes_recurring_income() -> void:
	var s := _sim(500.0)
	_wait(s, 24.0)
	assert_almost_eq(s.power_market.sold_kw, 500.0, 5.0)
	assert_gt(_sold(s), 10000.0)
	assert_gt(s.ledger.revenue_per_day(s.time_h), 10000.0, "zählt für Burn und Runway")
	assert_eq(s.stats().mrr, 0.0, "aber nicht als Umsatz für Investoren")
	assert_lt(s.ledger.entries.filter(func(e: Dictionary) -> bool: return e.category == PowerSales.INCOME).size(), 26, "eine Zeile je Stunde")


func test_sold_power_relieves_the_valley() -> void:
	var s := _sim(1500.0, 19.5)
	_wait(s, 0.2)
	assert_almost_eq(s.valley.feed_in_kw, s.power_market.sold_kw, 0.01)
	assert_gt(s.valley.supply_kw(), s.valley.capacity_kw + 1000.0)


func test_contract_by_command_and_its_penalty_in_the_books() -> void:
	var s := _sim(250.0)
	_wait(s, 0.1)
	assert_true(AppCommands.apply(s, AppCommands.town_power(PowerSales.CONTRACT, 200.0)).ok)
	assert_eq(Fixture.of_type(s.take_events(), &"town_contract").size(), 1)
	PowerSales.force_surplus(s, 0.0)
	var events := _wait(s, 24.2)
	var bill := Fixture.of_type(events, &"town_penalty")
	assert_eq(bill.size(), 1)
	var booked := s.ledger.entries.filter(func(e: Dictionary) -> bool: return e.category == PowerSales.PENALTY)
	assert_eq(booked.size(), 1)
	assert_almost_eq(-float(booked[0].amount), float(bill[0].penalty), 0.01, "die Meldung nennt den gebuchten Betrag")
	assert_true(AppCommands.apply(s, AppCommands.town_power(PowerSales.CANCEL)).ok)
	assert_false(AppCommands.apply(s, AppCommands.town_power(PowerSales.CANCEL)).ok)


func test_line_costs_money_and_needs_it() -> void:
	var s := _sim(100.0)
	var cash := s.ledger.cash
	assert_true(AppCommands.apply(s, AppCommands.town_power(PowerSales.LINE)).ok)
	assert_lt(s.ledger.cash, cash)
	assert_false(AppCommands.apply(s, AppCommands.town_power(PowerSales.LINE)).ok, "eine Baustelle")
	var poor := _sim(100.0)
	poor.ledger.cash = 0.0
	assert_false(AppCommands.apply(poor, AppCommands.town_power(PowerSales.LINE)).ok)


func test_yes_to_the_mayor_slows_the_training() -> void:
	var s := _sim(500.0)
	s.set_allocation(0.0, 1.0, 0.0)
	assert_true(s.start_training(&"v0_mini").ok)
	_wait(s, 1.0)
	var fast := s.ce_training
	assert_gt(fast, 0.0)
	s.power_market.ask(&"keep_lights", s.time_h)
	assert_true(AppCommands.apply(s, AppCommands.town_power(PowerSales.ANSWER, 1.0)).ok)
	_wait(s, 0.2)
	assert_almost_eq(s.ce_training, fast * 0.5, fast * 0.02)
	assert_gt((s.sites.main().footprint as Footprint).goodwill, 0.0, "die Nachbarn merken es")
	_wait(s, 7.0)
	assert_almost_eq(s.ce_training, fast, fast * 0.05)


func test_a_favor_that_costs_money_needs_money() -> void:
	var s := _sim(500.0)
	s.power_market.ask(&"cellar_rack", s.time_h)
	s.ledger.cash = 0.0
	assert_false(AppCommands.apply(s, AppCommands.town_power(PowerSales.ANSWER, 1.0)).ok)
	assert_false(s.power_market.plea.is_empty(), "die Bitte bleibt offen")
	s.ledger.cash = 50000.0
	assert_true(AppCommands.apply(s, AppCommands.town_power(PowerSales.ANSWER, 1.0)).ok)
	assert_almost_eq(s.ledger.cash, 30000.0, 1.0)


func test_the_whole_valley_and_the_switch() -> void:
	var s := _sim(4000.0)
	assert_false(AppCommands.apply(s, AppCommands.town_power(PowerSales.SWITCH)).ok, "noch nicht verdient")
	var events := _wait(s, 40.0)
	assert_eq(Fixture.of_type(events, &"town_powered").size(), 1)
	assert_true(AppCommands.apply(s, AppCommands.town_power(PowerSales.SWITCH)).ok)
	assert_eq(Fixture.of_type(s.take_events(), &"town_switch").size(), 1)
	assert_true(bool(PowerSales.public(s).switched_h >= 0.0))


func test_nonsense_commands_are_refused() -> void:
	var s := _sim(500.0)
	for raw: Dictionary in [{"cmd": "town_power"}, {"cmd": "town_power", "what": "steal", "value": 1.0},
			{"cmd": "town_power", "what": "contract", "value": "all"}, {"cmd": "town_power", "what": "contract", "value": INF},
			{"cmd": "town_power", "what": "answer", "value": 1.0}]:
		assert_false(AppCommands.apply(s, raw).ok, str(raw))


func test_save_load_and_public_state() -> void:
	var a := _sim(500.0)
	_wait(a, 30.0)
	var b := _sim()
	b.load_dict(JSON.parse_string(JSON.stringify(a.to_dict())))
	var pa := PowerSales.public(a)
	var pb := PowerSales.public(b)
	assert_eq(pb.stage, pa.stage)
	assert_almost_eq(float(pb.sold_kwh), float(pa.sold_kwh), 0.1)
	assert_almost_eq(float(pb.sold_kw), float(pa.sold_kw), 0.01, "Gäste zeigen denselben Stand")
	assert_eq((pb.prices as Array).size(), 24)


func test_old_saves_without_a_market_load() -> void:
	var s := _sim()
	var d := s.to_dict()
	d.erase("power_market")
	s.load_dict(d)
	assert_eq(s.power_market.trust, 0.5)
	assert_eq(s.power_market.stage, 0)


## Richtwerte aus tools/measure_balance.gd (Bot „normal“): mit 110 h bringt die KI etwa 118.000 € am Tag, mit
## 400 h etwa 1,7 Mio. €. Strom soll sich lohnen, aber nie die Hauptsache werden.
func test_selling_pays_but_stays_a_side_business() -> void:
	var s := _sim(200.0)
	s.step(0.1)
	var early := s.power_market.income_h * 24.0 * GameSim.ECON_SCALE
	assert_between(early, 5000.0, 118000.0 * 0.25, "200 kW früh im Spiel")
	s = _sim(4000.0)
	s.step(0.1)
	var late := s.power_market.income_h * 24.0 * GameSim.ECON_SCALE
	assert_between(late, 50000.0, 1.7e6 * 0.12, "das ganze Tal spät im Spiel")
