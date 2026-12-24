extends GutTest
## Mischung des Motorklangs: Schichten, Abspielrate, erkannte Gangwechsel und die Klangdateien.

const DT := 1.0 / 120.0

var _mix: EngineMix
var _box: Gearbox
var _ups := 0
var _downs := 0
var _events: Array[String] = []


func before_each() -> void:
	_mix = EngineMix.new()
	_box = Gearbox.new()
	_ups = 0
	_downs = 0
	_events.clear()
	_mix.shifted.connect(func(up: bool, _s: float) -> void:
		if up: _ups += 1
		else: _downs += 1)
	_mix.cranked.connect(func() -> void: _events.append("start"))
	_mix.stalled.connect(func() -> void: _events.append("stop"))


## Motor läuft schon (der Wagen rollt), 1 s eingeschwungen.
func _running(rpm: float, throttle: float, speed: float) -> void:
	for i in 120:
		_mix.update(DT, true, rpm, throttle, speed, _box)


## Fährt mit Vollgas durch die Gänge; packets: Drehzahl kommt nur 30-mal je Sekunde an wie im Netz.
func _full_throttle(seconds: float, packets: bool) -> int:
	var speed := 0.0
	var heard := Vector2(850.0, speed)
	var shifts := 0
	for i in int(seconds / DT):
		var before := _box.gear
		var torque := _box.step(DT, 1.0, 0.0, speed, speed / _box.wheel_radius)
		shifts += int(_box.gear != before)
		speed += (minf(torque * _box.ratio() * Gearbox.EFFICIENCY / _box.wheel_radius, 8000.0) / 1550.0 - speed * 0.1) * DT
		if not packets or i % 4 == 0:
			heard = Vector2(_box.rpm, speed)
		_mix.update(DT, true, heard.x, 1.0, heard.y, _box)
	return shifts


func test_leerlauf_schub_und_last_nutzen_eigene_schichten() -> void:
	var idle := EngineMix.gains(850.0, 0.0)
	assert_almost_eq(idle[0], 1.0, 0.001)
	for i in range(1, idle.size()):
		assert_almost_eq(idle[i], 0.0, 0.001, EngineMix.LAYERS[i][0])
	for rpm: float in [1500.0, 3000.0, 4900.0, 6000.0]:
		var pull := EngineMix.gains(rpm, 1.0)
		var push := EngineMix.gains(rpm, 0.0)
		for i in pull.size():
			if EngineMix.LAYERS[i][2] == EngineMix.Kind.COAST:
				assert_almost_eq(pull[i], 0.0, 0.001, "Last ohne Schub-Schicht")
			elif EngineMix.LAYERS[i][2] == EngineMix.Kind.LOAD:
				assert_almost_eq(push[i], 0.0, 0.001, "Schub ohne Last-Schicht")


func test_ueberblenden_ohne_spruenge_und_loecher() -> void:
	for load: float in [0.0, 0.5, 1.0]:
		var last := EngineMix.gains(700.0, load)
		for rpm in range(705, 6200, 5):
			var now := EngineMix.gains(rpm, load)
			var power := 0.0
			for i in now.size():
				assert_lt(absf(now[i] - last[i]), 0.03, "%s bei %d" % [EngineMix.LAYERS[i][0], rpm])
				power += now[i] * now[i]
			assert_between(power, 0.5, 1.1, "gleich laut bei %d U/min" % rpm)
			last = now


func test_jede_schicht_spielt_nahe_ihrer_drehzahl() -> void:
	for rpm in range(1000, 6100, 50):
		var g := EngineMix.gains(rpm, 1.0)
		for i in g.size():
			if g[i] > 0.5:
				assert_between(rpm / float(EngineMix.LAYERS[i][1]), 0.7, 1.45, "%s bei %d" % [EngineMix.LAYERS[i][0], rpm])


func test_zuendfrequenz_ist_drehzahl_durch_30() -> void:
	for rpm: float in [850.0, 2400.0, 6000.0]:
		var cycles := EngineMix.pitch(rpm) * EngineMix.RATE / EngineMix.CYCLE_FRAMES
		assert_almost_eq(cycles * 4.0, rpm / 30.0, 0.001, "vier Zündungen je Arbeitsspiel")


func test_last_kommt_aus_gas_und_drehzahlgefaelle() -> void:
	assert_almost_eq(EngineMix.load_of(1.0, 2000.0), 1.0, 0.001, "Vollgas")
	assert_almost_eq(EngineMix.load_of(1.0, -9000.0), 0.0, 0.001, "ausgekuppelt")
	assert_almost_eq(EngineMix.load_of(0.0, -1500.0), 0.0, 0.001, "Schub")
	assert_gt(EngineMix.load_of(0.0, 7000.0), 0.6, "Zwischengas")
	assert_gt(EngineMix.level_db(4500.0, 1.0), EngineMix.level_db(4500.0, 0.0) + 5.0, "Last ist lauter als Schub")


func test_fahrer_und_mitspieler_hoeren_jeden_gangwechsel_einmal() -> void:
	for packets: bool in [false, true]:
		before_each()
		var shifts := _full_throttle(14.0, packets)
		assert_gte(shifts, 3)
		assert_eq(_ups, shifts, "hoch, Netzpakete: %s" % packets)
		assert_eq(_downs, 0)


func test_beschleunigen_und_bremsen_ist_kein_gangwechsel() -> void:
	var speed := 8.0
	_running(_box.rpm_at(speed, 1), 1.0, speed)
	for i in 100:
		speed += 5.0 * DT
		_mix.update(DT, true, _box.rpm_at(speed, 1), 1.0, speed, _box)
	for i in 100:
		speed -= 9.0 * DT
		_mix.update(DT, true, _box.rpm_at(speed, 1), 0.0, speed, _box)
	assert_eq(_ups + _downs, 0)


func test_blockierende_raeder_beim_bremsen_sind_kein_gangwechsel() -> void:
	var speed := 14.0
	var rpm := _box.rpm_at(speed, 3)
	_running(rpm, 0.0, speed)
	for i in 100:
		speed -= 8.0 * DT
		rpm = lerpf(rpm, _box.rpm_at(speed, 3) * 0.84, 0.15)
		_mix.update(DT, true, rpm, 0.0, speed, _box)
	assert_eq(_ups + _downs, 0)


func test_begrenzer_setzt_im_takt_aus() -> void:
	_running(5950.0, 1.0, -16.0)
	var low := 1.0
	var high := 0.0
	for i in 60:
		_mix.update(DT, true, 5950.0, 1.0, -16.0, _box)
		low = minf(low, _mix.gain)
		high = maxf(high, _mix.gain)
	assert_lt(low, high * 0.85, "hörbar")
	assert_lt(high, 0.9, "leiser als Vollgas darunter")


func test_beim_gangwechsel_faellt_die_last() -> void:
	var speed := 9.0
	_running(_box.rpm_at(speed, 1), 1.0, speed)
	assert_gt(_mix.load, 0.95)
	var low := 1.0
	for i in 30:
		var u := smoothstep(0.0, 1.0, minf(i / 18.0, 1.0))
		_mix.update(DT, true, lerpf(_box.rpm_at(speed, 1), _box.rpm_at(speed, 2), u), 1.0, speed, _box)
		low = minf(low, _mix.load)
	assert_lt(low, 0.3, "Zugkraftpause ist hörbar")
	_running(_box.rpm_at(speed, 2), 1.0, speed)
	assert_gt(_mix.load, 0.95, "danach wieder Last")


func test_anlassen_laufen_abstellen() -> void:
	_mix.update(DT, true, 850.0, 0.0, 0.0, _box)
	assert_eq(_mix.phase, EngineMix.Phase.CRANK)
	for i in 240:
		_mix.update(DT, true, 850.0, 0.0, 0.0, _box)
	assert_eq(_mix.phase, EngineMix.Phase.RUN)
	assert_almost_eq(_mix.rpm, 850.0, 60.0)
	for i in 120:
		_mix.update(DT, false, 850.0, 0.0, 0.0, _box)
	assert_eq(_mix.phase, EngineMix.Phase.OFF)
	assert_eq(_mix.gain, 0.0)
	assert_eq(_events, ["start", "stop"] as Array[String])


func test_rollender_wagen_braucht_keinen_anlasser() -> void:
	_mix.update(DT, true, 2500.0, 0.3, 12.0, _box)
	assert_eq(_mix.phase, EngineMix.Phase.RUN)
	assert_eq(_events.size(), 0)


func test_schleifen_haben_ganze_arbeitsspiele_ohne_naht() -> void:
	var total := 0
	for layer: Array in EngineMix.LAYERS:
		var s := EngineSound.load_loop(layer[0])
		assert_not_null(s, layer[0])
		assert_eq(s.format, AudioStreamWAV.FORMAT_16_BITS, "%s unkomprimiert importiert" % layer[0])
		assert_eq(s.mix_rate, int(EngineMix.RATE), layer[0])
		assert_eq(s.loop_end % EngineMix.CYCLE_FRAMES, 0, "ganze Arbeitsspiele")
		assert_eq(s.loop_mode, AudioStreamWAV.LOOP_FORWARD)
		assert_gt(s.data.size() / 2, s.loop_end, "Werte hinter dem Ende für die Interpolation")
		for i in range(0, s.data.size() / 2 - s.loop_end):
			assert_eq(s.data.decode_s16((s.loop_end + i) * 2), s.data.decode_s16(i * 2), "%s nahtlos" % layer[0])
		var peak := 0
		for i in range(0, s.data.size(), 2):
			peak = maxi(peak, absi(s.data.decode_s16(i)))
		assert_lt(peak, 30000, "%s übersteuert nicht" % layer[0])
		total += s.data.size()
	assert_lt(total, 5_000_000, "unter 5 MB")
