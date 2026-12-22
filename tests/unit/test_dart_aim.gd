extends GutTest
## Zielen und Fliegen: ruhige Hand mit Atem, Ausholen, Rausch, Wurflinie, Flug und wer im Weg steht.

const DT := 1.0 / 60.0


func _run(a: DartAim, seconds: float, use: bool, aim: bool, sway := Vector2(0.6, 0.6)) -> void:
	for i in roundi(seconds / DT):
		a.step(DT, use, aim, sway)


func test_atem_beruhigt_und_reicht_zwei_sekunden() -> void:
	var a := DartAim.new()
	_run(a, 0.5, false, false)
	var loose := a.offset.length()
	_run(a, 0.5, false, true)
	assert_lt(a.offset.length(), loose * 0.25, "RMB beruhigt die Hand")
	_run(a, 1.4, false, true)
	assert_lt(a.offset.length(), loose * 0.25, "das hält fast zwei Sekunden")
	_run(a, 0.6, false, true)
	assert_gt(a.offset.length(), loose, "danach zittert sie stärker als vorher")
	_run(a, 2.0, false, false)
	assert_almost_eq(a.offset.length(), loose, 0.001)
	assert_eq(a.breath, 1.0)
	_run(a, 0.5, false, true)
	assert_lt(a.offset.length(), loose * 0.25, "und nach der Pause wieder von vorn")


func test_loslassen_wirft_genau_einmal() -> void:
	var a := DartAim.new()
	assert_false(a.step(DT, false, false, Vector2.ZERO))
	_run(a, 0.5, true, false)
	assert_eq(a.pull, 1.0)
	assert_true(a.step(DT, false, false, Vector2.ZERO))
	var sure := a.scatter(Vector2.RIGHT).length()
	a.release()
	assert_false(a.step(DT, false, false, Vector2.ZERO))
	a.step(DT, true, false, Vector2.ZERO)
	assert_true(a.step(DT, false, false, Vector2.ZERO))
	assert_gt(a.scatter(Vector2.RIGHT).length(), sure * 4.0, "hastig geworfen streut")
	assert_almost_eq(sure, DartAim.LOOSE, 0.0001)


func test_langes_ausholen_macht_muede() -> void:
	var a := DartAim.new()
	_run(a, 1.0, true, false)
	var fresh := a.offset.length()
	_run(a, 4.0, true, false)
	assert_gt(a.offset.length(), fresh * 1.3)


func test_rausch_veraendert_das_zielen() -> void:
	var size: Array[float] = []
	for stage in 4:
		var t := Tipsy.new(3)
		t.set_stage(stage)
		for i in 300:
			t.step(DT)
		var worst := 0.0
		for i in 400:
			worst = maxf(worst, t.aim_sway(i * 0.1).length() * DartAim.SWAY)
		size.append(worst)
	assert_lt(size[1], size[0], "nach einem Bier ruhiger als nüchtern")
	assert_gt(size[2], size[0])
	assert_gt(size[3], DartBoard.DOUBLE_OUT * 0.8, "sturzbetrunken schwankt man über die ganze Scheibe")
	assert_lt(size[0] * DartAim.STEADY, 0.016, "ruhig passt es in ein Feld")


func test_wurflinie() -> void:
	assert_true(DartLane.behind_line(Vector3(0, -1.4, DartLane.LINE + 0.3)))
	assert_false(DartLane.behind_line(Vector3(0, -1.4, 1.5)))
	assert_true(DartLane.too_close(Vector3(0, -1.4, 1.5)))
	assert_false(DartLane.behind_line(Vector3(2.0, -1.4, DartLane.LINE + 0.3)), "daneben")
	assert_false(DartLane.behind_line(Vector3(0, -1.4, DartLane.LINE + DartLane.DEEP + 0.2)))
	assert_true(DartLane.behind_line(Vector3(0, -1.4, DartLane.LINE - 0.3), DartLane.SLACK))


func test_flug_beginnt_und_endet_wo_er_soll() -> void:
	var from := Vector3(0.2, 0.1, 2.6)
	var to := Vector3(-0.1, 0.14, 0.0)
	assert_almost_eq(DartLane.flight(from, to, 0.0).origin, from, Vector3.ONE * 0.0001)
	assert_almost_eq(DartLane.flight(from, to, 1.0).origin, to, Vector3.ONE * 0.0001)
	assert_gt(DartLane.flight(from, to, 0.5).origin.y, 0.2, "kleiner Bogen")
	assert_lt((-DartLane.flight(from, to, 1.0).basis.z).z, -0.9, "Spitze zur Scheibe")
	assert_lt((-DartLane.flight(from, to, 1.0).basis.z).y, 0.0, "kommt leicht von oben")


func test_blick_auf_die_scheibe() -> void:
	assert_almost_eq(DartLane.on_board(Vector3(0, 0, 2.0), Vector3(0.1, 0.05, -1.0)), Vector2(0.2, 0.1), Vector2.ONE * 0.0001)
	assert_eq(DartLane.on_board(Vector3(0, 0, 2.0), Vector3(0, 0, 1)), Vector2.INF)
	assert_eq(DartLane.on_board(Vector3(0, 0, -1.0), Vector3(0, 0, -1)), Vector2.INF)


func test_wer_in_der_bahn_steht() -> void:
	var from := Vector3(0, 0.0, 2.6)
	var to := Vector3(0, 0.1, 0)
	var hit := DartLane.crosses(from, to, Vector3(0.1, -1.45, 1.2), 0.52, 1.69)
	assert_between(hit, 0.2, 0.5, "vorn am Bauch, nicht in der Mitte")
	assert_eq(DartLane.crosses(from, to, Vector3(0.9, -1.45, 1.2), 0.52, 1.69), -1.0, "steht daneben")
	assert_eq(DartLane.crosses(from, to, Vector3(0, -1.45, 3.6), 0.52, 1.69), -1.0, "steht hinter dem Werfer")
	assert_eq(DartLane.crosses(from, to, Vector3(0, -3.6, 1.2), 0.52, 1.69), -1.0, "Pfeil fliegt darüber")
