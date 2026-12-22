extends GutTest
## Stromnetz des Tals in der Simulation: Rechenzentrum zieht zu viel, ein Viertel wird dunkel, die
## Nachbarn protestieren und das Umspannwerk lässt die Firma warten. Garage und Halle bleiben verschont.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")
const DC := TurnkeyFloor.DATACENTER
const ROW := &"row_test"


## Fertiges Rechenzentrum mit so vielen Reihen zu je 200 kW, alle voll ausgelastet
func _sim(rows: int, hour := 19.5) -> GameSim:
	var c := Fixture.config_with_hall()
	c.cash = 9.0e6
	c.start_hour = hour
	c.events_enabled = false
	c.valley = SimConfig.valley(load(SimConfig.VALLEY))
	(c.sites as Array).append({"id": DC, "name": "Data Center", "tier": 3, "circuits": 2, "circuit_kw": 1000.0,
		"site_kw": 5000.0, "feeds": 24, "feed_kw": 250.0, "k_walls": 80.0, "k_door": 4.0, "heat_capacity": 400.0,
		"hookup": [{"kw": 5000.0}, {"kw": 6000.0, "cost": 1000.0, "hours": 10.0}], "neighbor_sensitivity": 0.02})
	c.hardware[ROW] = {"kind": &"turnkey", "ce": 1000.0, "idle_kw": 10.0, "max_kw": 200.0, "trays": 10, "failure_rate": 0.0, "heat_share": 0.0}
	var s := GameSim.new(c)
	s.sites.rent(DC)
	for i in rows:
		s.pool.add_server(1000 + i, 10.0, 2 + i, DC)
		s.pool.servers[1000 + i].heat_share = 0.0      # wassergekühlt: Hitze drosselt hier nicht
		s.pool.add_gpu(2000 + i, 1000 + i, {"ce": 1000.0, "idle_kw": 0.0, "max_kw": 190.0, "failure_rate": 0.0}, 100.0)
	s.set_allocation(0.0, 0.0, 1.0)      # Forschung lastet immer aus
	return s


func _wait(s: GameSim, hours: float) -> Array:
	for i in roundi(hours / 0.05):
		s.step(0.05)
	return s.take_events()


func _of(events: Array, type: StringName) -> Array:
	return Fixture.of_type(events, type)


func test_the_garage_never_notices() -> void:
	var s := GameSim.new(Fixture.config())
	Fixture.with_server(s)
	var events := _wait(s, 48.0)
	assert_eq(events.filter(func(e: Dictionary) -> bool: return String(e.type).begins_with("grid_")), [])
	assert_eq(s.power_price(), PowerGrid.price_at(s.clock.hours) * s.events.factor(&"power_price"), "Haustarif")
	assert_true(s.pool.caps.is_empty())


func test_too_much_compute_in_the_evening_darkens_main_street() -> void:
	var s := _sim(5)
	var events := _wait(s, 1.0)
	assert_eq(_of(events, &"grid_overload").size(), 1)
	assert_eq(s.valley.dark, &"residential")
	var angry := _of(events, &"neighbors")
	assert_eq(angry.size(), 1, "eine Meldung, nicht eine je Standort")
	assert_eq(int(angry[0].stage), 3)
	assert_eq(angry[0].why, &"outage")
	assert_eq((s.sites.main().footprint as Footprint).stage, 3, "Protest vor der Garage")
	# Der Ärger verraucht nach ein paar Tagen
	for i in 5:
		s.pool.remove_server(1000 + i)
	_wait(s, 60.0)
	assert_eq((s.sites.main().footprint as Footprint).stage, 0)


func test_street_party_calms_the_street() -> void:
	var s := _sim(5)
	_wait(s, 1.0)
	assert_true(s.sponsor_party(&"garage").ok)
	assert_lt((s.sites.main().footprint as Footprint).stage, 3)


func test_unpopular_companies_wait_longer_at_the_substation() -> void:
	var calm := _sim(0)
	calm.order_hookup(DC)
	var angry := _sim(5)
	_wait(angry, 1.0)
	angry.order_hookup(DC)
	var hours := [calm, angry].map(func(s: GameSim) -> float: return float(_of(s.take_events(), &"hookup_ordered")[0].hours))
	assert_lt(hours[0], 8.0, "beliebt: kürzer als geplant (10 h)")
	assert_gt(hours[1], 13.0)


func test_substation_throttles_the_racks() -> void:
	var s := _sim(20)
	_wait(s, 2.0)
	var kw := (s.sites.grid_of(DC) as PowerGrid).total_kw
	assert_between(kw, 100.0, s.valley.limit_kw() * 1.02)
	assert_lt(s.ce_total, 10000.0, "von 20.000 CE bleibt abends weniger als die Hälfte")
	assert_eq(s.sites.grid_of(DC).main_tripped, false)
	assert_eq(s.stats().ce, s.ce_total)
	# Nachts ist wieder Platz
	_wait(s, 8.0)
	assert_gt(s.ce_total, 11000.0)


func test_considerate_companies_keep_the_lights_on() -> void:
	var s := _sim(20)
	assert_true(AppCommands.apply(s, AppCommands.set_grid_policy(ValleyGrid.SHARE)).ok)
	var events := _wait(s, 1.5)
	assert_lt(s.ce_total, 6000.0, "dafür rechnet abends kaum noch etwas")
	events.append_array(_wait(s, 48.0))
	assert_eq(_of(events, &"grid_overload"), [])
	assert_eq(s.valley.dark, &"")


func test_own_power_unloads_the_valley() -> void:
	var s := _sim(5)
	var plant := SourceRoster.make(&"test_source")
	plant.id = &"plant"
	plant.set("kw", 700.0)
	s.sources.add(plant)
	var events := _wait(s, 3.0)
	assert_eq(_of(events, &"grid_overload"), [])
	assert_almost_eq(s.valley.bought_kw, s.sources.bought_kw, 0.01)
	assert_lt(s.valley.bought_kw, 400.0)
	assert_true(s.pool.caps.is_empty(), "eigener Strom wird nicht gedrosselt")


func test_large_customers_pay_the_market_price() -> void:
	var s := _sim(5)
	_wait(s, 0.5)
	assert_gt(s.power_price(), PowerGrid.price_at(s.clock.hours) * 1.3, "knapper Abend")


func test_one_warning_per_day() -> void:
	var s := _sim(3, 12.0)
	var n := _of(_wait(s, 60.0), &"grid_tight").size()
	assert_eq(n, 3, "ein Abend, eine Meldung")


func test_guests_and_saves_get_the_same_state() -> void:
	var s := _sim(5)
	_wait(s, 1.0)
	s.valley.set_policy(ValleyGrid.SHARE)
	var copy := _sim(0)
	copy.load_dict(bytes_to_var(var_to_bytes(s.to_dict())))
	assert_eq(copy.valley.dark, &"residential")
	assert_eq(JSON.stringify(ValleyLink.public(copy)), JSON.stringify(ValleyLink.public(s)))
	copy.load_dict({})
	assert_eq(copy.valley.state, ValleyGrid.OK, "alter Spielstand ohne Netz")


func test_policy_command_rejects_nonsense() -> void:
	assert_eq(AppCommands.sanitize({"cmd": AppCommands.SET_GRID_POLICY, "policy": "steal"}), {})
	assert_eq(AppCommands.sanitize({"cmd": AppCommands.SET_GRID_POLICY}), {})
	assert_eq(AppCommands.sanitize({"cmd": "set_grid_policy", "policy": "share"}), AppCommands.set_grid_policy(&"share"))
