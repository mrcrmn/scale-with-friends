extends GutTest
## Gasturbinen: bestellen, anschließen, Anschluss anheben, Last teilen, tanken, trockenlaufen, Lärm.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")
const ROW := &"row_test"
const DC := TurnkeyFloor.DATACENTER
const HOOKUP := 200.0


func _sim(cash := 9000000.0) -> GameSim:
	var c := Fixture.config_with_hall()
	c.cash = cash
	c.events_enabled = false
	(c.sites as Array).append({"id": DC, "name": "Data Center", "tier": 3, "rent_month": 72000.0, "deposit": 1000000.0,
		"build_h": 10.0, "racks": 0, "circuits": 2, "circuit_kw": 100.0, "neighbor_sensitivity": 0.02,
		"site_kw": HOOKUP, "feeds": 24, "feed_kw": 150.0, "k_walls": 40.0, "k_door": 4.0, "heat_capacity": 400.0,
		"hookup": [{"kw": HOOKUP}, {"kw": 400.0, "cost": 50000.0, "hours": 5.0}], "plants": 2, "plant_cool_kw": 400.0, "plant_power_kw": 20.0})
	(c.catalog as Array).append({"id": ROW, "name": "Test Row", "price": 1000.0, "kind": &"turnkey", "hours": 2.0, "stock": -1, "site": DC})
	c.hardware[ROW] = {"kind": &"turnkey", "ce": 3000.0, "idle_kw": 90.0, "max_kw": 90.0, "trays": 12, "failure_rate": 0.0, "heat_share": 0.1}
	return GameSim.new(c)


func _built(rows := 0) -> GameSim:
	var s := _sim()
	s.sites.rent(DC)
	for i in rows:
		s.floor_racks.place(ROW, "Test Row", 1000.0, DC)
		s.floor_racks.unpack(8 + i)
	s.step(0.1)
	s.take_events()
	return s


func _turbine(s: GameSim, socket := 0) -> TurbineSource:
	var r := TurbineFleet.command(s, TurbineFleet.RENT, &"")
	assert_true(r.ok, str(r))
	var t := TurbineFleet.by_id(s.sources, r.id)
	if socket >= 0:
		assert_true(TurbineFleet.plug(s, t.id, socket))
	return t


func test_only_for_the_data_center_and_never_five() -> void:
	var s := _sim()
	assert_false(TurbineFleet.command(s, TurbineFleet.RENT, &"").ok, "ohne Rechenzentrum")
	s.rent_site(DC)
	for i in TurbineFleet.MAX:
		assert_true(TurbineFleet.command(s, TurbineFleet.RENT, &"").ok, "schon während des Baus")
	assert_string_contains(TurbineFleet.command(s, TurbineFleet.RENT, &"").reason, "four")
	assert_false(TurbineFleet.plug(s, &"turbine_1", 0), "Anschließen erst am fertigen Rechenzentrum")


func test_renting_costs_the_first_day_and_buying_the_price() -> void:
	var s := _built()
	var cash := s.ledger.cash
	TurbineFleet.command(s, TurbineFleet.RENT, &"")
	assert_almost_eq(cash - s.ledger.cash, TurbineFleet.RENT_DAY, 0.01)
	cash = s.ledger.cash
	var r := TurbineFleet.command(s, TurbineFleet.PURCHASE, &"")
	assert_almost_eq(cash - s.ledger.cash, TurbineFleet.BUY, 0.01)
	var t := TurbineFleet.by_id(s.sources, r.id)
	assert_true(t.owned)
	assert_eq(t.rent_h, 0.0)
	cash = s.ledger.cash
	assert_true(TurbineFleet.command(s, TurbineFleet.GIVE_BACK, r.id).ok)
	assert_almost_eq(s.ledger.cash - cash, TurbineFleet.BUY * TurbineFleet.SELL_SHARE, 1.0)


func test_a_day_of_rent_costs_a_day_of_rent() -> void:
	var s := _built()
	var t := _turbine(s, -1)
	var before := 0.0
	for i in 48:
		s.step(0.5)
		before += t.cost_h * 0.5 * GameSim.ECON_SCALE
	assert_almost_eq(before, TurbineFleet.RENT_DAY, 1.0)


func test_plugged_in_it_lifts_the_connection_at_once() -> void:
	var s := _built(4)
	for i in 2:
		assert_true(s.turnkey_action(8 + i, TurnkeyFloor.POWER).ok)
	assert_false(s.turnkey_action(10, TurnkeyFloor.POWER).ok, "Anschluss voll")
	_turbine(s)
	s.step(0.1)
	assert_almost_eq((s.sites.grid_of(DC) as PowerGrid).site_kw, HOOKUP + TurbineSource.KW, 0.01)
	assert_true(s.turnkey_action(10, TurnkeyFloor.POWER).ok)
	assert_true(s.turnkey_action(11, TurnkeyFloor.POWER).ok)
	s.step(0.5)
	assert_false((s.sites.grid_of(DC) as PowerGrid).main_tripped)


func test_it_only_delivers_what_the_grid_cannot() -> void:
	var s := _built(4)
	var a := _turbine(s, 0)
	s.step(0.1)
	assert_eq(a.state, TurbineSource.RUNNING)
	assert_almost_eq(a.output_kw, TurbineSource.MIN_KW, 0.01, "Leerlauf")
	for i in 4:
		s.turnkey_action(8 + i, TurnkeyFloor.POWER)
	s.step(0.2)
	var over := (s.sites.grid_of(DC) as PowerGrid).total_kw - HOOKUP
	assert_gt(over, 100.0)
	assert_almost_eq(a.output_kw, over, 1.0)
	var b := _turbine(s, 3)
	s.step(0.2)
	assert_almost_eq(a.output_kw, over * 0.5, 1.0, "zwei teilen sich die Last")
	assert_almost_eq(b.output_kw, a.output_kw, 0.01)


func test_full_tank_lasts_a_day_at_full_load() -> void:
	var t := TurbineSource.new()
	t.fuel = 1.0
	t.socket = 0
	var hours := 0.0
	while t.fuel > 0.0 and hours < 100.0:
		t.step(0.1, {"turbine_kw": 900.0})
		assert_lte(t.output_kw, TurbineSource.KW)
		hours += 0.1
	assert_almost_eq(hours, TurbineSource.TANK_H, 0.3)
	t.step(0.1, {"turbine_kw": 900.0})
	assert_eq(t.state, TurbineSource.DRY)
	assert_eq(t.output_kw, 0.0)
	assert_gt(1.0 / TurbineSource.burn(0.0), 200.0, "Leerlauf nippt nur")


func test_warns_twice_before_it_runs_dry() -> void:
	var s := _built(4)
	var t := _turbine(s)
	t.fuel = 0.3
	for i in 4:
		s.turnkey_action(8 + i, TurnkeyFloor.POWER)
	s.take_events()
	var seen: Array = []
	for i in 400:
		s.step(0.1)
		seen.append_array(Fixture.types(s.take_events()).filter(func(x: StringName) -> bool:
			return x in [&"turbine_low", &"turbine_dry", &"breaker_tripped"]))
	assert_eq(seen.slice(0, 4), [&"turbine_low", &"turbine_low", &"turbine_dry", &"breaker_tripped"],
		"erst zwei Warnungen, dann leer, dann fliegt die Hauptsicherung")
	assert_eq(seen.count(&"turbine_low"), 2)


func test_refuelling_costs_money_and_stops_when_full() -> void:
	var s := _built()
	var t := _turbine(s)
	t.fuel = 0.25
	var cash := s.ledger.cash
	assert_almost_eq(TurbineFleet.fill(s, t.id, 0.5), 0.5, 0.0001)
	assert_almost_eq(cash - s.ledger.cash, TurbineFleet.tank_price() * 0.5, 1.0)
	assert_almost_eq(TurbineFleet.fill(s, t.id, 0.5), 0.25, 0.0001)
	assert_eq(TurbineFleet.fill(s, t.id, 0.5), 0.0)
	t.fuel = 0.0
	s.ledger.cash = -s.ledger.credit_limit
	assert_eq(TurbineFleet.fill(s, t.id, 0.5), 0.0, "ohne Geld kein Sprit")


func test_turbine_power_is_much_dearer_than_the_grid() -> void:
	var grid := 0.0
	for h in 24:
		grid += PowerGrid.price_at(h) / 24.0
	assert_between(TurbineFleet.FUEL_KWH / grid, 2.0, 3.5)


func test_no_return_while_hitched_or_plugged() -> void:
	var s := _built()
	var t := _turbine(s)
	assert_false(TurbineFleet.command(s, TurbineFleet.GIVE_BACK, t.id).ok)
	assert_true(TurbineFleet.plug(s, t.id, -1))
	t.towed = true
	assert_false(TurbineFleet.command(s, TurbineFleet.GIVE_BACK, t.id).ok)
	assert_false(TurbineFleet.plug(s, t.id, 1), "am Haken steckt man nichts ein")
	t.towed = false
	assert_true(TurbineFleet.command(s, TurbineFleet.GIVE_BACK, t.id).ok)
	assert_eq(s.sources.sources.size(), 0)


func test_sockets_are_not_shared() -> void:
	var s := _built()
	_turbine(s, 2)
	var b := _turbine(s, -1)
	assert_false(TurbineFleet.plug(s, b.id, 2))
	assert_false(TurbineFleet.plug(s, b.id, 9))
	assert_true(TurbineFleet.plug(s, b.id, 1))


func test_switched_off_it_is_quiet_and_does_not_count() -> void:
	var s := _built()
	var t := _turbine(s)
	s.step(0.1)
	assert_gt(TurbineFleet.noise(s.sources, DC), 5.0)
	assert_true(AppCommands.apply(s, AppCommands.turbine(TurbineFleet.OFF, t.id)).ok)
	s.step(0.1)
	assert_eq(t.state, TurbineSource.OFF)
	assert_eq(TurbineFleet.noise(s.sources, DC), 0.0)
	assert_almost_eq((s.sites.grid_of(DC) as PowerGrid).site_kw, HOOKUP, 0.01)


func test_neighbours_notice_four_turbines() -> void:
	var stages: Array[int] = []
	for n: int in [0, 1, 4]:
		var s := _built()
		for i in n:
			_turbine(s, i).fuel = 1.0
		for i in 96:
			s.step(0.5)
		stages.append((s.sites.get_site(DC).footprint as Footprint).stage)
	assert_eq(stages[0], 0)
	assert_gte(stages[2], 2, "vier Turbinen bringen Schilder oder Protest: %s" % [stages])
	assert_lt(stages[1], stages[2])


func test_save_load_and_mirror_keep_everything() -> void:
	var s := _built()
	var t := _turbine(s, 2)
	t.fuel = 0.61
	t.at = [1.0, 2.0, 3.0, 0.0, 0.5, 0.1]
	s.step(0.1)
	var copy := _sim()
	copy.load_dict(bytes_to_var(var_to_bytes(s.to_dict())))
	var u := TurbineFleet.by_id(copy.sources, t.id)
	assert_eq(u.at, t.at)
	assert_eq(u.socket, 2)
	assert_almost_eq(u.fuel, t.fuel, 0.0001)
	assert_eq(u.state, TurbineSource.RUNNING)
	assert_almost_eq(u.output_kw, t.output_kw, 0.001)
	assert_almost_eq((copy.sites.grid_of(DC) as PowerGrid).site_kw, HOOKUP + TurbineSource.KW, 0.01)
	u.load_dict({"id": &"turbine_1", "at": "kaputt", "socket": 99, "fuel": 7.0})
	assert_eq(u.at, [])
	assert_eq(u.fuel, 1.0)


func test_commands_are_checked() -> void:
	assert_eq(AppCommands.sanitize({"cmd": AppCommands.TURBINE, "what": "explode"}), {})
	assert_eq(AppCommands.sanitize({"cmd": AppCommands.TURBINE, "what": 3}), {})
	var c := AppCommands.sanitize({"cmd": "turbine", "what": "rent", "id": 12})
	assert_eq(c.id, &"")
	assert_false(AppCommands.apply(_built(), AppCommands.turbine(TurbineFleet.ON, &"nix")).ok)


func test_every_event_tells_a_story() -> void:
	var s := _built()
	var feed := PhoneFeed.new()
	var t := _turbine(s)
	s.take_events()
	for type: StringName in [&"turbine_ordered", &"turbine_plugged", &"turbine_low", &"turbine_dry", &"turbine_returned"]:
		var n := feed.from_event({"type": type, "id": t.id, "name": t.title, "fuel": 0.2, "hours": 4.0, "kw": 500.0, "t": 1.0})
		assert_ne(String(n.get("title", "")), "", String(type))
		assert_ne(String(n.get("body", "")), "", String(type))
