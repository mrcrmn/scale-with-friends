extends GutTest
## Tests für Welpenschutz und Aufholjagd der Konkurrenz.

func test_schutz_faellt_mit_den_finanzierungsrunden() -> void:
	assert_eq(RivalPace.mercy(false, false), 1.0)
	assert_eq(RivalPace.mercy(true, false), RivalPace.MERCY_STARTUP)
	assert_eq(RivalPace.mercy(true, true), 0.0)


func test_schutz_gilt_nur_wer_hinten_liegt() -> void:
	assert_almost_eq(RivalPace.pace(20.0, 50.0, 1.0), RivalPace.MERCY_FLOOR, 0.001)
	assert_eq(RivalPace.pace(60.0, 50.0, 1.0), 1.0, "wer vorn liegt, bekommt nichts geschenkt")
	assert_eq(RivalPace.pace(20.0, 50.0, 0.0), 1.0, "nach der Series A ist der Schutz weg")
	assert_eq(RivalPace.pace(0.0, 50.0, 1.0), 1.0, "ohne eigenes Modell läuft die Zeit normal")
	assert_gt(RivalPace.pace(50.0, 50.0, 1.0), RivalPace.pace(40.0, 50.0, 1.0), "besser bauen lohnt sich")


func test_aufholjagd_nur_gegen_den_vorsprung() -> void:
	assert_almost_eq(RivalPace.catch_up(100.0, 80.0, 0.3), 6.0, 0.001)
	assert_eq(RivalPace.catch_up(70.0, 80.0, 0.3), 0.0)
	assert_lt(RivalPace.catch_up(100.0, 80.0, 0.3), 20.0, "niemand springt dabei vorbei")


func test_echte_labs_jagen_unterschiedlich() -> void:
	var c := SimConfig.from_site(SimConfig.load_site(), 1)
	for r: Dictionary in c.rivals:
		assert_between(float(r.chase), 0.05, 0.5, "%s" % r.id)
