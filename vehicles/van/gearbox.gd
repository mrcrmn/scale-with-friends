class_name Gearbox
extends RefCounted
## Motor und Automatikgetriebe des Vans ohne Szene: Drehzahl, Kupplung, Schaltpunkte und der Ablauf
## eines Gangwechsels. Der Van gibt Gas, Geschwindigkeit und Raddrehzahl hinein und bekommt das
## Drehmoment an der Kurbelwelle zurück. Gang -1 = Rückwärts, 1..n vorwärts.
##
## Gangwechsel: Zugkraft weg, die Drehzahl läuft auf den neuen Gang (hoch: fällt ab, zurück:
## Zwischengas), dann fasst die Kupplung weich. Wie hoch ausgedreht wird, bestimmt der Fahrerwunsch
## (demand): Er folgt dem Gas sofort nach oben, nach unten erst nach einer Weile. So schaltet die
## Automatik beim Tippen auf W nicht hin und her.

const RPM := 60.0 / TAU          ## rad/s → U/min
## Hochschalten (U/min) bei wenig Gas und bei Vollgas, dazwischen nach demand ^ UP_CURVE
const UP_LOW := 2400.0
const UP_FULL := 5200.0
const UP_CURVE := 1.5
const UP_MAX := 5650.0           ## am Berg oder im Sand, wenn der nächste Gang zu schwach wäre
## Zurückschalten, wenn der Motor im Gang darunter fällt (ohne Gas, bei Vollgas)
const DOWN_LOW := 1250.0
const DOWN_FULL := 2300.0
## Ab diesem Pedalweg Kickdown: der kleinste Gang, der darunter bleibt
const KICK_PEDAL := 0.9
const KICK_BELOW := 2900.0
const KICK_RPM := 4100.0
const SLIP := 1.3                ## mehr Raddrehzahl als das 1,3-Fache des Tempos: Räder drehen durch
const DWELL := 0.7               ## s zwischen zwei Gangwechseln
const HOLD_LIFT := 0.9           ## s nach dem Gaswegnehmen: Gang halten
const DEMAND_FALL := 0.6         ## danach sinkt der Fahrerwunsch (1/s)
const DEMAND_RISE := 5.0
const ENGAGE := 0.12             ## s, bis die Kupplung wieder ganz fasst
const LIMIT_BACK := 130.0        ## Begrenzer: so weit muss die Drehzahl fallen, bis er wieder zündet
const ENGINE_BRAKE := 45.0
const EFFICIENCY := 0.9          ## so viel kommt vom Motor an der Achse an
## Gaspedal: Weg je Sekunde nach unten treten bzw. loslassen
const PEDAL_DOWN := 7.0
const PEDAL_UP := 9.0

var ratios := PackedFloat32Array([4.7, 3.0, 1.95, 1.5, 1.2])
var reverse_ratio := 3.3
var final_drive := 4.1
var idle_rpm := 850.0
var redline := 6000.0
var peak_torque := 305.0
var shift_time := 0.14           ## s ohne Zugkraft bei Vollgas; mit wenig Gas gemütlicher
var wheel_radius := 0.36
var mass := 1550.0

var gear := 1:
	set(value):
		if value == gear:
			return
		gear = value
		_begin(0.12)             # Wahlhebel (vor, zurück): kurz auskuppeln
var rpm := 850.0
var demand := 0.0                ## Fahrerwunsch 0..1
var limited := false             ## Begrenzer greift gerade
var clutch := 1.0                ## 0 offen, 1 zu

var _open := 0.0                 # Restzeit mit offener Kupplung
var _open_total := 1.0
var _rpm_from := 850.0
var _since := 99.0               # s seit dem letzten Gangwechsel
var _since_lift := 99.0
var _seen := 1                   # Mitspieler: zuletzt abgelesener Gang und seit wann
var _seen_for := 0.0
var _pedal := 0.0
var _pressing := false
var _speed := 0.0
var _accel := 0.0                # m/s², geglättet


## Übersetzung Motor zu Rad (rückwärts negativ).
func ratio(g := gear) -> float:
	return (-reverse_ratio if g < 0 else ratios[clampi(g, 1, ratios.size()) - 1]) * final_drive


## Drehzahl bei geschlossener Kupplung und dieser Fahrgeschwindigkeit (m/s).
func rpm_at(speed: float, g := gear) -> float:
	return absf(speed / wheel_radius * ratio(g)) * RPM


## Der Gang, der zu Drehzahl und Geschwindigkeit passt; 0 = keiner (Kupplung schleift, Räder drehen
## durch). Damit erkennen Mitspieler den Gang, ohne dass er übers Netz geht.
func gear_for(engine_rpm: float, speed: float, tolerance := 0.07) -> int:
	if absf(speed) < 2.0:
		return 0
	if speed < 0.0:
		return -1 if absf(engine_rpm / rpm_at(speed, -1) - 1.0) < tolerance else 0
	var best := 0
	var off := tolerance
	for g in range(1, ratios.size() + 1):
		var d := absf(engine_rpm / rpm_at(speed, g) - 1.0)
		if d < off:
			off = d
			best = g
	return best


## Mitspieler: Der Van wird nicht hier simuliert, nur die Drehzahl kommt an. Gang daraus ablesen.
## Er muss einen Augenblick passen, denn beim Wechsel läuft die Drehzahl an anderen Gängen vorbei.
func follow(dt: float, speed: float) -> void:
	var g := gear_for(rpm, speed) if absf(speed) > 0.8 else 1
	if g != _seen:
		_seen = g
		_seen_for = 0.0
	_seen_for += dt
	if g != 0 and _seen_for > 0.08:
		gear = g


func up_rpm(want: float) -> float:
	return lerpf(UP_LOW, UP_FULL, pow(want, UP_CURVE))


func down_rpm(want: float) -> float:
	return lerpf(DOWN_LOW, DOWN_FULL, pow(want, UP_CURVE))


## Gaspedal: W springt von 0 auf 1, der Fuß nicht. Beim Bremsen ist das Gas sofort weg.
static func pedal(now: float, target: float, braking: bool, dt: float) -> float:
	if braking and target < 0.1:
		return 0.0
	return move_toward(now, target, (PEDAL_DOWN if target > now else PEDAL_UP) * dt)


## Ein Zeitschritt. speed: m/s vorwärts, wheel_omega: mittlere Drehung der Antriebsräder (rad/s).
## Rückgabe: Drehmoment an der Kurbelwelle in Nm, negativ = Motorbremse.
func step(dt: float, throttle: float, brake: float, speed: float, wheel_omega: float, burnout := false) -> float:
	_since += dt
	_accel = lerpf(_accel, (speed - _speed) / dt, 1.0 - exp(-dt * 8.0))
	_speed = speed
	_want(dt, throttle, brake)
	_auto(throttle, brake, speed, wheel_omega)
	var wheel_rpm := absf(wheel_omega * ratio()) * RPM
	if _open > 0.0:
		_open = maxf(_open - dt, 0.0)
		clutch = 0.0
		limited = false
		# Hochschalten: Drehzahl fällt auf den neuen Gang. Zurück: Zwischengas bringt sie hinauf.
		var goal := _launch_rpm(rpm_at(speed), throttle) if absi(gear) == 1 else maxf(rpm_at(speed), idle_rpm)
		rpm = lerpf(_rpm_from, goal, smoothstep(0.0, 1.0, 1.0 - _open / _open_total))
		return 0.0
	clutch = minf(clutch + dt / ENGAGE, 1.0)
	var target := maxf(wheel_rpm, idle_rpm)
	if burnout:
		target = lerpf(idle_rpm, 3600.0, throttle)
	elif absi(gear) == 1:
		target = _launch_rpm(wheel_rpm, throttle)
	rpm += (target - rpm) * (1.0 - exp(-dt * (25.0 if target == wheel_rpm else 11.0)))
	rpm = minf(rpm, redline + 100.0)
	return _torque(target, wheel_rpm, throttle) * smoothstep(0.0, 1.0, clutch)


func _torque(engine_rpm: float, wheel_rpm: float, throttle: float) -> float:
	if limited:
		limited = wheel_rpm > redline - LIMIT_BACK
	else:
		limited = wheel_rpm > redline
	if throttle > 0.01:
		return 0.0 if limited else torque_curve(engine_rpm) * throttle
	if wheel_rpm > idle_rpm:
		return -ENGINE_BRAKE * (wheel_rpm / redline)
	return 0.0


func torque_curve(r: float) -> float:
	var t := clampf((r - 1000.0) / (redline - 1000.0), 0.0, 1.0)
	return peak_torque * (0.68 + 0.32 * sin(t * PI * 0.95))


## Anfahren: Die Kupplung schleift wie ein Wandler, die Drehzahl steigt dabei schon mit.
func _launch_rpm(wheel_rpm: float, throttle: float) -> float:
	var stall := lerpf(idle_rpm, 2200.0, throttle)
	var lock := lerpf(1000.0, 3000.0, throttle)
	return maxf(wheel_rpm, lerpf(stall, lock, clampf(wheel_rpm / lock, 0.0, 1.0)))


func _want(dt: float, throttle: float, brake: float) -> void:
	_pressing = throttle > _pedal + 0.0001
	_pedal = throttle
	if throttle >= demand:
		demand = move_toward(demand, throttle, DEMAND_RISE * dt)
		_since_lift = 0.0
		return
	_since_lift += dt
	if brake > 0.1 or _since_lift > HOLD_LIFT:
		demand = move_toward(demand, throttle, DEMAND_FALL * dt * (3.0 if brake > 0.1 else 1.0))


## Schaltet nach Fahrgeschwindigkeit, nicht nach durchdrehenden Rädern. Der normale Schlupf beim
## Beschleunigen (bis SLIP) zählt beim Hochschalten mit, sonst käme der Begrenzer zuerst.
func _auto(throttle: float, brake: float, speed: float, wheel_omega: float) -> void:
	if gear < 1 or _open > 0.0:
		return
	if gear > 1 and speed < 0.8:
		gear = 1
		return
	var road := rpm_at(maxf(speed, 0.0))
	if gear < ratios.size() and brake < 0.1:
		var spun := absf(wheel_omega * ratio()) * RPM
		if spun < road or spun > road * SLIP:
			spun = road
		var ready := _since > DWELL and next_gear_pulls(throttle, speed)
		if spun > UP_MAX or (lerpf(road, spun, 0.7) > up_rpm(demand) and ready):
			shift_to(gear + 1)
			return
	if gear > 1 and _since > DWELL * (0.5 if brake > 0.1 else 1.0):
		var kick := throttle > KICK_PEDAL and road < KICK_BELOW
		# Solange der Fuß noch tritt, abwarten: Vielleicht wird es ein Kickdown über zwei Gänge
		if not kick and (_pressing or road > down_rpm(demand)):
			return
		var top := KICK_RPM if kick else minf(down_rpm(demand) * 1.85, up_rpm(demand) * 0.85)
		var g := gear
		while g > 1 and rpm_at(speed, g - 1) < top:
			g -= 1
		if g < gear:
			shift_to(g)


## Hält der nächste Gang bei diesem Gas das Tempo? Sonst würde der Wagen nach dem Hochschalten
## langsamer und schaltete gleich wieder zurück.
func next_gear_pulls(throttle: float, speed: float) -> bool:
	if throttle < 0.1:
		return true
	var lost := (_pull(gear, speed) - _pull(gear + 1, speed)) * throttle / mass
	return _accel - lost > -0.05


## Zugkraft an den Rädern (N) bei Vollgas in diesem Gang.
func _pull(g: int, speed: float) -> float:
	return torque_curve(rpm_at(speed, g)) * absf(ratio(g)) * EFFICIENCY / wheel_radius


## Gangwechsel beginnen. Mit wenig Gas dauert er etwas länger und ist dafür sanfter.
func shift_to(g: int) -> void:
	var down := g < gear
	gear = g
	_begin(shift_time * lerpf(1.5, 1.0, demand) * (0.85 if down else 1.0))


func _begin(time: float) -> void:
	_rpm_from = rpm
	_open = time
	_open_total = time
	_since = 0.0
	clutch = 0.0
