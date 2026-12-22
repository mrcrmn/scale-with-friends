extends GutTest
## Rausch: Aufnahme mit Verzögerung, Stufen, Filmriss, Ausnüchtern und die Wirkung je Stufe.

const DT := 1.0 / 60.0


func _run(t: Tipsy, seconds: float, moving := false) -> Dictionary:
	var seen := {}
	for i in int(round(seconds / DT)):
		for e in t.step(DT, moving):
			seen[e] = int(seen.get(e, 0)) + 1
	return seen


func test_nuechtern_aendert_nichts() -> void:
	var t := Tipsy.new(1)
	assert_eq(_run(t, 30.0, true), {})
	assert_true(t.sober())
	assert_eq(t.walk(Vector3(0, 0, -1)), Vector3(0, 0, -1))
	assert_eq(t.pace(), 1.0)
	assert_eq(t.steer(DT, 0.4), 0.4)
	assert_eq(t.roll(), 0.0)
	assert_eq(t.lean(), Vector2.ZERO)


func test_bier_wirkt_erst_nach_und_nach() -> void:
	var t := Tipsy.new(1)
	t.drink(Tipsy.BEER)
	_run(t, 2.0)
	assert_eq(t.stage, Tipsy.Stage.SOBER, "gleich nach dem Schluck merkt er nichts")
	_run(t, 18.5)
	assert_almost_eq(t.level, Tipsy.BEER, 0.005)
	assert_eq(t.stage, Tipsy.Stage.BUZZED)


func test_jede_stufe_und_filmriss() -> void:
	var t := Tipsy.new(1)
	var stages: Array[int] = []
	var seen := {}
	for beer in 5:
		t.drink(Tipsy.BEER)
		for i in int(21.0 / DT):
			for e in t.step(DT):
				seen[e] = true
				if e == &"stage":
					stages.append(t.stage)
		if seen.has(&"blackout"):
			break
	assert_eq(stages.slice(0, 3), [1, 2, 3], "eine Stufe nach der anderen")
	assert_true(seen.has(&"blackout"))
	assert_almost_eq(t.level, Tipsy.BLACKOUT_REST, 0.1)


func test_filmriss_dunkelt_ab_und_endet() -> void:
	var t := Tipsy.new(1)
	t.level = 0.99
	t.drink(0.1)
	assert_eq(_run(t, 1.5).get(&"blackout"), 1)
	assert_gt(t.blackout, 0.0)
	assert_eq(t.stomach, 0.0, "was noch im Magen war, zählt nicht mehr")
	assert_false(t.start_sip(), "im Filmriss trinkt niemand")
	_run(t, Tipsy.BLACKOUT_TIME)
	assert_eq(t.blackout, 0.0)
	assert_true(t.start_sip())


func test_ausnuechtern_wasser_kaffee() -> void:
	var a := Tipsy.new(1)
	var b := Tipsy.new(1)
	a.level = 0.6
	b.level = 0.6
	b.water()
	_run(a, 60.0)
	_run(b, 60.0)
	assert_almost_eq(0.6 - b.level, (0.6 - a.level) * 2.0, 0.005, "Wasser verdoppelt")
	a.level = 0.6
	a.sober_up(0.35)
	assert_almost_eq(a.level, 0.25, 0.0001)
	a.sober_up(5.0)
	assert_eq(a.level, 0.0)
	_run(b, Tipsy.SOBER_TIME)
	assert_eq(b.stage, Tipsy.Stage.SOBER)
	assert_true(b.sober())


func test_stufe_flackert_nicht_an_der_grenze() -> void:
	var t := Tipsy.new(1)
	t.level = Tipsy.LIMITS[1] + 0.001
	t.step(DT)
	assert_eq(t.stage, Tipsy.Stage.TIPSY)
	t.level = Tipsy.LIMITS[1] - 0.01
	t.step(DT)
	assert_eq(t.stage, Tipsy.Stage.TIPSY, "knapp darunter bleibt er noch")
	t.level = Tipsy.LIMITS[1] - Tipsy.HOLD - 0.01
	t.step(DT)
	assert_eq(t.stage, Tipsy.Stage.BUZZED)


func test_schluck_zaehlt_einmal_und_erst_am_mund() -> void:
	var t := Tipsy.new(1)
	assert_true(t.start_sip())
	assert_false(t.start_sip(), "erst austrinken")
	assert_eq(_run(t, Tipsy.SWALLOW_AT - 0.1), {})
	assert_gt(t.sip_pose(), 0.9)
	assert_eq(_run(t, 1.0), {&"sip": 1})
	assert_false(t.sipping())
	assert_eq(t.sip_pose(), 0.0)
	t.start_sip()
	_run(t, 0.2)
	t.cancel_sip()
	assert_eq(_run(t, 2.0), {}, "abgebrochen: nicht geschluckt")


func test_stolpern_nur_ganz_betrunken_und_im_laufen() -> void:
	for s in [Tipsy.Stage.BUZZED, Tipsy.Stage.TIPSY]:
		var t := Tipsy.new(3)
		t.set_stage(s)
		assert_false(_run(t, 40.0, true).has(&"stumble"), "Stufe %d" % s)
	var still := Tipsy.new(3)
	still.set_stage(Tipsy.Stage.WASTED)
	assert_false(_run(still, 30.0, false).has(&"stumble"), "im Stehen fällt er nicht um")
	var falls := 0
	for i in 20:
		var t := Tipsy.new(i)
		t.set_stage(Tipsy.Stage.WASTED)
		falls += int(_run(t, 30.0, true).get(&"stumble", 0))
	assert_between(falls / 20.0, 1.2, 5.0, "in 30 s Laufen etwa zwei- bis dreimal")


func test_schluckauf_ab_stufe_zwei() -> void:
	var a := Tipsy.new(5)
	a.set_stage(Tipsy.Stage.BUZZED)
	assert_false(_run(a, 30.0).has(&"hiccup"))
	var b := Tipsy.new(5)
	b.set_stage(Tipsy.Stage.TIPSY)
	assert_between(int(_run(b, 40.0).get(&"hiccup", 0)), 2, 7)


func test_schlingern_bleibt_in_grenzen() -> void:
	for s in [1, 2, 3]:
		var t := Tipsy.new(7)
		t.set_stage(s)
		var widest := 0.0
		for i in int(20.0 / DT):
			t.step(DT)
			var way := t.walk(Vector3(0, 0, -1))
			assert_almost_eq(way.length(), 1.0, 0.001)
			widest = maxf(widest, absf(rad_to_deg(t.stagger())))
			assert_between(t.pace(), 0.55, 1.2)
		assert_between(widest, Tipsy.STAGGER[s] * 0.6, Tipsy.STAGGER[s] + 0.01, "Stufe %d" % s)


func test_lenken_kommt_spaet_an_und_bleibt_beherrschbar() -> void:
	var t := Tipsy.new(2)
	t.set_stage(Tipsy.Stage.WASTED)
	for i in 60:
		t.steer(DT, 0.0)
	var first := t.steer(DT, 1.0)
	assert_lt(first, 0.5, "der Einschlag kommt nicht sofort an")
	for i in int(0.35 / DT):
		first = t.steer(DT, 1.0)
	assert_gt(first, 0.6, "nach einer Drittelsekunde schon")
	var lowest := 1.0
	for i in int(30.0 / DT):
		t.step(DT)
		lowest = minf(lowest, t.steer(DT, 1.0))
	assert_gt(lowest, 0.6, "voll gegenlenken gewinnt immer")


func test_the_peak_beim_zielen() -> void:
	var by_stage: Array[float] = []
	for s in 4:
		var t := Tipsy.new(2)
		t.set_stage(s)
		by_stage.append(t.aim_sway(1.0).length())
	assert_lt(by_stage[1], by_stage[0], "ein Bier: ruhigste Hand")
	assert_gt(by_stage[2], by_stage[0])
	assert_gt(by_stage[3], by_stage[2])


func test_mitspieler_folgt_der_stufe() -> void:
	var t := Tipsy.new(1)
	t.follow(3)
	_run(t, 5.0, true)
	assert_almost_eq(t.power, 3.0, 0.001)
	assert_true(t.dizzy())
	assert_false(_run(t, 30.0, true).has(&"stumble"), "Umfallen entscheidet sein eigener Rechner")
	t.follow(99)
	assert_eq(t.stage, Tipsy.Stage.WASTED, "Unsinn aus dem Netz wird begrenzt")
	t.follow(0)
	_run(t, 5.0)
	assert_true(t.sober())


func test_getraenke() -> void:
	var beer := DrinkData.new()
	beer.sips = 4
	beer.alcohol = 0.25
	var t := Tipsy.new(1)
	var glass := ItemInstance.new(beer)
	assert_eq(beer.fill(glass), 1.0)
	assert_eq([beer.take_sip(glass, t), beer.take_sip(glass, t), beer.take_sip(glass, t), beer.take_sip(glass, t)], [3, 2, 1, 0])
	assert_almost_eq(t.stomach, 0.25, 0.0001)
	assert_eq(beer.take_sip(glass, t), 0, "leeres Glas")
	assert_almost_eq(t.stomach, 0.25, 0.0001)
	var coffee := DrinkData.new()
	coffee.sips = 2
	coffee.sobers = 0.35
	t.level = 0.5
	var cup := ItemInstance.new(coffee)
	coffee.take_sip(cup, t)
	coffee.take_sip(cup, t)
	assert_almost_eq(t.level, 0.15, 0.0001)


func test_lider_beim_filmriss() -> void:
	assert_eq(TipsyOverlay.lids(0.0), 0.0)
	assert_eq(TipsyOverlay.lids(Tipsy.BLACKOUT_TIME), 0.0)
	assert_almost_eq(TipsyOverlay.lids(Tipsy.BLACKOUT_TIME * 0.6), 1.0, 0.001)
	assert_lt(TipsyOverlay.lids(0.1), 0.1)
