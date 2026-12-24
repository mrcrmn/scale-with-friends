extends GutTest
## Wellen, Strömung und Heckwellen: Shader und Spiel rechnen dieselben Zahlen, die Uhr läuft ohne Sprung um, und die
## Wellenhöhe stimmt mit dem überein, was man auf einem See dieser Größe erwartet.

const MID := Vector2(540, 420)

var _hs := 0.0
var _time := 0.0


func before_each() -> void:
	_hs = Waves.hs
	_time = Waves.time
	Waves.hold = -1.0
	WakeField.reset()


func after_each() -> void:
	Waves.hs = _hs
	Waves.time = _time
	Waves.hold = -1.0
	WakeField.reset()


func _numbers(text: String, from: String, to: String) -> PackedFloat64Array:
	var a := text.find(from)
	var part := text.substr(a + from.length(), text.find(to, a) - a - from.length())
	var out := PackedFloat64Array()
	for m in RegEx.create_from_string("-?\\d+\\.\\d+").search_all(part):
		out.append(m.get_string().to_float())
	return out


func test_shader_und_spiel_rechnen_mit_denselben_zahlen() -> void:
	var code := FileAccess.get_file_as_string("res://world/boats/waves.gdshaderinc")
	var waves := _numbers(code, "SEA_WAVE[5] = {", "};")
	var shape := _numbers(code, "SEA_SHAPE[5] = {", "};")
	assert_eq(waves.size(), Waves.WAVE.size() * 4)
	assert_eq(shape.size(), Waves.SHAPE.size() * 2)
	for i in Waves.WAVE.size():
		for k in 4:
			assert_almost_eq(waves[i * 4 + k], float(Waves.WAVE[i][k]), 0.00001, "Welle %d" % i)
		for k in 2:
			assert_almost_eq(shape[i * 2 + k], float(Waves.SHAPE[i][k]), 0.00001, "Form %d" % i)
	assert_eq(_numbers(code, "SEA_LAKE = ", ";"), PackedFloat64Array([Waves.SEE.x, Waves.SEE.y]))
	assert_eq(_numbers(code, "SEA_LAKE_R = ", ";"), PackedFloat64Array([Waves.SEE_R.x, Waves.SEE_R.y]))
	for word: String in ["smoothstep(0.45, 1.05, e)", "smoothstep(505.0, 545.0, p.y)", "smoothstep(440.0, 470.0, p.x)", "mix(0.32, 1.0,"]:
		assert_string_contains(code, word)


func test_ausgeschriebene_summe_stimmt_mit_der_tabelle_ueberein() -> void:
	Waves.time = 77.3
	for p: Vector2 in [Vector2(512, 390), Vector2(-60, 350), Vector2(633, 600)]:
		var sum := 0.0
		for i in Waves.WAVE.size():
			var w := Waves.WAVE[i]
			sum += Waves.SHAPE[i].x * sin(w.z * (w.x * p.x + w.y * p.y) - w.w * Waves.time + Waves.SHAPE[i].y)
		assert_almost_eq(Waves.raw(p.x, p.y), sum, 0.0001)


func test_die_uhr_laeuft_ohne_sprung_um() -> void:
	Waves.hs = 0.5
	Waves.time = 0.0
	var a := Waves.height(MID.x, MID.y)
	Waves.time = Waves.PERIOD
	assert_almost_eq(Waves.height(MID.x, MID.y), a, 0.002)
	Waves.time = Waves.PERIOD - 0.01
	Waves.advance(0.02)
	assert_almost_eq(Waves.time, 0.01, 0.0001)


func test_uhr_folgt_dem_host_weich_und_springt_nur_weit() -> void:
	Waves.time = 100.0
	Waves.advance(0.01, 100.6)
	assert_almost_eq(Waves.time, 100.01, 0.002, "kleine Abweichung ohne Ruck")
	for i in 3000:
		Waves.advance(0.01, 100.6 + (i + 1) * 0.01)
	assert_almost_eq(Waves.time, 130.6, 0.1, "aber sie holt auf")
	Waves.advance(0.01, 400.0)
	assert_almost_eq(Waves.time, 400.0, 0.02, "nach dem Schlafen springt sie")


func test_wellenhoehe_ist_die_die_draufsteht() -> void:
	# Hs = viermal die Streuung der Höhe (so messen es Bojen)
	Waves.hs = 0.68
	var sum := 0.0
	var n := 0
	var top := 0.0
	for i in 4000:
		Waves.time = i * 0.15
		var h := Waves.height(MID.x + (i % 7) * 13.0, MID.y)
		sum += h * h
		n += 1
		top = maxf(top, h)
	assert_between(4.0 * sqrt(sum / n), 0.55, 0.75)
	assert_lt(top, 0.68, "keine Monsterwellen")


func test_steigen_passt_zur_hoehe() -> void:
	Waves.hs = 0.4
	Waves.time = 31.0
	var v := Waves.rise(MID.x, MID.y)
	var a := Waves.height(MID.x, MID.y)
	Waves.time += 0.001
	assert_almost_eq((Waves.height(MID.x, MID.y) - a) / 0.001, v, 0.02)


func test_wind_macht_wellen_und_die_mole_haelt_sie_ab() -> void:
	assert_lt(Waves.height_for(0.0), 0.05)
	assert_almost_eq(Waves.height_for(Waves.WIND_NORMAL), Waves.NORMAL, 0.001)
	assert_almost_eq(Waves.height_for(1.0), Waves.STORM, 0.001)
	var last := 0.0
	for i in 21:
		assert_gte(Waves.height_for(i / 20.0), last)
		last = Waves.height_for(i / 20.0)
	assert_almost_eq(Waves.open(540, 420), 1.0, 0.001)
	assert_lt(Waves.open(620, 600), 0.4, "hinter der Mole")
	assert_lt(Waves.open(-60, 350), 0.4, "auf dem Fluss")
	Waves.hs = Waves.STORM
	Waves.follow_wind(Waves.LAG * 6.0, 0.0)
	assert_lt(Waves.hs, 0.06, "nach dem Sturm beruhigt es sich")


func test_wellen_laufen_wie_im_tiefen_wasser() -> void:
	# ω² = g·k, wie bei echten Wellen
	for w in Waves.WAVE:
		assert_almost_eq(w.w * w.w / w.z, 9.81, 0.15)
		assert_almost_eq(Vector2(w.x, w.y).length(), 1.0, 0.001)
		assert_almost_eq(fposmod(w.w * Waves.PERIOD + 0.5, TAU), 0.5, 0.02, "geht in PERIOD auf")


# --- Strömung ---------------------------------------------------------------------------------------------

func test_fluss_stroemt_see_und_hafen_stehen() -> void:
	var s := Stream.new(ValleyLayout.new())
	var river := s.at(-20, 354)
	assert_between(river.length(), 0.8, 1.2)
	assert_gt(river.x, 0.0, "zum See")
	assert_lt(s.at(540, 420).length(), 0.05)
	assert_lt(s.at(620, 600).length(), 0.05)
	assert_eq(s.at(0, 0), Vector2.ZERO, "an Land fließt nichts")
	assert_lt(s.at(-20, 338).length(), river.length(), "am Ufer langsamer")


# --- Heckwellen -------------------------------------------------------------------------------------------

func test_heckwelle_laeuft_zur_seite_und_vergeht() -> void:
	for i in 12:
		WakeField.lay(7, i * 2.5, 0.0, 0.3)
	var near := 0.0
	for k in 60:
		near = maxf(near, absf(WakeField.here(12.0, 2.0)))
		WakeField.advance(0.05)
	assert_gt(near, 0.08, "dicht hinter dem Boot schwappt es")
	assert_almost_eq(WakeField.here(12.0, 60.0), 0.0, 0.0001, "weit weg nicht")
	assert_eq(WakeField.here(12.0, 2.0, 7), 0.0, "die eigene Welle zählt nicht")
	var far := 0.0
	for k in 160:
		far = maxf(far, absf(WakeField.here(12.0, 14.0)))
		WakeField.advance(0.05)
	assert_between(far, 0.01, near, "sie kommt später und kleiner an")
	WakeField.advance(WakeField.LIFE + 1.0)
	assert_true(WakeField.trails.is_empty())


func test_grosse_boote_werfen_groessere_wellen() -> void:
	assert_gt(WakeField.height_of(6.0, 6.8, 2200.0), WakeField.height_of(6.0, 4.0, 210.0) * 1.5)
	assert_gt(WakeField.height_of(3.6, 4.0, 210.0), WakeField.height_of(12.0, 4.0, 210.0), "im Gleiten wieder flacher")
	assert_eq(WakeField.height_of(0.2, 6.8, 2200.0), 0.0)
