extends GutTest
## Rechenzentrum: bauen, Rack-Reihen aufstellen, an die Grenze des Netzanschlusses kommen, ausbauen.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")
const ROW := &"row_test"
const DC := TurnkeyFloor.DATACENTER


func _sim(cash := 5000000.0) -> GameSim:
	var c := Fixture.config_with_hall()
	c.cash = cash
	(c.sites as Array).append({"id": DC, "name": "Data Center", "tier": 3, "rent_month": 72000.0, "deposit": 1000000.0,
		"unlock": &"series_a", "unlock_tech": &"liquid_cooling", "build_h": 10.0, "racks": 0, "circuits": 2, "circuit_kw": 100.0,
		"site_kw": 200.0, "feeds": 24, "feed_kw": 150.0, "k_walls": 8.0, "k_door": 4.0, "heat_capacity": 40.0,
		"hookup": [{"kw": 200.0}, {"kw": 400.0, "cost": 50000.0, "hours": 5.0}], "plants": 2, "plant_cool_kw": 200.0, "plant_power_kw": 40.0})
	(c.catalog as Array).append({"id": ROW, "name": "Test Row", "price": 100000.0, "kind": &"turnkey", "hours": 2.0, "stock": -1, "site": DC})
	c.hardware[ROW] = {"kind": &"turnkey", "ce": 3000.0, "idle_kw": 5.0, "max_kw": 90.0, "trays": 12, "failure_rate": 0.0, "heat_share": 0.3}
	(c.tech as Array).append({"id": &"liquid_cooling", "name": "Liquid Cooling", "branch": &"infrastructure", "tier": 2, "cost": 180.0, "effects": {}})
	return GameSim.new(c)


func _ready_to_build(cash := 5000000.0) -> GameSim:
	var s := _sim(cash)
	s.funding.seed_done = true
	s.funding.series_a_done = true
	s.tech.done[&"liquid_cooling"] = true
	return s


func _built() -> GameSim:
	var s := _ready_to_build()
	s.rent_site(DC)
	_wait(s, 10.5)
	s.take_events()
	return s


func _wait(s: GameSim, hours: float) -> void:
	for i in ceili(hours / 0.5):
		s.step(0.5)


## Reihe bestellen, liefern, auspacken, einschalten; gibt das Ergebnis des Einschaltens zurück
func _add_row(s: GameSim, spot: int) -> Dictionary:
	assert_true(s.order(ROW).ok)
	_wait(s, 2.5)
	assert_true(s.turnkey_action(spot, TurnkeyFloor.UNPACK).ok)
	return s.turnkey_action(spot, TurnkeyFloor.POWER)


func test_needs_series_a_and_liquid_cooling() -> void:
	var s := _sim()
	assert_string_contains(s.rent_site(DC).reason, "Series A")
	s.funding.seed_done = true
	s.funding.series_a_done = true
	assert_string_contains(s.rent_site(DC).reason, "Liquid Cooling")
	s.tech.done[&"liquid_cooling"] = true
	assert_true(s.rent_site(DC).ok)


func test_building_takes_days_and_rent_starts_afterwards() -> void:
	var s := _ready_to_build()
	assert_true(s.rent_site(DC).ok)
	assert_eq(Fixture.of_type(s.take_events(), &"site_building").size(), 1)
	assert_false(s.rent_site(DC).ok, "nicht zweimal bauen")
	assert_false(s.sites.is_rented(DC))
	var rent := s.sites.rent_per_hour()
	_wait(s, 5.0)
	assert_almost_eq(s.sites.build_progress(DC, s.time_h), 0.5, 0.06)
	_wait(s, 5.5)
	assert_true(s.sites.is_rented(DC))
	assert_eq(s.site_tier, 3)
	assert_almost_eq(s.sites.rent_per_hour() - rent, 100.0, 0.01)
	var opened := Fixture.of_type(s.take_events(), &"site_rented")
	assert_eq(opened.size(), 1)
	assert_true(opened[0].built)


func test_too_poor_to_build() -> void:
	var s := _ready_to_build(1000.0)
	assert_false(s.rent_site(DC).ok)
	assert_false(s.sites.is_building(DC))


func test_rows_stand_in_the_data_center_not_in_the_hall() -> void:
	var s := _built()
	assert_true(_add_row(s, 8).ok)
	assert_eq(s.floor_racks.used(DC), 1)
	assert_eq(s.floor_racks.used(TurnkeyFloor.HALL), 0)
	s.step(0.2)
	assert_almost_eq(s.pool.total_ce(), 3000.0, 1.0)
	assert_gt((s.sites.grid_of(DC) as PowerGrid).total_kw, 0.0)


func test_connection_limits_rows_until_the_upgrade() -> void:
	var s := _built()
	assert_true(_add_row(s, 8).ok)
	assert_true(_add_row(s, 9).ok)
	var r := _add_row(s, 10)
	assert_false(r.ok, "270 kW an 200 kW")
	assert_string_contains(r.reason, "grid connection")
	assert_true(s.order_hookup(DC).ok)
	assert_false(s.order_hookup(DC).ok, "läuft schon")
	_wait(s, 5.5)
	assert_eq(Fixture.of_type(s.take_events(), &"hookup_ready").size(), 1)
	assert_eq((s.sites.grid_of(DC) as PowerGrid).site_kw, 400.0)
	assert_true(s.turnkey_action(10, TurnkeyFloor.POWER).ok)


func test_cooling_plant_keeps_the_room_cool() -> void:
	var s := _built()
	_add_row(s, 8)
	_add_row(s, 9)
	s.set_allocation(0.0, 1.0, 0.0)
	_wait(s, 24.0)
	assert_lt((s.sites.cooling_of(DC) as Cooling).temp, Cooling.THROTTLE_START)


func test_big_customers_only_call_with_a_data_center() -> void:
	var s := _ready_to_build()
	s.step(0.1)
	assert_false(s.clients.titans)
	s.rent_site(DC)
	_wait(s, 10.5)
	assert_true(s.clients.titans)


func test_saves_the_construction_site() -> void:
	var s := _ready_to_build()
	s.rent_site(DC)
	_wait(s, 4.0)
	var s2 := _sim()
	s2.load_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	assert_true(s2.sites.is_building(DC))
	_wait(s2, 6.5)
	assert_true(s2.sites.is_rented(DC))


func test_saves_rows_and_a_bigger_connection() -> void:
	var s := _built()
	_add_row(s, 8)
	s.order_hookup(DC)
	_wait(s, 5.5)
	var s2 := _sim()
	s2.load_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	assert_eq(s2.floor_racks.state(8), TurnkeyFloor.ON)
	assert_eq((s2.sites.grid_of(DC) as PowerGrid).site_kw, 400.0)
	s2.step(0.2)
	assert_almost_eq(s2.pool.total_ce(), 3000.0, 1.0)


func test_laptop_shows_construction_plan_and_connection() -> void:
	var s := _ready_to_build()
	var site := func() -> Dictionary:
		return (AppViews.sites(AppSnapshot.build(s)).rows as Array).filter(func(x: Dictionary) -> bool: return x.id == DC)[0]
	assert_true(site.call().can_rent)
	assert_ne(site.call().build_text, "")
	s.rent_site(DC)
	_wait(s, 5.0)
	assert_eq(site.call().state, &"building")
	assert_almost_eq(float(site.call().progress), 0.5, 0.06)
	_wait(s, 5.5)
	assert_true(site.call().hookup.can_order)
	assert_string_contains(site.call().racks_text, "24")
	_add_row(s, 8)
	var v := TurnkeyView.build(AppSnapshot.build(s), DC)
	assert_true(v.show)
	assert_eq((v.plan as Array).size(), 24)
	assert_true(v.plan[0].used)
	assert_false(v.plan[1].used)
	assert_eq(int(v.free), 23)
	assert_eq(int(v.used), 1)
