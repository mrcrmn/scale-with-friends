extends GutTest
## Tests für Sicherungen, Ausfälle, Evaluation und Skandale im Training.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")


## Server mit GPU, Tor offen, Training läuft (ohne Zufallsausfälle)
func _sim() -> GameSim:
	var s := Fixture.with_server(GameSim.new(Fixture.config()))
	s.pool.gpus[2].failure_rate = 0.0
	s.set_door(true)
	s.set_allocation(0.0, 1.0, 0.0)
	return s


func _event(s: GameSim, type: StringName) -> Dictionary:
	for e: Dictionary in s.take_events():
		if e.type == type:
			return e
	return {}


## Bis zum 50-%-Checkpoint trainieren
func _to_release(s: GameSim) -> void:
	assert_true(s.start_training(&"v0_mini").ok)
	while not s.training.can_release():
		s.step(1.0)
	s.take_events()


func test_modus_gilt_fuer_neue_laeufe() -> void:
	var s := _sim()
	assert_true(s.set_save_mode(&"rare").ok)
	assert_false(s.set_save_mode(&"never").ok)
	s.start_training(&"v0_mini")
	assert_eq(s.training.save_mode, &"rare")
	s.set_save_mode(&"often")
	assert_eq(s.training.save_mode, &"often", "auch mitten im Lauf umstellbar")


func test_gpu_ausfall_wirft_zurueck() -> void:
	var s := _sim()
	s.start_training(&"v0_mini")
	s.step(3.0)
	s.take_events()
	var saved := s.training.saved_ce_h
	assert_gt(s.training.progress_ce_h, saved)
	s.pool.gpus[2].failure_rate = 1.0e9
	s.step(0.05)
	var e := _event(s, &"training_rollback")
	assert_false(e.is_empty())
	assert_eq(e.reason, &"gpu")
	assert_gt(float(e.lost), 0.0)
	assert_almost_eq(s.training.progress_ce_h, saved, 2.0, "zurück auf die letzte Sicherung")


func test_stromausfall_wirft_zurueck() -> void:
	var s := _sim()
	s.start_training(&"v0_mini")
	s.step(3.0)
	s.take_events()
	s.grid.circuit_kw = 0.05
	s.step(0.5)
	var e := _event(s, &"training_rollback")
	assert_false(e.is_empty())
	assert_eq(e.reason, &"power")


func test_ohne_training_kein_rollback() -> void:
	var s := _sim()
	s.step(1.0)
	s.pool.gpus[2].failure_rate = 1.0e9
	s.step(0.05)
	assert_does_not_have(Fixture.types(s.take_events()), &"training_rollback")


func test_ausreisser_werden_gewuerfelt_und_sicherheit_hilft() -> void:
	var s := _sim()
	_to_release(s)
	var count := func() -> int:
		var n := 0
		for i in 2000:
			s.training.flaw = 0.0
			s._roll_flaw()
			if s.training.flaw > 0.0:
				n += 1
				assert_between(s.training.flaw / s.training.best_quality(), GameSim.FLAW_MIN, GameSim.FLAW_MAX)
		return n
	var plain: int = count.call()
	assert_between(plain, 450, 750, "etwa 30 %")
	s._mods[&"safety"] = 4.0
	assert_lt(count.call(), plain / 2, "Sicherheitsforschung senkt das Risiko")


func test_release_mit_ausreisser_gibt_skandal() -> void:
	var s := _sim()
	_to_release(s)
	s.training.flaw = 5.0
	var raw := s.training.best_quality()
	var users_before := s.market.users
	var r := s.release_model()
	assert_true(r.ok)
	assert_true(r.scandal)
	assert_almost_eq(s.market.quality, raw - 5.0 + s.release_bonus(), 0.01)
	assert_gt(s.market.scandal_h, 0.0)
	assert_has(Fixture.types(s.take_events()), &"release_scandal")
	var conv := s.market.conversion()
	s.market.scandal_h = 0.0
	assert_lt(conv, s.market.conversion(), "während des Skandals schließt kaum jemand ab")
	assert_true(users_before >= 0.0)


func test_evaluation_entschaerft_ausreisser() -> void:
	var s := _sim()
	_to_release(s)
	s.training.flaw = 5.0
	assert_true(s.evaluate_model().ok)
	assert_false(s.evaluate_model().ok, "läuft schon")
	assert_false(s.release_model().ok, "nicht während der Evaluation")
	var progress := s.training.progress_ce_h
	var guard := 0
	while not s.training.evaluated and guard < 100:
		s.step(0.5)
		guard += 1
	assert_true(s.training.evaluated)
	assert_almost_eq(s.training.progress_ce_h, progress, 6.0, "Training pausiert während der Evaluation")
	var done := _event(s, &"evaluation_done")
	assert_true(bool(done.get("found", false)))
	var raw := s.training.best_quality()
	var r := s.release_model()
	assert_true(r.ok)
	assert_false(r.scandal)
	assert_almost_eq(s.market.quality, raw - TrainingRun.FLAW_FIX + s.release_bonus(), 0.01)
	assert_eq(s.market.scandal_h, 0.0)


func test_evaluation_laeuft_auch_nach_trainingsende() -> void:
	var s := _sim()
	s.start_training(&"v0_mini")
	var guard := 0
	while s.training.running and guard < 400:
		s.step(1.0)
		guard += 1
	assert_false(s.training.running)
	assert_true(s.evaluate_model().ok)
	s.step(0.5)
	assert_gt(s.ce_training, 0.0, "Evaluation bekommt Trainings-Compute")


func test_speichern_und_laden() -> void:
	var s := _sim()
	s.set_save_mode(&"often")
	_to_release(s)
	s.training.flaw = 3.0
	s.evaluate_model()
	s.release_model()
	s.market.scandal()
	var t := GameSim.new(Fixture.config())
	t.load_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	assert_eq(t.save_mode, &"often")
	assert_eq(t.training.save_mode, &"often")
	assert_almost_eq(t.training.flaw, 3.0, 0.001)
	assert_true(t.training.is_evaluating())
	assert_almost_eq(t.market.scandal_h, s.market.scandal_h, 0.001)


func test_anzeige_verraet_ungeprueften_ausreisser_nicht() -> void:
	var s := _sim()
	_to_release(s)
	s.training.flaw = 4.0
	var snap := AppSnapshot.build(s)
	assert_false(snap.training.has("flaw"))
	assert_false(snap.stats.training.has("flaw"))
	assert_true(snap.training.can_evaluate)
	s.evaluate_model()
	while not s.training.evaluated:
		s.step(0.5)
	snap = AppSnapshot.build(s)
	assert_almost_eq(float(snap.training.flaw), TrainingRun.FLAW_FIX, 0.001)


func test_derselbe_checkpoint_geht_nur_einmal_live() -> void:
	var s := _sim()
	_to_release(s)
	assert_true(s.release_model().ok)
	assert_false(s.release_model().ok, "nichts Neues seit dem letzten Release")
	assert_eq(s.training.shipped, s.training.reached)
