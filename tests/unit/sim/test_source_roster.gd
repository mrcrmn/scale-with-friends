extends GutTest
## Eigene Stromquellen: Reihenfolge, Rest aus dem Netz, Überschuss, Kosten, Speichern.

const ENV := {"time_h": 0.0, "hour": 12.0, "sun": 1.0, "wind": 0.5, "price_kwh": 0.3}


class Tank extends PowerSource:
	var seen := 0.0

	func _run(_dt: float, env: Dictionary) -> void:
		seen = env.need_kw
		output_kw = clampf(env.need_kw, -50.0, 50.0)
		cost_h = 2.0


func _source(id: StringName, kw: float) -> PowerSource:
	var s := SourceRoster.make(&"test_source")
	s.id = id
	s.set("kw", kw)
	return s


func test_rest_comes_from_the_grid() -> void:
	var r := SourceRoster.new()
	assert_true(r.add(_source(&"a", 30.0)))
	assert_false(r.add(_source(&"a", 30.0)), "dieselbe id gibt es nur einmal")
	r.step(0.1, 100.0, ENV)
	assert_almost_eq(r.bought_kw, 70.0, 0.001)
	assert_almost_eq(r.surplus_kw, 0.0, 0.001)


func test_storage_sees_what_is_left() -> void:
	var r := SourceRoster.new()
	var tank := Tank.new()
	tank.id = &"tank"
	tank.priority = PowerSource.BATTERY
	r.add(tank)
	r.add(_source(&"plant", 130.0))
	r.step(0.1, 100.0, ENV)
	assert_almost_eq(tank.seen, -30.0, 0.001, "Speicher kommt nach dem Kraftwerk")
	assert_almost_eq(r.surplus_kw, 0.0, 0.001, "Überschuss landet im Speicher")
	assert_almost_eq(r.cost_h, 2.0, 0.001)
	r.by_id(&"plant").enabled = false
	r.step(0.1, 100.0, ENV)
	assert_almost_eq(r.bought_kw, 50.0, 0.001)


func test_save_and_load() -> void:
	var a := SourceRoster.new()
	a.add(_source(&"x", 42.0))
	var b := SourceRoster.new()
	b.load_dict(bytes_to_var(var_to_bytes(a.to_dict())))
	b.step(0.1, 0.0, ENV)
	assert_almost_eq(b.surplus_kw, 42.0, 0.001)
	b.load_dict({"sources": [{"kind": &"gibt_es_nicht", "id": &"y"}, {"kind": &"../game_sim", "id": &"z"}]})
	assert_eq(b.sources.size(), 0, "Unbekanntes wird übergangen")


func test_own_power_lowers_the_bill() -> void:
	var paid: Array[float] = []
	for kw: float in [0.0, 100000.0]:
		var sim := GameSim.new({"events_enabled": false})
		sim.sites.main().grid.total_kw = 0.0
		sim.pool.add_server(1, 0)
		if kw > 0.0:
			sim.sources.add(_source(&"big", kw))
		sim.step(2.0)
		var sum := 0.0
		for e: Dictionary in sim.ledger.entries:
			if e.category == &"strom":
				sum += e.amount
		paid.append(sum)
		if kw > 0.0:
			assert_gt(float(sim.stats().surplus_kw), 0.0)
			assert_eq((sim.stats().sources as Array).size(), 1)
	assert_lte(paid[0], 0.0)
	assert_almost_eq(paid[1], 0.0, 0.001, "eigener Strom deckt alles")
