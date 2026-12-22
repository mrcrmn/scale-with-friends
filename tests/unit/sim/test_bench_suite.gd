extends GutTest
## Benchmarks: Punktekurve, Ranglisten, erste Plätze und das Glück der Modelle.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")

const DEFS := [
	{"id": &"easy", "name": "Easy", "half": 40.0, "branch": &"data"},
	{"id": &"hard", "name": "Hard", "half": 190.0, "branch": &"architecture"},
	{"id": &"niche", "name": "Niche", "half": 80.0, "branch": &"efficiency"},
]


func _rivals() -> Array:
	return [
		{"id": &"big", "display_name": "Big Lab", "model_name": "Omen", "version": 4, "quality": 92.0, "bench_focus": {&"niche": -0.5}},
		{"id": &"small", "display_name": "Small Lab", "model_name": "Thrift", "version": 2, "quality": 70.0, "bench_focus": {}},
	]


func _suite() -> BenchSuite:
	return BenchSuite.new(DEFS, [&"big", &"small"], 1)


func test_score_grows_with_quality_and_stays_below_hundred() -> void:
	assert_almost_eq(BenchSuite.score(50.0, 50.0), 50.0, 0.05)
	assert_eq(BenchSuite.score(50.0, 0.0), 0.0)
	assert_gt(BenchSuite.score(50.0, 80.0), BenchSuite.score(50.0, 60.0))
	assert_gt(BenchSuite.score(50.0, 60.0, 0.2), BenchSuite.score(50.0, 60.0))
	assert_lt(BenchSuite.score(50.0, 500.0), 100.0)
	assert_lt(BenchSuite.score(190.0, 60.0), BenchSuite.score(40.0, 60.0), "schwere Benchmarks bringen weniger Punkte")


func test_board_without_own_model_ranks_only_rivals() -> void:
	var rows := _suite().board(_rivals())
	assert_eq(rows.size(), 3)
	for r: Dictionary in rows:
		assert_eq(r.rank, 0)
		assert_false(r.lead)
		assert_eq((r.field as Array).size(), 2)
	assert_eq(rows[0].best_name, "Big Lab")
	assert_eq(rows[2].best_name, "Small Lab", "die Schwäche des großen Labs zählt")


func test_niche_can_be_won_with_a_weaker_model() -> void:
	var rows := _suite().board(_rivals(), {"name": "Us", "model": "Llm v1", "quality": 82.0, "edge": {}})
	assert_true(rows[2].lead)
	assert_eq(rows[2].rank, 1)
	assert_eq((rows[2].field as Array)[0].id, BenchSuite.MINE)
	assert_eq((rows[2].field as Array).size(), 3)


func test_leads_report_only_changes() -> void:
	var s := _suite()
	var entry := {"name": "Us", "model": "Llm v1", "quality": 82.0, "edge": {}}
	assert_true((s.update_leads(s.board(_rivals(), entry)).won as Array).has("Niche"))
	assert_eq((s.update_leads(s.board(_rivals(), entry)).won as Array).size(), 0)
	var stronger := _rivals()
	stronger[1].quality = 300.0
	assert_true((s.update_leads(s.board(stronger, entry)).lost as Array).has("Niche"))
	assert_false(s.leads.has(&"niche"))


func test_crown_grows_but_is_capped() -> void:
	assert_eq(BenchSuite.crown_demand(0), 0.0)
	assert_eq(BenchSuite.crown_premium(0), 0.0)
	assert_almost_eq(BenchSuite.crown_demand(1), BenchSuite.CROWN_DEMAND * 0.4, 0.001)
	assert_gt(BenchSuite.crown_premium(2), BenchSuite.crown_premium(1))
	assert_lt(BenchSuite.crown_premium(100), BenchSuite.CROWN_PREMIUM + 0.001)
	assert_gt(BenchSuite.crown(1) - BenchSuite.crown(0), BenchSuite.crown(3) - BenchSuite.crown(2), "der erste Platz zählt am meisten")


func test_focus_counts_nodes_and_specialists() -> void:
	var f := _suite().focus({&"data": 2}, {&"architecture": 3.0})
	assert_almost_eq(float(f[&"easy"]), 2.0 * BenchSuite.FOCUS_PER_NODE, 0.001)
	assert_almost_eq(float(f[&"hard"]), 3.0 * BenchSuite.FOCUS_PER_SKILL, 0.001)
	assert_eq(float(f[&"niche"]), 0.0)
	assert_eq(float(_suite().focus({&"data": 99}, {})[&"easy"]), BenchSuite.FOCUS_MAX)


func test_state_survives_json() -> void:
	var s := _suite()
	s.live_edge = {&"easy": 0.1}
	s.update_leads(s.board(_rivals(), {"name": "Us", "model": "m", "quality": 500.0, "edge": s.live_edge}))
	var copy := BenchSuite.new(DEFS, [&"big", &"small"], 99)
	copy.load_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	assert_eq(copy.leads, s.leads)
	assert_almost_eq(float(copy.live_edge[&"easy"]), 0.1, 0.0001)
	assert_almost_eq(float(copy.rival_luck[&"big"][&"hard"]), float(s.rival_luck[&"big"][&"hard"]), 0.0001)
	assert_eq(copy.rng.state, s.rng.state)


# --- Glück im Training ------------------------------------------------------------------

func test_team_lifts_the_luck_span() -> void:
	var alone := TrainingRun.luck_span(0.0)
	var team := TrainingRun.luck_span(10.0)
	assert_eq(alone, TrainingRun.LUCK_ALONE)
	assert_gt(team.x, alone.x, "weniger Pech")
	assert_gt(team.y, alone.y, "größere Glücksgriffe")
	assert_eq(TrainingRun.luck_for(-1.0, 10.0), 0.0, "ohne Schicksal kein Glück")


func test_luck_shows_at_checkpoints_and_uses_the_crew() -> void:
	var t := TrainingRun.new({"budget_ce_h": 100.0, "max_quality": 50.0, "fortune": 0.0})
	t.running = true
	t.step(10.0, 1.0, 0.0)
	assert_eq(t.luck, 0.0, "vor dem ersten Checkpoint noch nichts zu sehen")
	t.step(10.0, 20.0, 0.0)
	assert_true(t.is_done())
	assert_almost_eq(t.best_quality(), 50.0 * (1.0 + TrainingRun.LUCK_ALONE.x), 0.01)
	assert_almost_eq(t.planned_quality(), 50.0, 0.01)
	var helped := TrainingRun.new({"budget_ce_h": 100.0, "max_quality": 50.0, "fortune": 0.0})
	helped.running = true
	helped.step(10.0, 20.0, 8.0)
	assert_almost_eq(helped.crew, 8.0, 0.01)
	assert_gt(helped.best_quality(), t.best_quality())


func test_bad_luck_never_makes_an_update_worse_than_its_base() -> void:
	assert_gt((55.0 * 1.08 - 55.0) + TrainingRun.luck_points(55.0, 55.0 * 1.08, TrainingRun.LUCK_ALONE.x), 0.0)
	# Ein früher Release darf den Glücksanteil nicht aufblähen
	assert_lt(TrainingRun.luck_points(20.0, 60.0, 0.18), 60.0 * 0.18 + 0.01)


func test_fate_stays_hidden_in_public_view_and_survives_saving() -> void:
	var t := TrainingRun.new({"budget_ce_h": 100.0, "fortune": 0.8, "bench_luck": {&"easy": 0.05}})
	t.running = true
	t.step(10.0, 3.0, 4.0)
	assert_false(t.public_dict().has("fortune"))
	assert_false(t.public_dict().has("bench_luck"))
	var copy := TrainingRun.from_dict(JSON.parse_string(JSON.stringify(t.to_dict())))
	assert_almost_eq(copy.fortune, 0.8, 0.0001)
	assert_almost_eq(copy.luck, t.luck, 0.0001)
	assert_almost_eq(copy.crew, t.crew, 0.0001)
	assert_almost_eq(float(copy.bench_luck[&"easy"]), 0.05, 0.0001)


# --- In der Simulation --------------------------------------------------------------------

func _sim() -> GameSim:
	var c: Dictionary = Fixture.config()
	c.benchmarks = DEFS
	c.rivals = [{"id": &"big", "display_name": "Big Lab", "model_name": "Omen", "start_version": 4, "start_quality": 92.0,
		"strategy": &"hype", "first_h": 5000.0, "announce_every_h": 5000.0, "release_every_h": 5000.0, "gain_min": 3.0, "gain_max": 4.0,
		"bench_focus": {&"niche": -0.6}}]
	return Fixture.with_server(GameSim.new(c))


func _train(s: GameSim) -> Array:
	s.pool.alloc = {&"inference": 0.0, &"training": 1.0, &"research": 0.0, &"mining": 0.0}
	assert_true(s.start_training(&"v0_mini").ok)
	s.training.budget_ce_h = 20.0
	s.take_events()
	s.step(6.0)
	return s.take_events()


func test_finished_training_reports_its_result() -> void:
	var s := _sim()
	var done: Array = Fixture.of_type(_train(s), &"training_done")
	assert_eq(done.size(), 1)
	var r: Dictionary = done[0].result
	assert_true(r.done)
	assert_eq((r.board as Array).size(), 3)
	assert_almost_eq(float(r.quality), float(r.plan) + float(r.luck) + float(r.team) + float(r.research), 0.01)
	assert_between(float(r.luck), (r.span as Vector2).x - 0.01, (r.span as Vector2).y + 0.01)


func test_first_place_raises_demand_and_accepted_price() -> void:
	var s := _sim()
	_train(s)
	s.training.flaw = 0.0
	assert_eq(s.market.crown_premium, 0.0)
	assert_true(s.release_model().ok)
	var won: Array = Fixture.of_type(s.take_events(), &"bench_won")
	assert_eq(won.size(), 1)
	assert_true((won[0].names as Array).has("Niche"))
	assert_gt(s.market.crown_demand, 1.0)
	assert_gt(s.market.fair_sub_price(), s.market.ref_sub_price)
	var with_crown := s.market.conversion()
	s.market.crown_premium = 0.0
	assert_lt(s.market.conversion(), with_crown)


func test_rival_release_can_take_the_lead_and_the_bonus() -> void:
	var s := _sim()
	_train(s)
	s.training.flaw = 0.0
	s.release_model()
	s.take_events()
	s.rivals.rivals[0].quality = 400.0
	s.rivals.rivals[0].promised = 410.0
	s.rivals.rivals[0].deliver_h = s.time_h
	s.step(0.1)
	var lost: Array = Fixture.of_type(s.take_events(), &"bench_lost")
	assert_eq(lost.size(), 1)
	assert_eq(lost[0].by, "Big Lab")
	assert_eq(s.market.crown_premium, 0.0)


func test_leads_and_bonus_survive_saving() -> void:
	var s := _sim()
	_train(s)
	s.release_model()
	var copy := _sim()
	copy.load_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	assert_eq(copy.bench.leads, s.bench.leads)
	assert_almost_eq(copy.market.crown_premium, s.market.crown_premium, 0.0001)
	assert_eq(copy.bench_board(), s.bench_board())
	assert_eq(Fixture.of_type(copy.take_events(), &"bench_won").size(), 0, "Laden meldet nichts")


func test_real_data_every_benchmark_is_complete() -> void:
	var c := SimConfig.from_site(SimConfig.load_site())
	assert_eq((c.benchmarks as Array).size(), SimConfig.BENCHMARKS.size())
	var ids := {}
	for b: Dictionary in c.benchmarks:
		assert_ne(String(b.name), "")
		assert_ne(String(b.desc), "")
		assert_true(b.branch in [&"architecture", &"data", &"efficiency", &"infrastructure", &"safety"], String(b.id))
		ids[b.id] = true
	assert_eq(ids.size(), SimConfig.BENCHMARKS.size())
	for r: Dictionary in c.rivals:
		for id: StringName in r.bench_focus:
			assert_true(ids.has(id), "%s kennt %s nicht" % [r.id, id])


## Zu Beginn führen verschiedene Labs, und ein gutes erstes großes Modell gewinnt schon irgendwo.
func test_real_data_start_field_is_mixed_and_winnable() -> void:
	for seed in [1, 2, 3, 4, 5]:
		var s := GameSim.new(SimConfig.from_site(SimConfig.load_site(), seed))
		var leaders := {}
		for r: Dictionary in s.bench_board():
			leaders[r.best_name] = true
		assert_gt(leaders.size(), 2, "Seed %d" % seed)
		var rows := s.bench.board(s.rivals.rivals, {"name": "Us", "model": "v1", "quality": 78.0, "edge": {}})
		var wins := rows.filter(func(r: Dictionary) -> bool: return r.lead).size()
		assert_between(wins, 1, 2, "Seed %d" % seed)
