extends GutTest
## Fußabdruck in der GameSim: Stufenwechsel als Meldung, Straßenfest, Speichern.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")


func _sim() -> GameSim:
	var c := Fixture.config_with_hall()
	c.cash = 50000.0
	return GameSim.new(c)


func _of(s: GameSim, type: StringName) -> Array:
	return s.take_events().filter(func(e: Dictionary) -> bool: return e.type == type)


func test_leere_garage_bleibt_ruhig() -> void:
	var s := _sim()
	s.take_events()
	s.step(48.0)
	assert_eq(_of(s, &"neighbors"), [], "ohne Server kein Ärger")
	var g: Dictionary = s.sites_public()[0]
	assert_eq(g.neighbors, 0)
	assert_gt(float(g.acceptance), 0.8)


func test_stufe_wird_gemeldet() -> void:
	var s := _sim()
	s.take_events()
	s.force_footprint(2)
	var ev := _of(s, &"neighbors")
	assert_eq(ev.size(), 1)
	assert_eq(ev[0].stage, 2)
	assert_true(ev[0].up)
	assert_true(ev[0].main, "die Garage ist der Hauptstandort")
	assert_eq(s.sites_public()[0].neighbors, 2)


func test_strassenfest_kostet_und_beruhigt() -> void:
	var s := _sim()
	s.force_footprint(2)
	s.take_events()
	var cash := s.ledger.cash
	var r := s.sponsor_party(&"garage")
	assert_true(r.ok)
	assert_almost_eq(s.ledger.cash, cash - 1500.0, 0.01)
	assert_eq(s.ledger.entries[-1].category, &"gemeinde")
	var ev := _of(s, &"street_party")
	assert_eq(ev.size(), 1)
	assert_lt(int(ev[0].stage), 2, "Wohlwollen senkt die Stufe")
	assert_false(s.sponsor_party(&"garage").ok, "Pause bis zum nächsten Fest")
	assert_gt(float(s.sites_public()[0].party_in_h), 0.0)
	s.step(Footprint.PARTY_COOLDOWN_H + 0.5)
	assert_eq(float(s.sites_public()[0].party_in_h), 0.0)


func test_strassenfest_nur_fuer_gemietete_standorte() -> void:
	var s := _sim()
	assert_false(s.sponsor_party(&"hall").ok)
	assert_false(s.sponsor_party(&"nirgends").ok)


func test_strassenfest_braucht_geld() -> void:
	var s := _sim()
	s.ledger.cash = 0.0
	s.ledger.credit_limit = 0.0
	assert_false(s.sponsor_party(&"garage").ok)


func test_halle_ist_gelassener() -> void:
	var s := _sim()
	s.funding.seed_done = true
	assert_true(s.rent_site(&"hall").ok)
	var h: Footprint = s.sites.get_site(&"hall").footprint
	assert_almost_eq(h.sensitivity, 1.0, 0.001, "Fixture ohne eigenen Wert")
	var hall: SiteData = load("res://data/sites/hall.tres")
	assert_lt(hall.neighbor_sensitivity, 0.5, "im Gewerbegebiet stört das Summen kaum")
	assert_gt(hall.party_cost, SimConfig.load_site().party_cost)


func test_speichern_und_laden() -> void:
	var s := _sim()
	s.force_footprint(3)
	s.sponsor_party(&"garage")
	var t := _sim()
	t.load_dict(s.to_dict())
	var a: Footprint = s.sites.get_site(&"garage").footprint
	var b: Footprint = t.sites.get_site(&"garage").footprint
	assert_eq(b.stage, a.stage)
	assert_almost_eq(b.goodwill, a.goodwill, 0.0001)
	assert_almost_eq(b.party_ready_h, a.party_ready_h, 0.0001)
