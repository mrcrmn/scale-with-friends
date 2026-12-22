extends GutTest
## Karte „Sell power“: Zahlen aus dem Snapshot, Hinweise, Vertrag, Bitte des Bürgermeisters. Baut die Karte auch auf.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")
const PowerSale := preload("res://ui/garagos/apps/power_sale.gd")


func _sim(surplus: float) -> GameSim:
	var c := Fixture.config()
	c.events_enabled = false
	c.cash = 1.0e6
	c.power_market = PowerMarketData.config()
	var s := GameSim.new(c)
	Fixture.with_server(s)
	if surplus > 0.0:
		PowerSales.force_surplus(s, surplus)
	s.step(0.5)
	return s


func _card(s: GameSim) -> Dictionary:
	return TownPowerView.card(AppSnapshot.build(s))


func _build(d: Dictionary) -> void:
	var os := autofree(Control.new()) as Control
	assert_not_null(autofree(PowerSale.build(os, d)))
	var top := PowerSale.banner(os, d)
	if top:
		autofree(top)


func test_without_own_power_the_card_only_explains() -> void:
	var d := _card(_sim(0.0))
	assert_false(d.active)
	_build(d)


func test_numbers_and_offers() -> void:
	var d := _card(_sim(500.0))
	assert_true(d.active)
	assert_string_contains(d.sold_text, "kW")
	assert_string_contains(d.income_text, "/day")
	assert_eq(d.hint, "")
	assert_eq((d.offers as Array).size(), 3)
	assert_true(d.offers[0].open)
	assert_false(d.offers[0].risky)
	assert_true(d.offers[1].risky, "600 kW versprechen und 500 haben")
	assert_true(d.line.can_order)
	_build(d)


func test_hints_name_the_bottleneck() -> void:
	var thin := _sim(500.0)
	thin.power_market.line.level = 0
	thin.step(0.1)
	assert_string_contains(_card(thin).hint, "cable")
	assert_string_contains(_card(_sim(3900.0)).hint, "does not need")
	var none := _sim(500.0)
	none.sources.by_id(&"surplus").set("kw", 0.01)
	none.step(0.1)
	assert_string_contains(_card(none).hint, "left over")


func test_contract_shows_what_is_missing() -> void:
	var s := _sim(500.0)
	s.power_market.sign_contract(200.0, s.time_h)
	s.step(0.1)
	var d := _card(s)
	assert_eq(d.contract.level, AppViews.OK)
	assert_eq(d.offers, [])
	s.sources.by_id(&"surplus").set("kw", 0.0)
	s.step(0.1)
	d = _card(s)
	assert_true(d.contract.short)
	assert_eq(d.contract.level, AppViews.WARN)
	_build(d)


func test_plea_with_its_consequences() -> void:
	var s := _sim(500.0)
	s.power_market.ask(&"keep_lights", s.time_h)
	var d := _card(s)
	assert_eq((d.plea.tags as Array).size(), 2, "Training langsamer, Preis höher")
	_build(d)
	PowerSales.command(s, PowerSales.ANSWER, 1.0)
	d = _card(s)
	assert_true((d.plea as Dictionary).is_empty())
	assert_string_contains(d.promise, "50%")
	_build(d)


func test_the_party_has_a_banner() -> void:
	var s := _sim(500.0)
	s.power_market.force_stage(PowerMarket.ALL_OF_IT, s.time_h)
	assert_true(_card(s).party)
	_build(_card(s))
	PowerSales.command(s, PowerSales.SWITCH, 0.0)
	assert_false(_card(s).party)
