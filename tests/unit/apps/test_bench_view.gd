extends GutTest
## HUD-Zeile des Trainings, Zeugnis und Ranglisten aus der echten Simulation

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")


func _sim() -> GameSim:
	var c := SimConfig.from_site(SimConfig.load_site(), 3)
	return Fixture.with_server(GameSim.new(c))


func _training(share := 1.0) -> GameSim:
	var s := _sim()
	s.pool.alloc = {&"inference": 0.0, &"training": share, &"research": 0.0, &"mining": 0.0}
	assert_true(s.start_training(&"v0_mini").ok)
	s.training.budget_ce_h = 100.0
	return s


func _hud(s: GameSim) -> Dictionary:
	return BenchView.hud(AppSnapshot.build(s))


func test_hud_is_empty_without_a_run() -> void:
	assert_eq(BenchView.hud({}), {})
	assert_eq(_hud(_sim()), {})


func test_hud_says_when_the_model_is_ready() -> void:
	var s := _training()
	s.step(1.0)
	var h := _hud(s)
	assert_eq(h.tone, &"info")
	assert_string_contains(h.text, "ready")
	assert_eq((h.marks as Array).size(), TrainingRun.CHECKPOINTS.size())
	assert_between(float(h.fraction), 0.01, 0.99)


func test_hud_warns_without_compute() -> void:
	var s := GameSim.new(SimConfig.from_site(SimConfig.load_site(), 3))   # noch keine GPU eingebaut
	assert_true(s.start_training(&"v0_mini").ok)
	s.step(0.1)
	assert_eq(_hud(s).tone, &"warn")


func test_rushing_a_run_reaches_the_checkpoints() -> void:
	var s := _training()
	s.rush_training(0.6)
	assert_almost_eq(s.training.progress_ce_h / s.training.budget_ce_h, 0.6, 0.01)
	s.rush_training(1.0)
	assert_true(s.training.is_done())
	assert_false(BenchView.report(s.training_result()).is_empty())


func test_hud_asks_for_the_release_and_then_disappears() -> void:
	var s := _training()
	for i in 200:
		s.step(1.0)
		if s.training.is_done():
			break
	assert_true(s.training.is_done())
	assert_eq(_hud(s).tone, &"ok")
	s.training.flaw = 0.0
	assert_true(s.release_model().ok)
	assert_eq(_hud(s), {})


func test_report_explains_the_quality() -> void:
	var s := _training()
	for i in 200:
		s.step(1.0)
		if s.training.is_done():
			break
	var r := BenchView.report(s.training_result())
	assert_eq((r.rows as Array).size(), SimConfig.BENCHMARKS.size())
	assert_eq((r.parts as Array)[0].label, "Plan")
	assert_ne(r.verdict, "")
	assert_ne(r.note, "")
	assert_eq(BenchView.report({}), {})


func test_verdict_follows_the_luck() -> void:
	var span := Vector2(-4.0, 8.0)
	assert_eq(BenchView.verdict({"luck": 7.0, "span": span}).tone, &"ok")
	assert_eq(BenchView.verdict({"luck": 0.5, "span": span}).tone, &"info")
	assert_eq(BenchView.verdict({"luck": -2.0, "span": span}).tone, &"warn")
	assert_eq(BenchView.verdict({"luck": -3.9, "span": span}).tone, &"alarm")
	assert_eq(BenchView.verdict({}).tone, &"info", "alte Läufe ohne Glück liegen nach Plan")


func test_boards_work_before_and_after_the_first_release() -> void:
	var s := _training()
	s.step(0.1)
	var b := BenchView.build(AppSnapshot.build(s))
	assert_false(b.live)
	assert_eq(b.rows[0].score_text, "—")
	assert_eq(b.next_text, "")
	for i in 200:
		s.step(1.0)
		if s.training.is_done():
			break
	b = BenchView.build(AppSnapshot.build(s))
	assert_ne(b.next_text, "", "Vorschau des fertigen Modells")
	assert_string_starts_with(b.rows[0].next_text, "→")
	s.training.flaw = 0.0
	s.release_model()
	b = BenchView.build(AppSnapshot.build(s))
	assert_true(b.live)
	assert_eq(b.next_text, "")
	assert_ne(b.rows[0].score_text, "—")


func _news(event: Dictionary) -> Dictionary:
	return EventNews.new(PhoneFeed.new(), event).write()


func test_first_places_make_the_news() -> void:
	var won := _news({"type": &"bench_won", "names": ["GSM-Ate"], "leads": 1, "model": "Blob v1", "demand": 0.05, "premium": 0.04})
	assert_string_contains(won.title, "GSM-Ate")
	assert_string_contains(won.body, "4%")
	var lost := _news({"type": &"bench_lost", "names": ["GSM-Ate"], "leads": 0, "by": "ClosedAI", "model": "GPT-X"})
	assert_string_contains(lost.body, "ClosedAI")


func test_numbers() -> void:
	assert_eq(BenchView.signed(3.04), "+3")
	assert_eq(BenchView.signed(-1.3), "−1.3")
	assert_eq(BenchView.points(80.0), "80.0")
	assert_eq(BenchView.signed(0.01), "±0")
