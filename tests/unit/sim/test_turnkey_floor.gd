extends GutTest
## Schlüsselfertige Racks: bestellen, abstellen, auspacken, einschalten, warten, in Zahlung geben.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")
const RACK := &"airack_test"


func _sim(cash := 1000000.0) -> GameSim:
	var c := Fixture.config_with_hall()
	c.cash = cash
	(c.catalog as Array).append({"id": RACK, "name": "Test Rack", "price": 100000.0, "kind": &"turnkey", "hours": 2.0, "stock": -1, "site": &"hall"})
	c.hardware[RACK] = {"kind": &"turnkey", "ce": 200.0, "idle_kw": 1.0, "max_kw": 5.0, "trays": 10, "failure_rate": 0.0, "heat_share": 0.25}
	for s: Dictionary in c.sites:
		s.feeds = 8
		s.feed_kw = 10.0
	var sim := GameSim.new(c)
	sim.funding.seed_done = true
	sim.rent_site(&"hall")
	sim.take_events()
	return sim


## Bestellen, liefern, auspacken und einschalten
func _running(s: GameSim) -> void:
	s.order(RACK)
	s.step(2.5)
	s.turnkey_action(0, TurnkeyFloor.UNPACK)
	s.turnkey_action(0, TurnkeyFloor.POWER)
	s.step(0.1)


func test_only_sold_with_a_hall() -> void:
	var c := Fixture.config_with_hall()
	(c.catalog as Array).append({"id": RACK, "name": "Test Rack", "price": 1.0, "kind": &"turnkey", "hours": 2.0, "stock": -1, "site": &"hall"})
	assert_false(GameSim.new(c).order(RACK).ok)


func test_crew_puts_the_crate_on_the_first_spot() -> void:
	var s := _sim()
	assert_true(s.order(RACK).ok)
	assert_eq(s.floor_racks.used(), 0, "noch unterwegs")
	s.step(2.5)
	assert_eq(s.floor_racks.state(0), TurnkeyFloor.CRATE)
	assert_has(Fixture.types(s.take_events()), &"turnkey_placed")
	assert_eq(s.orders.open_orders().size(), 0, "Bestellung erledigt")
	assert_almost_eq(s.pool.total_ce(), 0.0, 0.01, "in der Kiste rechnet nichts")


func test_unpack_then_power_up_gives_compute() -> void:
	var s := _sim()
	s.order(RACK)
	s.step(2.5)
	assert_false(s.turnkey_action(0, TurnkeyFloor.POWER).ok, "erst auspacken")
	assert_true(s.turnkey_action(0, TurnkeyFloor.UNPACK).ok)
	assert_true(s.turnkey_action(0, TurnkeyFloor.POWER).ok)
	assert_false(s.turnkey_action(0, TurnkeyFloor.POWER).ok, "läuft schon")
	s.step(0.1)
	assert_almost_eq(s.pool.total_ce(), 200.0, 0.01)
	assert_eq(s.pool.working_gpus(), 0, "zählt nicht als einzelne Grafikkarten")
	assert_eq(int(s.pool.site_counts(&"hall").turnkey), 1)


func test_busbar_carries_a_rack_the_sockets_could_not() -> void:
	var s := _sim()
	_running(s)
	s.pool.utilization = 1.0
	s.step(0.5)
	var g := s.sites.grid_of(&"hall")
	assert_eq(g.circuits.size(), g.sockets() + 8)
	assert_true(g.is_powered(g.sockets()), "der Abgang hält")
	assert_gt(float(g.circuits[g.sockets()].load_kw), 0.9)


func test_liquid_cooling_keeps_heat_out_of_the_hall() -> void:
	var s := _sim()
	_running(s)
	assert_almost_eq(s.pool.heat_kw(&"hall"), s.pool.it_kw(&"hall") * 0.25, 0.001)


func test_no_order_without_a_free_spot() -> void:
	var s := _sim(5000000.0)
	assert_true(s.order(RACK, 6).ok)
	assert_true(s.order(RACK, 2).ok)
	assert_false(s.order(RACK).ok, "acht sind unterwegs")
	s.step(2.5)
	assert_eq(s.floor_racks.used(), 8)
	assert_false(s.order(RACK).ok, "alles voll")
	assert_true(s.turnkey_action(3, TurnkeyFloor.TRADE_IN).ok)
	assert_true(s.order(RACK).ok)
	s.step(2.5)
	assert_eq(s.floor_racks.state(3), TurnkeyFloor.CRATE, "kommt auf den frei gewordenen Platz")


func test_crew_waits_when_the_car_is_in_the_way() -> void:
	var s := _sim()
	for i: int in TurnkeyFloor.spots_at(TurnkeyFloor.HALL):
		s.floor_racks.blocked[i] = true
	s.order(RACK)
	s.step(2.5)
	s.step(0.1)
	assert_eq(s.floor_racks.used(), 0)
	assert_eq(Fixture.of_type(s.take_events(), &"turnkey_blocked").size(), 1, "nur einmal melden")
	s.floor_racks.blocked.clear()
	s.step(0.1)
	assert_eq(s.floor_racks.used(), 1)


func test_dead_tray_costs_compute_until_swapped() -> void:
	var s := _sim()
	_running(s)
	s.pool.gpus[TurnkeyFloor.uid_of(0) + 1].failed = true
	assert_almost_eq(s.pool.total_ce(), 180.0, 0.01)
	var cash := s.ledger.cash
	assert_true(s.turnkey_action(0, TurnkeyFloor.SERVICE).ok)
	assert_almost_eq(s.ledger.cash, cash - 100000.0 * TurnkeyFloor.TRAY_SHARE, 0.01)
	assert_almost_eq(s.pool.total_ce(), 200.0, 0.01)
	assert_false(s.turnkey_action(0, TurnkeyFloor.SERVICE).ok, "nichts mehr kaputt")


func test_trade_in_pays_back_a_part() -> void:
	var s := _sim()
	_running(s)
	var cash := s.ledger.cash
	assert_true(s.turnkey_action(0, TurnkeyFloor.TRADE_IN).ok)
	assert_almost_eq(s.ledger.cash - cash, 100000.0 * TurnkeyFloor.REFUND_USED, 0.01)
	assert_eq(s.floor_racks.used(), 0)
	assert_eq(s.pool.servers.size(), 0)
	assert_eq(s.pool.gpus.size(), 0)


func test_survives_save_and_load() -> void:
	var s := _sim()
	_running(s)
	s.order(RACK)
	var d: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict()))
	var other := _sim()
	other.load_dict(d)
	other.step(0.1)
	assert_eq(other.floor_racks.state(0), TurnkeyFloor.ON)
	assert_almost_eq(other.pool.total_ce(), 200.0, 0.01)
	other.step(2.5)
	assert_eq(other.floor_racks.state(1), TurnkeyFloor.CRATE, "die offene Lieferung kommt noch")


func test_rack_sync_leaves_turnkey_racks_alone() -> void:
	var s := _sim()
	_running(s)
	RackSimBridge.sync_all([], s)
	assert_true(s.pool.servers.has(TurnkeyFloor.uid_of(0)))


func test_command_is_checked() -> void:
	var s := _sim()
	s.order(RACK)
	s.step(2.5)
	assert_eq(AppCommands.sanitize({"cmd": "turnkey", "spot": 0, "what": "explode"}), {})
	assert_false(AppCommands.apply(s, AppCommands.turnkey(99, TurnkeyFloor.UNPACK)).ok)
	assert_true(AppCommands.apply(s, {"cmd": "turnkey", "spot": 0.0, "what": "unpack"}).ok)


func test_view_names_the_next_step() -> void:
	var s := _sim()
	s.order(RACK)
	s.step(2.5)
	var v := TurnkeyView.build(AppSnapshot.build(s))
	assert_true(v.show)
	assert_eq(int(v.free), 7)
	assert_string_contains(v.rows[0].hint, "Unpack")
	assert_string_contains(TurnkeyView.prompt(s, 0), "Unpack")
	assert_eq(TurnkeyView.prompt(s, 1), "")


## Die echten Daten: jedes Rack passt an seinen Abgang und schlägt die beste Einzelkarte je Euro nicht grundlos.
func test_real_racks_fit_the_busbar() -> void:
	var cfg := SimConfig.from_site(load("res://data/sites/garage.tres"))
	var offers: Array = (cfg.catalog as Array).filter(func(o: Dictionary) -> bool: return o.kind == TurnkeyFloor.KIND)
	for site: StringName in TurnkeyFloor.BAYS:
		var s: Dictionary = (cfg.sites as Array).filter(func(x: Dictionary) -> bool: return x.id == site)[0]
		var here := offers.filter(func(o: Dictionary) -> bool: return o.site == site)
		assert_eq(here.size(), 4, "vier Angebote für %s" % site)
		for o: Dictionary in here:
			var spec: Dictionary = cfg.hardware[o.id]
			assert_lt(float(spec.max_kw), float(s.feed_kw), "%s am eigenen Abgang" % o.id)
			assert_gt(float(spec.ce), 96.0 * 2.0, "%s ist deutlich stärker als die stärkste Karte" % o.id)
		assert_eq(int(s.feeds), TurnkeyFloor.spots_at(site).size())
