extends GutTest
## Tests für Trainingsläufe.


func _run() -> TrainingRun:
	var t := TrainingRun.new({"id": &"v0_mini", "name": "v0 Mini", "budget_ce_h": 100.0, "max_quality": 50.0})
	t.running = true
	return t


func test_checkpoints_kommen_der_reihe_nach() -> void:
	var t := _run()
	var e := t.step(10.0, 3.0)
	assert_eq(e.size(), 1)
	assert_eq(e[0].percent, 25)
	assert_false(t.can_release(), "25 % reichen nicht")
	e = t.step(10.0, 5.0)
	assert_eq(e.size(), 2, "ein großer Schritt kann mehrere Checkpoints überspringen")
	assert_true(t.can_release())


func test_ende_und_qualitaet() -> void:
	var t := _run()
	var e := t.step(1000.0, 1.0)
	assert_eq(e[-1].type, &"training_done")
	assert_false(t.running)
	assert_almost_eq(t.best_quality(), 50.0, 0.001)
	assert_lt(t.checkpoint_quality(1), 50.0)
	assert_gt(t.checkpoint_quality(1), 25.0, "die letzten Prozent bringen weniger")


func test_restdauer() -> void:
	var t := _run()
	assert_almost_eq(t.eta_hours(20.0), 5.0 / (1.0 - t.overhead()), 0.001, "Sichern kostet etwas Tempo")
	assert_eq(t.eta_hours(0.0), INF)


func test_angehalten_passiert_nichts() -> void:
	var t := _run()
	t.running = false
	assert_true(t.step(50.0, 1.0).is_empty())
	assert_eq(t.progress_ce_h, 0.0)


func test_speichern_und_laden() -> void:
	var t := _run()
	t.step(10.0, 6.0)
	var u := TrainingRun.from_dict(JSON.parse_string(JSON.stringify(t.to_dict())))
	assert_eq(u.reached, 2)
	assert_almost_eq(u.progress_ce_h, 60.0 * (1.0 - t.overhead()), 0.001)
	assert_true(u.running)
	assert_eq(u.save_mode, t.save_mode)
	assert_almost_eq(u.saved_ce_h, t.saved_ce_h, 0.001)


func test_alter_spielstand_sichert_beim_letzten_checkpoint() -> void:
	var u := TrainingRun.from_dict({"id": &"v0_mini", "name": "v0 Mini", "budget_ce_h": 100.0,
		"max_quality": 50.0, "progress": 62.0, "running": true, "reached": 2})
	assert_almost_eq(u.saved_ce_h, 50.0, 0.001)
	assert_eq(u.save_mode, &"normal")
	assert_false(u.evaluated)


func test_sicherungen_und_rollback() -> void:
	var t := _run()
	t.set_save_mode(&"normal")
	t.step(10.0, 3.6)   # 34,56 CE·h, gesichert bei 30
	assert_almost_eq(t.saved_ce_h, 30.0, 0.001)
	var lost := t.rollback()
	assert_almost_eq(lost, 0.0456, 0.0001)
	assert_almost_eq(t.progress_ce_h, 30.0, 0.001)
	assert_eq(t.reached, 1, "der erreichte Checkpoint bleibt")
	assert_almost_eq(t.rollback(), 0.0, 0.0001, "direkt nach der Sicherung geht nichts verloren")


func test_seltener_sichern_ist_schneller_aber_riskanter() -> void:
	var oft := _run()
	oft.set_save_mode(&"often")
	var selten := _run()
	selten.set_save_mode(&"rare")
	assert_false(oft.set_save_mode(&"never"), "unbekannter Modus")
	oft.step(10.0, 2.2)
	selten.step(10.0, 2.2)
	assert_gt(selten.progress_ce_h, oft.progress_ce_h)
	assert_gt(selten.rollback(), oft.rollback())


func test_evaluation_pausiert_und_entschaerft() -> void:
	var t := _run()
	assert_false(t.start_evaluation(), "ohne Checkpoint gibt es nichts zu prüfen")
	t.step(10.0, 6.0)
	t.flaw = 6.0
	assert_true(t.start_evaluation())
	assert_true(t.is_evaluating())
	assert_false(t.start_evaluation(), "läuft schon")
	var before := t.progress_ce_h
	assert_true(t.step(1.0, 1.0).is_empty())
	assert_eq(t.progress_ce_h, before, "Training pausiert")
	assert_almost_eq(t.eval_fraction(), 0.25, 0.001)
	var e := t.step(10.0, 1.0)
	assert_eq(e.size(), 1)
	assert_eq(e[0].type, &"evaluation_done")
	assert_true(e[0].found)
	assert_true(t.evaluated)
	assert_almost_eq(t.flaw, TrainingRun.FLAW_FIX, 0.001)
	assert_false(t.start_evaluation(), "schon geprüft")
	t.step(10.0, 3.0)
	assert_eq(t.reached, 3)
	assert_false(t.evaluated, "neuer Checkpoint muss neu geprüft werden")
	assert_eq(t.flaw, 0.0)


func test_rollback_startet_evaluation_neu() -> void:
	var t := _run()
	t.step(10.0, 3.0)
	t.start_evaluation()
	t.step(1.0, 2.0)
	assert_almost_eq(t.eval_fraction(), 0.5, 0.001)
	t.rollback()
	assert_almost_eq(t.eval_fraction(), 0.0, 0.001)
	assert_true(t.is_busy())


func test_minor_startet_beim_vorgaenger() -> void:
	var t := TrainingRun.new({"id": &"v1_base", "name": "v1.1 Base", "budget_ce_h": 50.0, "max_quality": 80.0,
		"base_quality": 70.0, "major": 1, "minor": 1})
	t.running = true
	t.step(10.0, 1.4)
	assert_gt(t.best_quality(), 70.0, "schon der erste Checkpoint liegt über dem Vorgänger")
	assert_lt(t.best_quality(), 80.0)
	var u := TrainingRun.from_dict(JSON.parse_string(JSON.stringify(t.to_dict())))
	assert_eq(u.minor, 1)
	assert_almost_eq(u.base_quality, 70.0, 0.001)
