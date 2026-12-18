extends GutTest


func test_noten() -> void:
	assert_eq(QualityScore.grade(100), "Perfect")
	assert_eq(QualityScore.grade(95), "Perfect")
	assert_eq(QualityScore.grade(94.9), "Good")
	assert_eq(QualityScore.grade(80), "Good")
	assert_eq(QualityScore.grade(60), "Okay")
	assert_eq(QualityScore.grade(35), "Wobbly")
	assert_eq(QualityScore.grade(34.9), "Botched")
	assert_eq(QualityScore.grade(0), "Botched")
	assert_eq(QualityScore.grade(-5), "Botched")


func test_ausfallrate_grenzen() -> void:
	assert_almost_eq(QualityScore.failure_multiplier(100), 0.5, 0.0001)
	assert_almost_eq(QualityScore.failure_multiplier(0), 2.5, 0.0001)
	assert_almost_eq(QualityScore.failure_multiplier(150), 0.5, 0.0001)
	assert_almost_eq(QualityScore.failure_multiplier(-20), 2.5, 0.0001)


func test_ausfallrate_faellt_stetig() -> void:
	var last := 99.0
	for s in range(0, 101, 5):
		var m := QualityScore.failure_multiplier(s)
		assert_lt(m, last, "bei %d Punkten" % s)
		last = m
	assert_lt(QualityScore.failure_multiplier(80), 1.0, "Gut ist besser als Durchschnitt")
	assert_gt(QualityScore.failure_multiplier(40), 1.0, "Wackelig ist schlechter als Durchschnitt")


func test_gewichteter_mittelwert() -> void:
	assert_almost_eq(QualityScore.combine([[100, 0.6], [50, 0.4]]), 80.0, 0.0001)
	assert_almost_eq(QualityScore.combine([[120, 1.0]]), 100.0, 0.0001)
	assert_eq(QualityScore.combine([]), 0.0)


func test_vorschaden_deckelt() -> void:
	assert_eq(QualityScore.apply_condition(98, 1.0), 98.0)
	assert_almost_eq(QualityScore.apply_condition(98, 0.5), 70.0, 0.0001)
	assert_almost_eq(QualityScore.apply_condition(98, 0.0), 40.0, 0.0001)
	assert_eq(QualityScore.apply_condition(30, 0.0), 30.0)


func test_beschreibung() -> void:
	assert_eq(QualityScore.describe(100), "Quality 100 – Perfect · failure rate ×0.50")
	assert_string_contains(QualityScore.describe(87.4), "Quality 87 – Good")


func test_ergebnis_serialisierung_klemmt_werte() -> void:
	var r := MinigameResult.from_dict({"score": 250.0, "damaged": true, "notes": ["a"]})
	assert_eq(r.score, 100.0, "Host traut keinem Wert über 100")
	assert_true(r.damaged)
	var back := MinigameResult.from_dict(r.to_dict())
	assert_eq(back.notes.size(), 1)
