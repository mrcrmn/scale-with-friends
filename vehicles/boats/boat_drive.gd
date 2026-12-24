class_name BoatDrive
extends RefCounted
## Antrieb und Steuerung eines Boots, ohne Nodes: Hebel, Getriebe mit Leerlauf dazwischen, Drehzahl, Schub der
## Schraube und Ruder. Außenborder schwenken den Schub, das Arbeitsboot hat ein Ruder im Schraubenstrahl
## (rückwärts trifft er es nicht, deshalb folgt es dort kaum), beim Tretboot kommt der Schub von den Beinen.

const RHO := 1000.0
const SHIFT := 0.4                ## s im Leerlauf zwischen vor und zurück
const HAND := 0.5                 ## so viel Ruder gibt die ruhige Hand höchstens
const HAND_AFTER := 0.8           ## s nach dem Lenken, bis sie ganz zupackt: Das Boot dreht erst aus

var tune: BoatTuning
var lever := 0.0                  ## Fahrhebel −1 bis 1, folgt der Eingabe
var gear := 0                     ## −1, 0, 1
var spin := 0.0                   ## Drehzahl der Schraube, 0–1 (über 1, wenn sie Luft zieht)
var rpm := 0.0
var steer := 0.0                  ## 1 = ganz nach links
var angle := 0.0                  ## Einschlag (rad)
var bite := 1.0                   ## wie gut die Schraube im Wasser greift, 0 = Luft
var push := 0.0                   ## Schub (N)
var running := false
var crank := 0.0                  ## Kurbelwinkel der Pedale (rad)
var clunk := false                ## in diesem Schritt wurde geschaltet

# --- Ergebnis von step()
var force := Vector3.ZERO         ## N, im Boot
var at := Vector3.ZERO            ## Angriffspunkt, im Boot

var _shift := 0.0
var _course := 0.0                ## rad neben dem Kurs, auf dem das Ruder losgelassen wurde
var _hand := 1.0


func _init(tuning: BoatTuning) -> void:
	tune = tuning


## Wer allein im Schlauchboot sitzt, sitzt schief, und der Schub dreht das Boot zur Seite. Echte Bootsfahrer
## halten dagegen, ohne es zu merken; das tut diese Hand, solange niemand lenkt. Rückgabe: das Ruder.
func steady(dt: float, helm: float, turn: float, pace: float) -> float:
	if absf(helm) > 0.05:
		_course = 0.0
		_hand = 0.0
		return helm
	if absf(pace) < 0.4:
		_course = 0.0
		return helm
	_hand = minf(_hand + dt / HAND_AFTER, 1.0)
	_course = clampf(_course + turn * dt * _hand, -0.6, 0.6)
	return clampf(-(turn * 1.0 + _course * 2.0) * signf(pace), -HAND, HAND) * _hand


## gas −1 bis 1, helm 1 = links, u: Fahrt voraus, w: Rutschen nach rechts an der Schraube (m/s),
## deep: Wasser über der Schraubenachse (m), legs: wie viele treten (nur Tretboot).
func step(dt: float, gas: float, helm: float, u: float, w: float, deep: float, legs := 1.0, analog := false) -> void:
	var t := tune
	_turn(dt, helm, u, analog)
	bite = smoothstep(-t.prop_radius * 0.6, t.prop_radius * 1.3, deep)
	clunk = false
	if t.kind == BoatTuning.Kind.PEDAL:
		_pedal(dt, gas, u, legs)
	else:
		_engine(dt, gas, u)
	at = t.prop
	var side := 0.0
	if t.kind == BoatTuning.Kind.OUTBOARD:
		force = Vector3(sin(angle) * push, 0, -cos(angle) * push)
		side = _blade(u, w, 0.0)
	else:
		force = Vector3(0, 0, -push)
		side = _blade(u, w, sqrt(maxf(push, 0.0) / (RHO * PI * t.prop_radius * t.prop_radius)) * t.wash)
	if push < 0.0:
		force.x += push * t.walk              # Radeffekt: das Heck zieht nach links
	force.x += side * clampf(bite * 1.5, 0.0, 1.0)


## Ruderblatt oder Schaft: Querkraft (N, nach rechts) aus Anströmung und Winkel.
func _blade(u: float, w: float, jet: float) -> float:
	var flow := u + jet
	var pace := absf(flow)
	if pace < 0.05:
		return 0.0
	var lean := angle * signf(flow) - atan2(w, pace)
	var lift := sin(2.0 * clampf(lean, -1.2, 1.2)) * 1.5
	return 0.5 * RHO * tune.fin * lift * flow * flow


func _turn(dt: float, helm: float, u: float, analog: bool) -> void:
	var t := tune
	var rate := t.steer_rate * (2.0 if analog else 1.0) * (1.4 if absf(helm) < absf(steer) else 1.0)
	steer = move_toward(steer, clampf(helm, -1.0, 1.0), rate * dt)
	var quick := smoothstep(0.25, 1.0, absf(u) / t.top())
	angle = steer * lerpf(t.steer_max, t.steer_quick, quick)


func _engine(dt: float, gas: float, u: float) -> void:
	var t := tune
	if not running:
		gas = 0.0
	lever = move_toward(lever, gas, dt * 3.0)
	var want := 0 if absf(lever) < 0.06 else (1 if lever > 0.0 else -1)
	_shift = maxf(_shift - dt, 0.0)
	if want != gear and _shift <= 0.0:
		if gear != 0 and want != 0:
			gear = 0
			_shift = SHIFT
		else:
			gear = want
		clunk = true
	var open := absf(lever) if gear != 0 and want == gear else 0.0
	var goal := open if gear >= 0 else open * 0.62
	# Unter Last kommt der Motor träge auf Touren, zieht die Schraube Luft, dreht er sofort hoch
	var load := bite if gear != 0 else 0.0
	goal *= lerpf(1.32, 1.0, load)
	var time := lerpf(0.12, t.spool, load) if goal > spin else t.spool * 0.7
	spin += (goal - spin) * (1.0 - exp(-dt / time))
	rpm = (t.idle_rpm + (t.max_rpm - t.idle_rpm) * spin) if running else maxf(rpm - dt * 2600.0, 0.0)
	push = _thrust(spin, u) * float(gear)


func _thrust(n: float, u: float) -> float:
	var t := tune
	if n < 0.02 or gear == 0:
		return 0.0
	var slip := clampf(u * float(gear) / (n * t.pitch_speed), -0.4, 1.6)
	var share := 1.0 - (pow(slip, 1.5) if slip > 0.0 else 0.0)
	return t.thrust * n * n * maxf(share, -0.25) * bite * (t.reverse if gear < 0 else 1.0)


func _pedal(dt: float, gas: float, u: float, legs: float) -> void:
	var t := tune
	lever = move_toward(lever, gas, dt * 2.2)
	gear = 0 if absf(lever) < 0.05 else (1 if lever > 0.0 else -1)
	spin += (absf(lever) - spin) * (1.0 - exp(-dt / t.spool))
	crank = fposmod(crank + dt * TAU * 1.05 * spin * signf(lever if lever != 0.0 else 1.0), TAU)
	rpm = spin * t.max_rpm
	# Zwei Tritte je Umdrehung: das Boot ruckt im Takt
	var beat := 1.0 + 0.3 * sin(crank * 2.0)
	var n := maxf(spin, 0.02)
	var slip := clampf(u * signf(lever if lever != 0.0 else 1.0) / (n * t.pitch_speed), -0.5, 1.5)
	push = t.thrust * legs * n * n * maxf(1.0 - slip, -0.3) * beat * bite * float(gear) * (t.reverse if gear < 0 else 1.0)
	running = true
