extends GutTest
## Automatik und Drehzahl des Vans ohne Szene. _roll rechnet einen einfachen Wagen dazu
## (Masse, Fahrwiderstand, Steigung), der ohne Schlupf rollt.

const DT := 1.0 / 120.0
const MASS := 1550.0

var _box: Gearbox
var _speed := 0.0
var _log: Array[Dictionary] = []


func before_each() -> void:
	_box = Gearbox.new()
	_speed = 0.0
	_log.clear()


## seconds lang mit diesem Gas rollen. Jeder Schritt landet in _log.
func _roll(seconds: float, throttle: float, brake := 0.0, slope := 0.0) -> void:
	for i in int(seconds / DT):
		var omega := _speed / _box.wheel_radius
		var torque := _box.step(DT, throttle, brake, _speed, omega)
		if torque < 0.0:
			torque *= signf(omega * _box.ratio())
		var force := clampf(torque * _box.ratio() * Gearbox.EFFICIENCY / _box.wheel_radius, -8000.0, 8000.0)
		var acc := force / MASS - _speed * 0.1 - signf(_speed) * (0.15 + brake * 8.0) - 9.81 * slope
		_speed += acc * DT
		if brake > 0.0 and _speed < 0.0:
			_speed = 0.0
		_log.append({"gear": _box.gear, "rpm": _box.rpm, "torque": torque, "speed": _speed})


## Gangwechsel im Protokoll: [Index, alter Gang, neuer Gang, Drehzahl davor]
func _shifts(from := 0) -> Array:
	var out := []
	for i in range(maxi(from, 1), _log.size()):
		if _log[i].gear != _log[i - 1].gear:
			out.append([i, _log[i - 1].gear, _log[i].gear, _log[i - 1].rpm])
	return out


func test_vollgas_dreht_aus_aber_nicht_bis_zum_begrenzer() -> void:
	_roll(14.0, 1.0)
	var list := _shifts()
	assert_gte(list.size(), 3, "schaltet bis in den vierten Gang")
	for s: Array in list:
		assert_eq(s[2], int(s[1]) + 1, "immer einen Gang hoch")
		assert_between(float(s[3]), 5000.0, _box.redline - 400.0, "Gang %d kurz vor dem Begrenzer" % s[1])


func test_wenig_gas_schaltet_frueh() -> void:
	_roll(20.0, 0.3)
	var gentle := _shifts()
	assert_gt(gentle.size(), 0)
	assert_lt(float(gentle[0][3]), 3000.0, "mit wenig Gas früh")
	for w: float in [0.0, 0.2, 0.4, 0.6, 0.8]:
		assert_lt(_box.up_rpm(w), _box.up_rpm(w + 0.2), "mehr Gas, späterer Schaltpunkt")


func test_nach_dem_hochschalten_schaltet_nichts_gleich_zurueck() -> void:
	# Die Drehzahl im höheren Gang muss klar über dem Punkt zum Zurückschalten liegen
	for want: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
		for g in range(1, _box.ratios.size()):
			var after := _box.up_rpm(want) * _box.ratios[g] / _box.ratios[g - 1]
			assert_gt(after, _box.down_rpm(want) * 1.1, "Gang %d bei Wunsch %.2f" % [g, want])


func test_kein_pendeln_bei_gleichem_gas() -> void:
	for slope: float in [0.0, 0.08]:
		for throttle: float in [0.15, 0.3, 0.5, 0.7, 0.85, 1.0]:
			before_each()
			_roll(60.0, throttle, 0.0, slope)
			assert_lte(_shifts(int(30.0 / DT)).size(), 1, "Gas %.2f, Steigung %.2f" % [throttle, slope])


func test_hochschalten_nur_wenn_der_naechste_gang_zieht() -> void:
	_roll(40.0, 0.5)
	var top := 0.0
	for e in _log:
		top = maxf(top, e.speed)
	assert_gt(_speed, top * 0.97, "wird bei gleichem Gas nicht wieder langsamer")


func test_tippen_auf_w_laesst_den_gang_in_ruhe() -> void:
	_roll(6.0, 1.0)
	var from := _log.size()
	for i in 12:
		_roll(0.4, 0.0)
		_roll(0.5, 1.0)
	assert_lte(_shifts(from).size(), 1, "höchstens ein Wechsel in 11 s")


func test_gangwechsel_nimmt_die_kraft_weg_und_die_drehzahl_faellt() -> void:
	_roll(8.0, 1.0)
	var s: Array = _shifts()[0]
	var at: int = s[0]
	assert_eq(_log[at + 5].torque, 0.0, "ausgekuppelt")
	var after: float = _log[at + int(0.2 / DT)].rpm
	var step := _box.ratios[int(s[2]) - 1] / _box.ratios[int(s[1]) - 1]
	assert_almost_eq(after, float(s[3]) * step, float(s[3]) * 0.06, "Drehzahl passt zum neuen Gang")
	assert_gt(_log[at + int(0.4 / DT)].torque, 200.0, "danach zieht er wieder")
	# Die Kupplung fasst weich: kein Sprung im Drehmoment
	for i in range(at + 1, at + int(0.5 / DT)):
		assert_lt(absf(_log[i].torque - _log[i - 1].torque), 45.0)


func test_kickdown_mit_zwischengas() -> void:
	_roll(9.0, 1.0)
	_roll(5.0, 0.0)
	var before := _box.gear
	assert_gte(before, 4, "beim Ausrollen im großen Gang")
	var low := _box.rpm
	var from := _log.size()
	_roll(0.5, 1.0)
	var list := _shifts(from)
	assert_eq(list.size(), 1, "ein Wechsel")
	assert_lte(_box.gear, before - 2, "springt über Gänge")
	assert_gt(_box.rpm, low * 1.4, "Drehzahl schnellt hoch")
	assert_lt(_box.rpm, Gearbox.UP_FULL, "und bleibt unter dem Hochschaltpunkt")


func test_ausrollen_endet_im_ersten_gang() -> void:
	_roll(10.0, 1.0)
	_roll(60.0, 0.0)
	assert_eq(_box.gear, 1)
	assert_almost_eq(_box.rpm, _box.idle_rpm, 60.0, "Leerlauf")
	_roll(3.0, 0.0)
	assert_eq(_shifts(_log.size() - 300).size(), 0, "im Stand Ruhe")


func test_rueckwaerts_ohne_automatik_mit_begrenzer() -> void:
	_box.gear = -1
	assert_lt(_box.ratio(), 0.0)
	_roll(20.0, 1.0)
	assert_lt(_speed, -8.0, "fährt rückwärts")
	assert_eq(_box.gear, -1, "bleibt im Rückwärtsgang")
	for e in _log:
		assert_lte(float(e.rpm), _box.redline + 100.0)
	assert_eq(_box.gear_for(_box.rpm, _speed), -1)


func test_durchdrehende_raeder_schalten_nicht_hoch() -> void:
	for i in 240:
		_box.step(DT, 1.0, 0.0, 2.0, 60.0)
	assert_eq(_box.gear, 1)


func test_gang_laesst_sich_aus_der_drehzahl_ablesen() -> void:
	for g in range(1, _box.ratios.size() + 1):
		var speed := 3000.0 / _box.rpm_at(1.0, g)
		assert_eq(_box.gear_for(3000.0, speed), g)
	assert_eq(_box.gear_for(4000.0, 0.5), 0, "im Stand nicht")
	assert_eq(_box.gear_for(5800.0, 4.0), 0, "Räder drehen durch")


func test_gaspedal() -> void:
	var p := 0.0
	var steps := 0
	while p < 1.0:
		p = Gearbox.pedal(p, 1.0, false, DT)
		steps += 1
	assert_between(steps * DT, 0.1, 0.3, "W baut das Gas sanft auf")
	assert_lt(Gearbox.pedal(1.0, 0.0, false, 0.05), 0.6, "loslassen geht schneller")
	assert_eq(Gearbox.pedal(1.0, 0.0, true, DT), 0.0, "beim Bremsen sofort weg")
