extends GutTest
## Mining-Karte: schlägt je nach Bedarf der Inferenz den passenden Handgriff vor


func _snap(stats: Dictionary, alloc: Array) -> Dictionary:
	var st := {"ce": 100.0, "released": true, "demand_ce": 40.0, "ce_inference": 40.0, "ce_idle": 0.0, "ce_mining": 0.0,
		"coin": {"price": 42.0, "trend": 0.1, "history": [1.0, 1.1], "income_h": 0.0, "earn_ce": 1.8, "power_ce": 0.4}}
	st.merge(stats, true)
	return {"stats": st, "alloc": {&"inference": alloc[0], &"training": alloc[1], &"research": alloc[2], &"mining": alloc[3]}}


func _sum(alloc: Dictionary) -> float:
	return float(alloc.values().reduce(func(a: float, b: float) -> float: return a + b, 0.0))


func test_offers_idle_compute_and_keeps_a_reserve() -> void:
	var m := MiningView.build(_snap({"ce_idle": 60.0}, [0.5, 0.5, 0.0, 0.0]))
	assert_eq(m.action, MiningView.MINE_IDLE)
	assert_almost_eq(float(m.alloc[&"mining"]), 0.54, 0.001, "60 CE frei, 15 % des Bedarfs bleiben Reserve")
	assert_almost_eq(_sum(m.alloc), 1.0, 0.001)
	assert_gt(float(m.alloc[&"training"]), 0.0, "der Trainingsanteil verschwindet nicht")


func test_gives_compute_back_when_users_wait() -> void:
	var m := MiningView.build(_snap({"demand_ce": 40.0, "ce_inference": 20.0, "ce_mining": 80.0}, [0.2, 0.0, 0.0, 0.8]))
	assert_eq(m.action, MiningView.GIVE_BACK)
	assert_eq(m.level, AppViews.ALERT)
	assert_almost_eq(float(m.alloc[&"inference"]), 0.46, 0.001)
	assert_almost_eq(_sum(m.alloc), 1.0, 0.001)


func test_never_gives_back_more_than_is_mining() -> void:
	var m := MiningView.build(_snap({"demand_ce": 900.0, "ce_inference": 90.0, "ce_mining": 10.0}, [0.9, 0.0, 0.0, 0.1]))
	assert_almost_eq(float(m.alloc[&"mining"]), 0.0, 0.001)
	assert_almost_eq(float(m.alloc[&"inference"]), 1.0, 0.001)


func test_stops_when_power_costs_more() -> void:
	var weak := {"price": 14.0, "trend": -0.5, "history": [1.0], "income_h": 10.0, "earn_ce": 0.3, "power_ce": 0.6}
	var m := MiningView.build(_snap({"coin": weak, "ce_mining": 60.0}, [0.4, 0.0, 0.0, 0.6]))
	assert_eq(m.action, MiningView.STOP)
	assert_lt(float(m.net), 0.0)
	m = MiningView.build(_snap({"coin": weak, "ce_idle": 60.0}, [1.0, 0.0, 0.0, 0.0]))
	assert_eq(m.action, MiningView.NONE, "bei schwachem Kurs kein Vorschlag zum Schürfen")


func test_quiet_when_everything_is_busy() -> void:
	assert_eq(MiningView.build(_snap({}, [0.4, 0.6, 0.0, 0.0])).action, MiningView.NONE)
	assert_eq(MiningView.build({"stats": {}, "alloc": {}}).action, MiningView.NONE)
