extends GutTest
## Laptop-App „Power“: Texte und Zahlen aus dem Snapshot.

func _sim() -> GameSim:
	return GameSim.new(SimConfig.from_site(SimConfig.load_site(), 1))


func _view(sim: GameSim) -> Dictionary:
	return PowerView.build(AppSnapshot.build(sim))


func test_garage_sees_a_quiet_valley_and_no_choice() -> void:
	var sim := _sim()
	sim.step(0.1)
	var v := _view(sim)
	assert_eq(v.status.level, AppViews.OK)
	assert_false(v.can_choose, "wer klein ist, entscheidet nichts für die Stadt")
	assert_eq(v.hookups, [])
	assert_eq(v.sources, [])
	assert_eq(v.sites.size(), 1)
	assert_eq(v.throttle_text, "")
	assert_lt(v.you_share, 0.01)


func test_chart_has_the_whole_day() -> void:
	var sim := _sim()
	sim.step(0.1)
	var c: Dictionary = _view(sim).chart
	assert_eq(c.town.size(), 48)
	assert_eq(c.you.size(), 48)
	assert_eq(c.prices.size(), 48)
	assert_almost_eq(float(c.town.max()), sim.valley.town_at(19.5), 5.0)
	assert_eq(c.limit, sim.valley.supply_kw())


func test_data_center_shows_connection_and_policy() -> void:
	var sim := _sim()
	GridDemo.start(sim, "dc")
	var v := _view(sim)
	assert_true(v.can_choose)
	assert_eq(v.policy, ValleyGrid.FULL)
	assert_eq(v.hookups.size(), 1)
	assert_between(float(v.hookups[0].popularity), 0.0, 1.0)
	assert_ne(v.hookups[0].mood_text, "")
	assert_gt(v.you_share, 0.05)
	assert_string_contains(v.price.tariff_text, "Large customer")


func test_states_tell_what_happens() -> void:
	var sim := _sim()
	GridDemo.start(sim, "tight")
	assert_eq(_view(sim).status.level, AppViews.WARN)
	sim = _sim()
	GridDemo.start(sim, "overload")
	var s: Dictionary = _view(sim).status
	assert_eq(s.level, AppViews.ALERT)
	assert_string_contains(s.title, sim.valley.district_name(sim.valley.dark))


func test_own_sources_are_listed() -> void:
	var st := {"sources": [
		{"id": &"a", "kind": &"turbine", "title": "Creek mill", "state": &"running", "enabled": true, "output_kw": 40.0, "capacity_kw": 80.0, "cost_h": 1.0},
		{"id": &"b", "kind": &"storage", "title": "Old batteries", "state": &"running", "enabled": true, "output_kw": -20.0, "capacity_kw": 40.0, "cost_h": 0.0},
		{"id": &"c", "kind": &"turbine", "title": "Dam", "state": &"ruin", "enabled": true, "output_kw": 0.0, "capacity_kw": 0.0, "cost_h": 0.0},
		{"id": &"d", "kind": &"turbine", "title": "Diesel", "state": &"running", "enabled": false, "output_kw": 0.0, "capacity_kw": 50.0, "cost_h": 0.0}]}
	var rows := PowerView.sources(st)
	assert_almost_eq(float(rows[0].ratio), 0.5, 0.001)
	assert_ne(rows[0].cost_text, "")
	assert_true(rows[1].charging)
	assert_string_contains(rows[1].output_text, "Charging")
	assert_eq(rows[1].cost_text, "")
	assert_eq(rows[2].state_text, "Out of order")
	assert_eq(rows[2].ratio, 0.0)
	assert_eq(rows[3].state_text, "Switched off")


func test_empty_snapshot_does_not_crash() -> void:
	var v := PowerView.build({})
	assert_eq(v.sites, [])
	assert_eq(v.chart.town, [])
	assert_eq(v.price.low_text, "")
