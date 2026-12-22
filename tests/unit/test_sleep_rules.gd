extends GutTest
## Schlafen: wer liegt, wer zählt, wann es losgeht und wer aufweckt. Dazu Zeitraffer und Schlafplätze.

const ALL := [1, 2, 3]


func _all_lying(hour := 21.0) -> SleepRoster:
	var r := SleepRoster.new()
	for i in ALL.size():
		assert_true(r.lie(ALL[i], StringName("bett_%d" % i), hour))
	return r


func test_schlafenszeit_von_acht_bis_sieben() -> void:
	for hour: float in [20.0, 23.9, 0.0, 6.99]:
		assert_true(SleepRoster.is_bedtime(hour), str(hour))
	for hour: float in [7.0, 12.0, 19.99]:
		assert_false(SleepRoster.is_bedtime(hour), str(hour))
	assert_almost_eq(SleepRoster.hours_left(20.0), 11.0, 0.0001)
	assert_almost_eq(SleepRoster.hours_left(2.5), 4.5, 0.0001)


func test_ein_bett_ein_schlaefer() -> void:
	var r := SleepRoster.new()
	assert_false(r.lie(1, &"sofa", 15.0), "tagsüber nicht")
	assert_true(r.lie(1, &"sofa", 21.0))
	assert_false(r.lie(2, &"sofa", 21.0), "besetzt")
	assert_false(r.lie(1, &"feldbett", 21.0), "liegt schon")
	assert_false(r.lie(2, &"", 21.0))
	assert_eq(r.bed_of(1), &"sofa")
	assert_eq(r.rise(1), &"sofa")
	assert_eq(r.bed_of(1), &"")
	assert_true(r.lie(2, &"sofa", 21.0), "wieder frei")


func test_los_geht_es_erst_wenn_alle_eine_weile_liegen() -> void:
	var r := SleepRoster.new()
	r.lie(1, &"a", 21.0)
	r.lie(2, &"b", 21.0)
	assert_eq(r.count(ALL), Vector2i(2, 3))
	assert_false(r.ready_after(60.0, ALL, 21.0), "einer fehlt")
	r.lie(3, &"c", 21.0)
	assert_false(r.ready_after(SleepRoster.SETTLE * 0.5, ALL, 21.0), "kurz warten, falls es sich jemand anders überlegt")
	assert_true(r.ready_after(SleepRoster.SETTLE, ALL, 21.0))
	r.rise(2)
	assert_false(r.ready_after(60.0, ALL, 21.0), "Aufstehen geht jederzeit")
	r.lie(2, &"b", 21.0)
	assert_false(r.ready_after(0.01, ALL, 21.0), "die Wartezeit beginnt von vorn")


func test_wer_liegen_bleibt_schlaeft_abends_wieder_ein() -> void:
	var r := _all_lying()
	r.dusk(23.0)
	r.wake_all()
	assert_false(r.dusk(23.1), "nach dem Wecker bleibt man in derselben Nacht wach")
	assert_eq(r.count(ALL).x, 0)
	assert_false(r.dusk(7.0))
	assert_false(r.dusk(19.9))
	assert_eq(r.count(ALL).x, 0, "tagsüber schläft niemand")
	assert_true(r.dusk(20.0), "abends schlafen alle, die noch liegen")
	assert_true(r.all_in_bed(ALL))
	assert_false(r.dusk(20.1), "nur einmal je Abend")


func test_wer_weg_ist_zaehlt_nicht_und_neue_zaehlen_mit() -> void:
	var r := _all_lying()
	r.rise(3)
	assert_false(r.all_in_bed(ALL))
	assert_true(r.all_in_bed([1, 2]), "Spieler 3 hat die Verbindung verloren")
	assert_false(r.all_in_bed([1, 2, 4]), "Spieler 4 ist neu und steht noch")
	assert_eq(r.count([1, 2, 4]), Vector2i(2, 3))
	assert_false(r.all_in_bed([]), "ohne Spieler schläft niemand")


func test_allein_reicht_ein_bett() -> void:
	var r := SleepRoster.new()
	r.lie(1, &"sofa", 20.0)
	assert_true(r.ready_after(SleepRoster.SETTLE, [1], 20.0))


func test_wecker_weckt_alle_und_die_nacht_beginnt_nicht_von_selbst_neu() -> void:
	var r := _all_lying(23.0)
	r.wake_all()
	assert_eq(r.count(ALL), Vector2i(0, 3))
	assert_eq(r.bed_of(1), &"bett_0", "liegt noch, ist aber wach")
	assert_false(r.ready_after(60.0, ALL, 23.0))
	for i in ALL.size():
		r.rise(ALL[i])
		r.lie(ALL[i], StringName("bett_%d" % i), 23.5)
	assert_true(r.ready_after(SleepRoster.SETTLE, ALL, 23.5), "wieder hingelegt")


func test_was_aufweckt() -> void:
	assert_true(SleepRoster.wakes({"type": &"overheat"}))
	assert_true(SleepRoster.wakes({"type": &"breaker_tripped", "blackout": true}))
	assert_false(SleepRoster.wakes({"type": &"cooled_down"}))
	assert_false(SleepRoster.wakes({"type": &"new_day"}))
	assert_false(SleepRoster.wakes({}))


# --- Zeitraffer -----------------------------------------------------------------------------------

func test_zeitraffer_laeuft_von_abend_bis_sieben() -> void:
	var l := SleepLapse.new(20.0)
	assert_almost_eq(l.length(), SleepLapse.FALL_ASLEEP + SleepLapse.LENGTH.y, 0.001)
	l.step(SleepLapse.FALL_ASLEEP)
	assert_almost_eq(l.hour(), 20.0, 0.001, "erst fallen die Augen zu")
	var before := 0.0
	while not l.is_over():
		l.step(1.0 / 30.0)
		assert_gte(l.slept(), before, "die Uhr läuft nie zurück")
		before = l.slept()
	assert_almost_eq(l.hour(), 7.0, 0.001)
	assert_lt(SleepLapse.new(6.0).length(), l.length(), "kurz vor dem Morgen dauert es nicht so lange")


func test_takte_fuellen_genau_die_luecke() -> void:
	var l := SleepLapse.new(20.0)
	var done := 0
	const TICK_H := 0.005
	while not l.is_over():
		l.step(1.0 / 60.0)
		done += l.ticks_due(done * TICK_H, TICK_H)
	assert_eq(done, 2200, "elf Stunden zu je 200 Takten")
	assert_eq(l.ticks_due(11.0, TICK_H), 0)


# --- Schlafplätze ---------------------------------------------------------------------------------

func test_platz_anmelden() -> void:
	SleepSpots.clear()
	var v := SleepSpots.version()
	var at := Transform3D(Basis(Vector3.UP, 0.5), Vector3(-7.31, 3.42, 2.0))
	var key := SleepSpots.register(at, SleepSpots.BED)
	assert_eq(SleepSpots.register(at, SleepSpots.BED), key, "zweimal angemeldet zählt einmal")
	assert_eq(SleepSpots.all().size(), 1)
	assert_gt(SleepSpots.version(), v)
	assert_eq(SleepSpots.find(key).kind, SleepSpots.BED)
	assert_true((SleepSpots.find(key).place as Transform3D).is_equal_approx(at))
	SleepSpots.register(at.translated(Vector3.RIGHT * 1.2), SleepSpots.BED)
	assert_eq(SleepSpots.all().size(), 2)
	SleepSpots.clear()
	assert_eq(SleepSpots.find(key), {})
