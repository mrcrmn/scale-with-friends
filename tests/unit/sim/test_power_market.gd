extends GutTest
## Regeln des Stromverkaufs an die Stadt (PowerMarket): Preis, Leitung, Liefervertrag, Stufen, Bitten.

const TOWN := 2000.0


func _market(config := {}) -> PowerMarket:
	var c := {"line": [{"kw": 250.0}, {"kw": 4000.0, "cost": 1000.0, "hours": 10.0}], "contracts": [200.0, 1000.0]}
	c.merge(config, true)
	return PowerMarket.new(c)


func _plea(id: StringName, extra := {}) -> Dictionary:
	var p := {"id": id, "title": "Title", "text": "Please", "yes_text": "Thanks", "no_text": "Oh", "silent_text": "Hello?",
		"min_stage": 1, "answer_h": 4.0, "trust_yes": 0.1, "trust_no": -0.05, "trust_silent": -0.05}
	p.merge(extra, true)
	return p


func _run(m: PowerMarket, hours: float, surplus: float, from := 0.0, extra := {}) -> Dictionary:
	var out := {"income": 0.0, "penalty": 0.0, "events": [], "now": from}
	for i in roundi(hours / 0.05):
		out.now = from + (i + 1) * 0.05
		var env := {"now": out.now, "hour": fposmod(9.0 + out.now, 24.0), "surplus_kw": surplus, "town_kw": TOWN, "price_kwh": 0.3}
		env.merge(extra, true)
		var r := m.step(0.05, env)
		out.income += float(r.income)
		out.penalty += float(r.penalty)
		out.events.append_array(r.events)
	return out


func _of(events: Array, type: StringName) -> Array:
	return events.filter(func(e: Dictionary) -> bool: return e.type == type)


func _full_line(m: PowerMarket) -> PowerMarket:
	m.line.level = 1
	return m


# --- Preis und Leitung -------------------------------------------------------------------

func test_the_line_and_the_town_limit_what_is_sold() -> void:
	var m := _market()
	_run(m, 0.05, 1000.0)
	assert_eq(m.sold_kw, 250.0, "dünne Leitung")
	assert_eq(m.wasted_kw, 750.0)
	_full_line(m)
	_run(m, 0.05, 5000.0)
	assert_eq(m.sold_kw, TOWN, "mehr braucht die Stadt nicht")


func test_price_follows_the_hour_and_falls_with_supply() -> void:
	var m := _market()
	assert_gt(m.price_at(PowerGrid.price_at(19.0), 0.0), m.price_at(PowerGrid.price_at(3.0), 0.0))
	assert_lt(m.price_at(0.3, 1.0), m.price_at(0.3, 0.2))
	assert_lt(m.price_at(0.3, 0.0), 0.3, "die Stadt zahlt weniger, als sie verlangt")
	assert_gt(m.price_at(0.0, 1.0), 0.0, "verschenken muss man nichts")


func test_more_power_never_earns_less_but_less_and_less_extra() -> void:
	var last := 0.0
	var step := INF
	for kw: float in [500.0, 1000.0, 1500.0, 2000.0]:
		var income := kw * _market().price_at(0.3, kw / TOWN)
		assert_gt(income, last * 0.999)
		assert_lt(income - last, step)
		step = income - last
		last = income


func test_a_thicker_line_takes_time_and_trust_shortens_it() -> void:
	var m := _market()
	assert_eq(m.line_problem(), "")
	m.line.order(0.0, m.wait_factor())
	assert_ne(m.line_problem(), "", "nur eine Baustelle auf einmal")
	var r := _run(m, 11.0, 0.0)
	assert_eq(_of(r.events, &"town_line_ready").size(), 1)
	assert_eq(m.line.kw(), 4000.0)
	assert_ne(m.line_problem(), "", "dicker geht es nicht")
	m.trust = 1.0
	var loved := m.wait_factor()
	m.trust = 0.0
	assert_gt(m.wait_factor(), loved)


func test_nothing_to_sell_changes_nothing() -> void:
	var m := _market({"pleas": [_plea(&"a")]})
	var r := _run(m, 100.0, 0.0, 0.0, {"scarce": true})
	assert_eq(r.income, 0.0)
	assert_eq(r.events, [])
	assert_eq(m.trust, 0.5)


# --- Vertrag -----------------------------------------------------------------------------

func test_contract_needs_a_line_that_carries_it() -> void:
	var m := _market()
	assert_ne(m.contract_problem(1000.0, 0.0), "")
	assert_false(m.sign_contract(1000.0, 0.0).ok)
	assert_false(m.sign_contract(123.0, 0.0).ok, "krumme Zahl aus dem Netz")
	assert_true(m.sign_contract(200.0, 0.0).ok)
	assert_false(m.sign_contract(200.0, 0.0).ok, "nur ein Vertrag")


func test_contract_pays_a_fixed_price_above_the_market() -> void:
	var spot := _run(_market(), 24.0, 200.0)
	var m := _market()
	m.sign_contract(200.0, 0.0)
	var r := _run(m, 24.0, 200.0)
	assert_gt(r.income, spot.income * 1.1)
	assert_eq(r.penalty, 0.0)
	assert_eq(int(m.contract.good), 1)
	assert_gt(m.trust, 0.5)


func test_short_delivery_costs_money_trust_and_finally_the_contract() -> void:
	var m := _market()
	m.sign_contract(200.0, 0.0)
	var r := _run(m, 24.0, 50.0)
	assert_eq(_of(r.events, &"town_short").size(), 1, "ein Anruf je Abrechnung")
	assert_eq(_of(r.events, &"town_penalty").size(), 1)
	assert_gt(r.penalty, r.income, "mehr Strafe als Ertrag")
	assert_lt(m.trust, 0.5)
	r = _run(m, 48.0, 50.0, 24.0)
	assert_eq(_of(r.events, &"town_contract_lost").size(), 1)
	assert_true(m.contract.is_empty())
	assert_ne(m.contract_problem(200.0, 73.0), "", "erst einmal kein neuer")
	assert_eq(m.contract_problem(200.0, 72.0 + PowerMarket.BLOCK_H + 1.0), "")


func test_a_short_gap_is_forgiven() -> void:
	var m := _market()
	m.sign_contract(200.0, 0.0)
	_run(m, 1.0, 0.0)
	var r := _run(m, 23.0, 200.0, 1.0)
	assert_eq(r.penalty, 0.0, "eine Stunde von 24 zählt noch als zuverlässig")
	assert_true(m.cancel_contract())
	assert_false(m.cancel_contract())


# --- Anteil und Stufen ---------------------------------------------------------------------

func test_share_climbs_in_stages_and_the_big_moment_comes_once() -> void:
	var m := _full_line(_market())
	var r := _run(m, 60.0, TOWN)
	var stages := _of(r.events, &"town_stage")
	assert_eq(stages.map(func(e: Dictionary) -> int: return int(e.stage)), [1, 2, 3, 4])
	assert_eq(_of(r.events, &"town_powered").size(), 1)
	assert_eq(_of(r.events, &"town_first_power").size(), 1)
	assert_true(m.can_switch())
	# Ausfall: die Stufen fallen, die Feier kommt nicht noch einmal
	r = _run(m, 60.0, 0.0, 60.0)
	assert_eq(m.stage, 0)
	assert_false(_of(r.events, &"town_stage").any(func(e: Dictionary) -> bool: return e.up))
	r = _run(m, 60.0, TOWN, 120.0)
	assert_eq(m.stage, 4)
	assert_eq(_of(r.events, &"town_powered").size(), 0)
	assert_true(m.flip_switch(200.0))
	assert_false(m.flip_switch(201.0), "der Schalter geht nur einmal")


func test_a_stage_does_not_flicker_at_its_threshold() -> void:
	var m := _market()
	assert_eq(m.stage_for(0.25, 1), 2)
	assert_eq(m.stage_for(0.20, 2), 2, "hält noch")
	assert_eq(m.stage_for(0.14, 2), 1)
	assert_eq(m.stage_for(1.0, 0), 4)


# --- Bürgermeister -------------------------------------------------------------------------

func test_the_mayor_calls_after_the_first_stage_and_waits_for_an_answer() -> void:
	var m := _market({"pleas": [_plea(&"a", {"lasts_h": 5.0, "training": 0.5, "price": 1.5})]})
	var r := _run(m, 20.0, 200.0)
	var calls := _of(r.events, &"town_plea")
	assert_eq(calls.size(), 1)
	assert_eq(calls[0].text, "Please")
	assert_eq(_of(r.events, &"town_answer").size(), 1, "keine Antwort ist auch eine")
	assert_eq(_of(r.events, &"town_answer")[0].answer, PowerMarket.SILENT)
	assert_lt(m.trust, 0.5)


func test_saying_yes_slows_training_for_a_while_and_pays_better() -> void:
	var m := _market({"pleas": [_plea(&"a", {"lasts_h": 5.0, "training": 0.5, "price": 1.5})]})
	_run(m, 1.0, 200.0)
	var before := m.price_at(0.3, 0.1)
	m.ask(&"a", 1.0)
	var r := m.answer(true, 1.0)
	assert_true(r.ok)
	assert_eq(m.training_factor(), 0.5)
	assert_gt(m.price_at(0.3, 0.1), before)
	assert_gt(m.trust, 0.5)
	assert_false(m.answer(true, 1.0).ok, "schon geantwortet")
	_run(m, 5.1, 200.0, 1.0)
	assert_eq(m.training_factor(), 1.0, "nach ein paar Stunden ist alles wieder normal")


func test_saying_no_is_allowed() -> void:
	var m := _market({"pleas": [_plea(&"a", {"lasts_h": 5.0, "training": 0.5, "cash": 100.0})]})
	m.ask(&"a", 1.0)
	var r := m.answer(false, 1.0)
	assert_eq(r.cash, 0.0)
	assert_eq(m.training_factor(), 1.0)
	assert_almost_eq(m.trust, 0.45, 0.001)


func test_scarcity_brings_the_urgent_plea_only_while_training() -> void:
	var pleas := [_plea(&"calm"), _plea(&"lights", {"urgent": true, "needs_training": true})]
	var m := _market({"pleas": pleas})
	m.stage = 1
	m.share = 0.1
	assert_eq(_of(_run(m, 1.0, 200.0, 0.0, {"scarce": true}).events, &"town_plea").size(), 0, "nichts zu entscheiden")
	var calls := _of(_run(m, 1.0, 200.0, 1.0, {"scarce": true, "training": true}).events, &"town_plea")
	assert_eq(calls.size(), 1)
	assert_eq(calls[0].id, &"lights")


func test_hours_and_once() -> void:
	var m := _market({"pleas": [_plea(&"night", {"from_h": 22.0, "to_h": 4.0}), _plea(&"one", {"once": true})]})
	m.stage = 1
	assert_true(m.eligible(&"night", {"hour": 23.0}))
	assert_true(m.eligible(&"night", {"hour": 2.0}))
	assert_false(m.eligible(&"night", {"hour": 12.0}))
	m.ask(&"one", 0.0)
	m.answer(false, 0.0)
	assert_false(m.eligible(&"one", {"hour": 12.0}))


# --- Speichern und Daten ---------------------------------------------------------------------

func test_save_and_load_continue_identically() -> void:
	var config := {"pleas": [_plea(&"a", {"lasts_h": 9.0, "training": 0.7}), _plea(&"b")]}
	var a := _full_line(_market(config))
	a.sign_contract(200.0, 0.0)
	_run(a, 30.0, 900.0)
	var b := _market(config)
	b.load_dict(JSON.parse_string(JSON.stringify(a.to_dict())))
	assert_eq(b.stage, a.stage)
	var ra := _run(a, 60.0, 900.0, 30.0)
	var rb := _run(b, 60.0, 900.0, 30.0)
	assert_almost_eq(float(rb.income), float(ra.income), 0.01)
	assert_eq(rb.events.map(func(e: Dictionary) -> String: return String(e.type)), ra.events.map(func(e: Dictionary) -> String: return String(e.type)))


func test_an_unknown_plea_in_a_save_is_dropped() -> void:
	var m := _market()
	m.load_dict({"plea": {"id": "gone", "asked": 0.0, "until": 5.0}})
	assert_true(m.plea.is_empty())


func test_the_data_file_is_complete() -> void:
	var c := PowerMarketData.config()
	assert_gt((c.pleas as Array).size(), 4)
	assert_eq((c.stages as Array).size(), PowerMarket.ALL_OF_IT)
	for p: Dictionary in c.pleas:
		for key: String in ["title", "text", "yes_label", "no_label", "yes_text", "no_text", "silent_text"]:
			assert_ne(String(p[key]), "", "%s fehlt bei %s" % [key, p.id])
		assert_true(FileAccess.file_exists("res://assets/ui/icons/%s.svg" % p.icon), "Icon %s" % p.icon)
		assert_gt(float(p.trust_yes), float(p.trust_no), "helfen lohnt sich: %s" % p.id)
	assert_eq(float((c.line as Array)[0].cost), 0.0)
