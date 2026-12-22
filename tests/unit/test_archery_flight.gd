extends GutTest
## Bogenplatz: Flugbahn, Wind, Spannen des Bogens und der Rechner für den Bot.

const EYE := Vector3(0, 1.4, 0)


func _shot(dir: Vector3, draw := 1.0, wind := Vector2.ZERO) -> Dictionary:
	return {"from": EYE, "dir": dir.normalized(), "draw": draw, "wind": wind, "clock": 0.0}


func test_pfeil_faellt_mit_der_entfernung() -> void:
	var s := _shot(Vector3.FORWARD)
	var before := 0.0
	for d: float in [12.0, 20.0, 30.0]:
		var t := ArrowFlight.crossing(s, Vector3(0, 0, -d), Vector3.BACK)
		var p := ArrowFlight.at(s, t)
		assert_almost_eq(p.z, -d, 0.001, "kommt auf %d m an" % d)
		var fall := EYE.y - p.y
		assert_gt(fall, before, "weiter weg fällt er tiefer")
		before = fall
	assert_almost_eq(before, 0.5 * 9.8 * pow(30.0 / 42.0, 2.0), 0.01)


func test_schwacher_zug_ist_langsamer() -> void:
	assert_gt(ArrowFlight.speed(1.0), ArrowFlight.speed(0.5))
	var weak := ArrowFlight.crossing(_shot(Vector3.FORWARD, 0.4), Vector3(0, 0, -20), Vector3.BACK)
	var full := ArrowFlight.crossing(_shot(Vector3.FORWARD), Vector3(0, 0, -20), Vector3.BACK)
	assert_gt(weak, full)


func test_wind_schiebt_zur_seite() -> void:
	var right := _shot(Vector3.FORWARD, 1.0, Vector2(5, 0))
	var left := _shot(Vector3.FORWARD, 1.0, Vector2(-5, 0))
	var t := ArrowFlight.crossing(right, Vector3(0, 0, -30), Vector3.BACK)
	assert_gt(ArrowFlight.at(right, t).x, 0.4)
	assert_almost_eq(ArrowFlight.at(right, t).x, -ArrowFlight.at(left, t).x, 0.0001)
	var head := _shot(Vector3.FORWARD, 1.0, Vector2(0, 6))
	assert_gt(ArrowFlight.crossing(head, Vector3(0, 0, -30), Vector3.BACK), t, "Gegenwind bremst")


func test_pfeil_nach_hinten_trifft_nichts() -> void:
	assert_eq(ArrowFlight.crossing(_shot(Vector3.BACK), Vector3(0, 0, -12), Vector3.BACK), ArrowFlight.NEVER)
	assert_eq(ArrowFlight.crossing(_shot(Vector3.UP), Vector3(0, 0, -30), Vector3.BACK), ArrowFlight.NEVER)


func test_marken_im_visier_passen_zur_bahn() -> void:
	for d: float in [12.0, 20.0, 30.0, 60.0]:
		var a := ArrowFlight.drop_angle(d)
		var s := _shot(Vector3(0, sin(a), -cos(a)))
		var t := ArrowFlight.crossing(s, Vector3(0, 0, -d), Vector3.BACK)
		assert_almost_eq(ArrowFlight.at(s, t).y, EYE.y, 0.03, "Marke für %d m" % d)


func test_wind_ist_auf_jedem_rechner_gleich() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var a := RangeWind.new()
	a.roll(rng, 3)
	var b := RangeWind.new()
	b.apply_dict(a.to_dict())
	for t: float in [0.0, 3.3, 41.0]:
		assert_eq(a.at(t), b.at(t))
		assert_lt(a.at(t).length(), RangeWind.STRONG * 1.6)
	assert_ne(a.at(0.0), a.at(5.0), "Böen")


func test_wind_folgt_dem_wetter_wenn_es_eins_gibt() -> void:
	var w := RangeWind.new()
	w.source = func() -> Vector2: return Vector2(3, -1)
	w.roll(RandomNumberGenerator.new(), 2)
	assert_eq(w.base, Vector2(3, -1))


func test_spannen_und_loslassen() -> void:
	var b := BowDraw.new()
	for i in 60:
		assert_eq(b.step(0.02, true), 0.0)
	assert_eq(b.draw, 1.0)
	assert_eq(b.step(0.02, false), 1.0, "der Pfeil geht mit vollem Zug los")
	assert_false(b.nocked)
	assert_eq(b.step(0.02, true), 0.0)
	assert_eq(b.draw, 0.0, "ohne Pfeil lässt sich nicht spannen")
	for i in 60:
		b.step(0.02, false)
	assert_true(b.nocked)


func test_kurzes_antippen_schiesst_nicht() -> void:
	var b := BowDraw.new()
	b.step(0.05, true)
	assert_eq(b.step(0.02, false), 0.0)
	assert_true(b.nocked)


func test_zu_langes_halten_zittert_und_gibt_nach() -> void:
	var b := BowDraw.new()
	for i in 80:
		b.step(0.02, true)
	assert_eq(b.shiver(), 0.0, "am Anfang ruhig")
	for i in 200:
		b.step(0.02, true)
	assert_gt(b.shiver(), 0.4)
	for i in 200:
		b.step(0.02, true)
	assert_true(b.gave_up)
	assert_lt(b.draw, 0.1)
	assert_eq(b.step(0.02, false), 0.0, "danach löst sich kein Schuss")


func test_kein_schuss_ohne_erlaubnis() -> void:
	var b := BowDraw.new()
	for i in 60:
		b.step(0.02, true)
	assert_eq(b.step(0.02, false, false), 0.0, "der Zug ist vorbei")


func test_rausch_laesst_das_visier_wandern() -> void:
	var sober := Tipsy.new(1)
	var drunk := Tipsy.new(1)
	drunk.set_stage(Tipsy.Stage.WASTED)
	var b := BowDraw.new()
	var calm := 0.0
	var wild := 0.0
	for i in 200:
		calm = maxf(calm, b.sway(sober.aim_sway(i * 0.1)).length())
		wild = maxf(wild, b.sway(drunk.aim_sway(i * 0.1)).length())
	assert_gt(wild, calm * 3.0)


func test_bot_trifft_die_mitte_trotz_wind_und_lauf() -> void:
	var wind := Vector2(4.5, -1.5)
	for i in TargetWalk.count():
		for clock: float in [0.4, 3.4, 9.7, 22.0]:
			var dir := ArcherBot.lead(EYE, i, 77, clock, 1.0, wind)
			var hit := TargetWalk.trace({"from": EYE, "dir": dir, "draw": 1.0, "wind": wind, "clock": clock}, 77, 1.0)
			if hit.get("i") != i:
				# Ein näheres Ziel läuft gerade durchs Bild
				assert_lt(int(hit.i), i)
				continue
			assert_eq(hit.ring, 5, "Ziel %d bei %.1f" % [i, clock])
