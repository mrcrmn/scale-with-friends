class_name EngineMix
extends RefCounted
## Mischung des Motorklangs ohne Szene: aus Drehzahl, Gas und Geschwindigkeit werden die Lautstärken
## der Schichten, die Abspielrate und die Einzelgeräusche (Anlasser, Gangwechsel, Nachzünder).
## Fahrer und Mitspieler gehen denselben Weg: Gangwechsel, Zwischengas und Begrenzer liest update()
## nur aus dem Verlauf der Drehzahl, denn mehr kommt übers Netz nicht an.
##
## Die Schleifen sind echte Aufnahmen (tools/cut_engine_sound.py) und haben alle CYCLE_FRAMES Werte je Arbeitsspiel. Sie
## laufen mit derselben Rate und bleiben deshalb beim Überblenden genau im Takt.

enum Kind { IDLE, LOAD, COAST }
enum Phase { OFF, CRANK, RUN, DYING }

const CYCLE_FRAMES := 3072
const RATE := 44100.0
## Datei, Drehzahl der Aufnahme, Art. Reihenfolge = Reihenfolge der Lautstärken in gains().
const LAYERS := [
	["idle", 850.0, Kind.IDLE],
	["load_1300", 1300.0, Kind.LOAD], ["load_1900", 1900.0, Kind.LOAD], ["load_2700", 2700.0, Kind.LOAD],
	["load_3700", 3700.0, Kind.LOAD], ["load_4900", 4900.0, Kind.LOAD], ["load_6200", 6200.0, Kind.LOAD],
	["coast_1300", 1300.0, Kind.COAST], ["coast_1900", 1900.0, Kind.COAST], ["coast_2700", 2700.0, Kind.COAST],
	["coast_3700", 3700.0, Kind.COAST], ["coast_4900", 4900.0, Kind.COAST], ["coast_6200", 6200.0, Kind.COAST],
]
const STEPS: Array[float] = [850.0, 1300.0, 1900.0, 2700.0, 3700.0, 4900.0, 6200.0]

const CRANK_TIME := 0.72         ## Anlasser, dann springt der Motor an
const CRANK_SHORT := 0.3         ## wer sofort Gas gibt, wartet nicht so lange
const DIE_TIME := 0.42
const WINDOW := 0.05             ## s, über die die Steigung der Drehzahl gemessen wird
const TRAIL := 0.2               ## s, in denen ein Gangwechsel zu erkennen sein muss
const LIMIT_HZ := 12.0

## Einzelgeräusche, strength 0..1
signal shifted(up: bool, strength: float)
signal popped(strength: float)
signal cranked
signal stalled

var phase := Phase.OFF
var rpm := 0.0                   ## hörbare Drehzahl, geglättet
var load := 0.0                  ## hörbare Last 0..1
var gain := 0.0                  ## Gesamtlautstärke (linear)

var _t := 0.0                    # s in der jetzigen Phase
var _clock := 0.0
var _trail: Array[Vector3] = []  # letzte Werte: Zeit, Drehzahl, Geschwindigkeit
var _smooth := 0.0               # Drehzahl ohne die Stufen der Netzpakete (30 je Sekunde)
var _quiet_until := 0.0          # Sperre nach einem erkannten Gangwechsel
var _gas := 0.0                  # Gas, das bis eben noch anlag (für die Nachzünder)
var _pull := 0.0                 # Last und Lautstärke geglättet, noch ohne Begrenzer
var _loud := 0.0
var _limit := 0.0
var _rng := RandomNumberGenerator.new()


## Lautstärke jeder Schicht (linear, Reihenfolge LAYERS). Zwischen zwei Drehzahlen und zwischen
## Schub und Last wird weich übergeblendet; die Summe bleibt dabei gleich laut.
static func gains(at_rpm: float, at_load: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(LAYERS.size())
	var i := 0
	while i < STEPS.size() - 2 and at_rpm > STEPS[i + 1]:
		i += 1
	# logarithmisch zwischen den Aufnahmen, das passt zum Gehör
	var w := clampf(log(maxf(at_rpm, 1.0) / STEPS[i]) / log(STEPS[i + 1] / STEPS[i]), 0.0, 1.0)
	w = smoothstep(0.0, 1.0, w)
	var pull := blend(clampf(at_load, 0.0, 1.0))
	var push := blend(1.0 - clampf(at_load, 0.0, 1.0))
	for side: Array in [[i, blend(1.0 - w)], [i + 1, blend(w)]]:
		var step: int = side[0]
		if step == 0:
			out[0] += side[1]
		else:
			out[step] += side[1] * pull
			out[step + STEPS.size() - 1] += side[1] * push
	return out


## Überblendkurve zwischen „gleiche Summe“ (Töne im Takt) und „gleiche Leistung“ (Rauschen).
static func blend(w: float) -> float:
	return pow(w, 0.72)


## Abspielrate aller Schleifen bei dieser Drehzahl.
static func pitch(at_rpm: float) -> float:
	return maxf(at_rpm, 60.0) / 120.0 * CYCLE_FRAMES / RATE


## Lautstärke in dB: Leerlauf leise, Schub zurückhaltend, unter Last mit der Drehzahl kräftiger.
static func level_db(at_rpm: float, at_load: float) -> float:
	var r := clampf((at_rpm - 850.0) / 4400.0, 0.0, 1.0)
	return lerpf(lerpf(-9.0, -7.0, r), lerpf(-5.0, 0.0, sqrt(r)), sqrt(clampf(at_load, 0.0, 1.0)))


## Last aus Gas und Drehzahlgefälle (U/min je Sekunde): Fällt die Drehzahl schneller, als der Wagen
## bremsen kann, ist ausgekuppelt; schnellt sie hoch, ist es Zwischengas.
static func load_of(throttle: float, slope: float) -> float:
	var held := throttle * (1.0 - smoothstep(2600.0, 5200.0, -slope))
	return maxf(held, 0.75 * smoothstep(3000.0, 6500.0, slope))


## Ein Zeitschritt: running = Motor an, box kennt die Übersetzungen.
func update(dt: float, running: bool, engine_rpm: float, throttle: float, speed: float, box: Gearbox) -> void:
	_t += dt
	_clock += dt
	match phase:
		Phase.OFF:
			if running:
				_trail.clear()
				_pull = 0.0
				_loud = 0.0
				# Rollt der Wagen schon (Intro, Fahrerwechsel), läuft der Motor längst
				_enter(Phase.CRANK if absf(speed) < 2.0 else Phase.RUN)
				rpm = engine_rpm
				_smooth = engine_rpm
				load = 0.0
				gain = 0.0
				if phase == Phase.CRANK:
					cranked.emit()
			return
		Phase.CRANK:
			if not running:
				_enter(Phase.OFF)
			elif _t > (CRANK_SHORT if throttle > 0.2 else CRANK_TIME):
				_enter(Phase.RUN)
				rpm = 520.0
			return
		Phase.DYING:
			rpm = lerpf(rpm, 180.0, 1.0 - exp(-dt * 5.0))
			load = move_toward(load, 0.0, dt * 8.0)
			gain = _loud * maxf(1.0 - _t / DIE_TIME, 0.0)
			if running:
				_enter(Phase.RUN)
			elif _t > DIE_TIME:
				_enter(Phase.OFF)
			return
	if not running:
		_enter(Phase.DYING)
		stalled.emit()
		return
	# Angesprungen: kurz hochdrehen, dann Leerlauf
	var flare := 620.0 * exp(-maxf(_t - 0.12, 0.0) * 5.0) if _t < 1.5 else 0.0
	var target := maxf(engine_rpm, 850.0 + flare) + _wobble(engine_rpm, throttle)
	rpm += (target - rpm) * (1.0 - exp(-dt * 30.0))
	_track(dt, engine_rpm, speed)
	_find_shift(box)
	var want := load_of(throttle, _slope())
	_pull += (want - _pull) * (1.0 - exp(-dt * (28.0 if want > _pull else 20.0)))
	_loud += (db_to_linear(level_db(rpm, _pull)) - _loud) * (1.0 - exp(-dt * 22.0))
	# Begrenzer: Die Zündung setzt im Takt aus, das Ganze etwas leiser, damit es nicht nervt
	_limit = move_toward(_limit, 1.0 if engine_rpm > box.redline - 200.0 and throttle > 0.4 else 0.0, dt * 8.0)
	var cut := _limit * smoothstep(-0.5, 0.5, sin(_clock * TAU * LIMIT_HZ))
	load = _pull * (1.0 - 0.75 * cut)
	gain = _loud * db_to_linear(-2.5 * _limit - 2.5 * cut)
	_pops(dt, throttle, engine_rpm)


func _enter(next: Phase) -> void:
	phase = next
	_t = 0.0


## Leichter Unrundlauf im Leerlauf; beim Fahren bleibt ein Rest, damit kein Ton stehen bleibt.
func _wobble(engine_rpm: float, throttle: float) -> float:
	var idle := (1.0 - smoothstep(900.0, 1200.0, engine_rpm)) * (1.0 - clampf(throttle * 4.0, 0.0, 1.0))
	var shake := 13.0 * sin(_clock * 5.3) + 8.0 * sin(_clock * 12.7 + 1.0) + 6.0 * sin(_clock * 21.1)
	return shake * lerpf(0.4, 1.0, idle)


## Drehzahl und Geschwindigkeit der letzten TRAIL Sekunden merken.
func _track(dt: float, engine_rpm: float, speed: float) -> void:
	_smooth += (engine_rpm - _smooth) * (1.0 - exp(-dt * 40.0))
	_trail.append(Vector3(_clock, _smooth, speed))
	while _trail.size() > 2 and _clock - _trail[1].x >= TRAIL:
		_trail.pop_front()


## Steigung der Drehzahl (U/min je Sekunde) über die letzten WINDOW Sekunden.
func _slope() -> float:
	var from := _trail[0]
	for p in _trail:
		if _clock - p.x < WINDOW:
			break
		from = p
	var span := _clock - from.x
	return (_smooth - from.y) / span if span > WINDOW * 0.5 else 0.0


## Gangwechsel: Der Motor hing fest an einem Gang, und die Drehzahl springt fast bis zum nächsten,
## während die Geschwindigkeit bleibt. Schlupf beim Bremsen und Anfahren reicht dafür nicht.
func _find_shift(box: Gearbox) -> void:
	var first := _trail[0]
	var now := _trail[-1]
	if _clock < _quiet_until or absf(now.z) < 2.5 or absf(now.z - first.z) > absf(now.z) * 0.06:
		return
	var before := box.gear_for(first.y, first.z)
	if before < 1:
		return
	var change := now.y / first.y
	var up := before < box.ratios.size() and change < lerpf(1.0, box.ratios[before] / box.ratios[before - 1], 0.75)
	var down := before > 1 and change > lerpf(1.0, box.ratios[before - 2] / box.ratios[before - 1], 0.6)
	if up or down:
		_quiet_until = _clock + 0.4
		shifted.emit(up, clampf(absf(now.y - first.y) / 1200.0, 0.3, 1.0))


## Leises Bollern: nach dem Gaswegnehmen zündet im Auspuff ab und zu etwas nach.
func _pops(dt: float, throttle: float, engine_rpm: float) -> void:
	_gas = maxf(_gas - dt * 0.55, throttle)
	if throttle > 0.05 or engine_rpm < 1900.0 or _gas < 0.1:
		return
	var rate := 9.0 * _gas * smoothstep(1900.0, 4200.0, engine_rpm)
	if _rng.randf() < rate * dt:
		popped.emit(_rng.randf_range(0.4, 1.0) * clampf(_gas * 1.3, 0.0, 1.0))
