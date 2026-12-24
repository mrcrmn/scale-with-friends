extends GutTest
## Tests für die App-Befehle (später per RPC vom Gast zum Host).

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")


func _sim() -> GameSim:
	return GameSim.new(Fixture.config())


func test_bestellen() -> void:
	var s := _sim()
	var r := AppCommands.apply(s, AppCommands.order(&"gpu_verdia"))
	assert_true(r.ok)
	assert_eq(s.orders.orders.size(), 1)


func test_menge_wird_begrenzt() -> void:
	assert_eq(AppCommands.sanitize({"cmd": "order", "item": "fan_frostbyte", "qty": 999}).qty, AppCommands.MAX_QTY)
	assert_eq(AppCommands.sanitize({"cmd": "order", "item": "fan_frostbyte", "qty": -3}).qty, 1)


func test_unsinn_wird_abgelehnt() -> void:
	var s := _sim()
	for raw: Variant in [null, 42, "order", {}, {"cmd": "explode"}, {"cmd": "order"}, {"cmd": "order", "item": 5},
			{"cmd": "set_prices", "sub": "free", "api": 1.0}, {"cmd": "set_free_tier", "on": 1},
			{"cmd": "hire", "id": ""}]:
		var r := AppCommands.apply(s, raw)
		assert_false(r.ok, "abgelehnt: %s" % str(raw))
	assert_eq(s.ledger.cash, 12000.0, "nichts ausgegeben")


func test_unendlich_wird_entschaerft() -> void:
	var c := AppCommands.sanitize({"cmd": "set_allocation", "inference": INF, "training": NAN, "research": -1.0})
	assert_eq(c.inference, 0.0)
	assert_eq(c.training, 0.0)
	assert_eq(c.research, 0.0)


func test_mining_anteil() -> void:
	var s := _sim()
	assert_true(AppCommands.apply(s, AppCommands.set_allocation(0.5, 0.0, 0.0, 0.5)).ok)
	assert_almost_eq(float(s.pool.alloc[&"mining"]), 0.5, 0.001)
	assert_eq(AppCommands.sanitize({"cmd": "set_allocation", "inference": 1.0, "training": 0.0, "research": 0.0, "mining": NAN}).mining, 0.0)
	assert_true(AppCommands.sanitize({"cmd": "set_allocation", "inference": 1.0, "training": 0.0, "research": 0.0, "mining": "all"}).is_empty())


func test_allokation_und_preise() -> void:
	var s := _sim()
	assert_true(AppCommands.apply(s, AppCommands.set_allocation(0.5, 0.5, 0.0)).ok)
	assert_true(AppCommands.apply(s, AppCommands.set_prices(12.0, 2.0)).ok)
	assert_almost_eq(float(s.stats().sub_price), 12.0, 0.01)


func test_fehlergrund_der_sim_kommt_durch() -> void:
	var r := AppCommands.apply(_sim(), AppCommands.release_model())
	assert_false(r.ok)
	assert_ne(r.reason, "Unknown command")


func test_befehle_ueberleben_das_netz() -> void:
	var c := AppCommands.order(&"gpu_verdia", 2)
	var back: Variant = bytes_to_var(var_to_bytes(c))
	assert_eq(AppCommands.sanitize(back), c)
	c = AppCommands.order(&"gpu_verdia", 2, &"hall")
	assert_eq(AppCommands.sanitize(bytes_to_var(var_to_bytes(c))), c, "mit Lieferziel")
	assert_eq(AppCommands.sanitize({"cmd": "order", "item": "gpu_verdia", "to": 7}), AppCommands.order(&"gpu_verdia"), "Unsinn fällt weg")


func test_forschungsziel() -> void:
	assert_eq(AppCommands.sanitize({"cmd": "set_research", "node": "fast_network"}), AppCommands.set_research(&"fast_network"))
	assert_eq(AppCommands.sanitize({"cmd": "set_research", "node": ""}), AppCommands.set_research(&""))
	assert_eq(AppCommands.sanitize({"cmd": "set_research", "node": 42}), {})


func test_sicherungsmodus_und_evaluation() -> void:
	assert_eq(AppCommands.sanitize({"cmd": "set_save_mode", "mode": "rare"}), AppCommands.set_save_mode(&"rare"))
	assert_eq(AppCommands.sanitize({"cmd": "set_save_mode", "mode": "never"}), {})
	assert_eq(AppCommands.sanitize({"cmd": "set_save_mode", "mode": 3}), {})
	var s := _sim()
	assert_true(AppCommands.apply(s, AppCommands.set_save_mode(&"often")).ok)
	assert_eq(s.save_mode, &"often")
	var r := AppCommands.apply(s, AppCommands.evaluate_model())
	assert_false(r.ok, "ohne Training nichts zu prüfen")
	assert_ne(r.reason, "Unknown command")


func test_standort_mieten() -> void:
	var c := Fixture.config_with_hall()
	c.cash = 100000.0
	var s := GameSim.new(c)
	assert_true(AppCommands.sanitize({"cmd": "rent_site", "site": 5}).is_empty(), "Zahl ist keine ID")
	assert_true(AppCommands.sanitize({"cmd": "rent_site"}).is_empty())
	var r := AppCommands.apply(s, AppCommands.rent_site(&"hall"))
	assert_false(r.ok, "vor der Seed-Runde gesperrt")
	s.funding.seed_done = true
	var cmd: Variant = bytes_to_var(var_to_bytes(AppCommands.rent_site(&"hall")))
	assert_true(AppCommands.apply(s, cmd).ok)
	assert_eq(s.site_tier, 2)
	assert_false(AppCommands.apply(s, AppCommands.rent_site(&"nowhere")).ok)


func test_strassenfest_sponsern() -> void:
	var s := GameSim.new(Fixture.config_with_hall())
	assert_true(AppCommands.sanitize({"cmd": "sponsor_party", "site": []}).is_empty())
	assert_true(AppCommands.sanitize({"cmd": "sponsor_party"}).is_empty())
	var cmd := AppCommands.sanitize(bytes_to_var(var_to_bytes({"cmd": "sponsor_party", "site": "garage"})))
	assert_eq(cmd.cmd, AppCommands.SPONSOR_PARTY)
	var cash := s.ledger.cash
	assert_true(AppCommands.apply(s, cmd).ok)
	assert_lt(s.ledger.cash, cash)
	assert_false(AppCommands.apply(s, cmd).ok, "gleich noch eins geht nicht")
