extends GutTest
## Tests für den Inferenz-Markt.


func _market(q := 50.0) -> InferenceMarket:
	var m := InferenceMarket.new()
	m.release("v0 Mini", q)
	return m


func _run(m: InferenceMarket, hours: float, ce: float) -> float:
	var income := 0.0
	var t := 0.0
	while t < hours:
		var r := m.step(0.05, ce)
		income += float(r.abo) + float(r.api)
		t += 0.05
	return income


func test_ohne_release_keine_kunden() -> void:
	var m := InferenceMarket.new()
	_run(m, 10.0, 100.0)
	assert_eq(m.users, 0.0)


func test_nutzer_wachsen_gegen_das_potenzial() -> void:
	var m := _market()
	_run(m, 72.0, 1000.0)
	assert_almost_eq(m.users, m.potential_users(), m.potential_users() * 0.05)
	assert_gt(m.subscribers, 0.0)
	assert_gt(m.mrr(), 0.0)


func test_bessere_qualitaet_mehr_potenzial() -> void:
	assert_gt(_market(60.0).potential_users(), _market(40.0).potential_users())
	assert_gt(_market(60.0).potential_devs(), _market(40.0).potential_devs())


func test_hoher_preis_weniger_konversion() -> void:
	var m := _market()
	var base := m.conversion()
	m.set_prices(40.0, 2.0)
	_run(m, 30.0, 1000.0)
	assert_lt(m.conversion(), base)


func test_preis_wirkt_verzoegert() -> void:
	var m := _market()
	m.set_prices(30.0, 2.0)
	m.step(0.05, 100.0)
	assert_lt(m.seen_sub_price, 13.0)


func test_zu_wenig_rechenleistung_vertreibt_kunden() -> void:
	var a := _market()
	var b := _market()
	_run(a, 24.0, 1000.0)
	_run(b, 24.0, 1000.0)
	_run(a, 12.0, 1000.0)
	_run(b, 12.0, a.demand_ce() * 0.3)
	assert_lt(b.service, 0.9)
	assert_lt(b.users, a.users)


func test_ohne_gratisstufe_weniger_nutzer_aber_alle_zahlen() -> void:
	var m := _market()
	m.free_tier = false
	_run(m, 48.0, 1000.0)
	assert_lt(m.users, _market().potential_users())
	assert_almost_eq(m.subscribers, m.users, m.users * 0.1 + 1.0)


func test_speichern_und_laden() -> void:
	var m := _market()
	_run(m, 10.0, 100.0)
	var n := InferenceMarket.new()
	n.load_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
	assert_true(n.released)
	assert_almost_eq(n.users, m.users, 0.001)
