extends GutTest

const DT := 1.0 / 120.0


func _run(m: BlobMotor, seconds: float, wish: Vector3, on_floor := true, sprint := false) -> void:
	for i in int(seconds / DT):
		m.step(DT, wish, on_floor, sprint, false)


func test_beschleunigt_auf_laufgeschwindigkeit() -> void:
	var m := BlobMotor.new()
	_run(m, 1.0, Vector3.FORWARD)
	assert_almost_eq(m.velocity.length(), BlobMotor.WALK_SPEED, 0.01)
	_run(m, 1.0, Vector3.FORWARD, true, true)
	assert_almost_eq(m.velocity.length(), BlobMotor.SPRINT_SPEED, 0.01)


func test_bremst_schnell_ab() -> void:
	var m := BlobMotor.new()
	_run(m, 1.0, Vector3.FORWARD)
	_run(m, 0.2, Vector3.ZERO)
	assert_almost_eq(m.velocity.length(), 0.0, 0.01)


func test_last_bremst() -> void:
	var m := BlobMotor.new()
	m.speed_factor = 0.5
	_run(m, 2.0, Vector3.FORWARD)
	assert_almost_eq(m.velocity.length(), BlobMotor.WALK_SPEED * 0.5, 0.01)


func test_sprung_mit_puffer_und_coyote() -> void:
	var m := BlobMotor.new()
	_run(m, 0.1, Vector3.ZERO)
	# Kurz nach dem Verlassen der Kante darf noch gesprungen werden
	m.step(DT, Vector3.ZERO, false, false, true)
	m.press_jump()
	assert_true(m.step(DT, Vector3.ZERO, false, false, true))
	assert_gt(m.velocity.y, 6.0)
	# In der Luft kein zweiter Sprung
	m.press_jump()
	assert_false(m.step(DT, Vector3.ZERO, false, false, true))


func test_puffer_springt_bei_landung() -> void:
	var m := BlobMotor.new()
	_run(m, 0.5, Vector3.ZERO, false)
	m.press_jump()
	m.step(DT, Vector3.ZERO, false, false, true)
	assert_true(m.step(DT, Vector3.ZERO, true, false, true), "Sprung kurz vor der Landung zählt")


func test_zu_schwer_kein_sprung() -> void:
	var m := BlobMotor.new()
	m.jump_factor = 0.0
	m.press_jump()
	assert_false(m.step(DT, Vector3.ZERO, true, false, true))


func test_kurzer_tastendruck_kurzer_sprung() -> void:
	var lang := BlobMotor.new()
	var kurz := BlobMotor.new()
	var peak_lang := 0.0
	var peak_kurz := 0.0
	var h_lang := 0.0
	var h_kurz := 0.0
	for m: BlobMotor in [lang, kurz]:
		m.press_jump()
		m.step(DT, Vector3.ZERO, true, false, true)
	for i in 120:
		lang.step(DT, Vector3.ZERO, false, false, true)
		kurz.step(DT, Vector3.ZERO, false, false, i < 6)
		h_lang += lang.velocity.y * DT
		h_kurz += kurz.velocity.y * DT
		peak_lang = maxf(peak_lang, h_lang)
		peak_kurz = maxf(peak_kurz, h_kurz)
	assert_lt(peak_kurz, peak_lang * 0.7)


func test_wackelfeder_kommt_zur_ruhe() -> void:
	var j := Jiggle.new()
	j.kick(Vector3(0, -3, 0))
	var peak := 0.0
	for i in 240:
		j.step(DT)
		peak = maxf(peak, absf(j.value.y))
	assert_gt(peak, 0.05, "der Stoß ist sichtbar")
	assert_almost_eq(j.value.length(), 0.0, 0.01, "und klingt nach zwei Sekunden ab")
