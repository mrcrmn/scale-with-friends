class_name GasBoost
extends RefCounted
## Lachgas-Wirkung ohne Szene: Maske ansetzen, aufblasen, wirken, Luft ablassen.
## Der eigene Blob startet sie mit start(); Mitspieler bekommen nur die Phase aus dem Netz
## (follow) und blasen sich daraus genauso weich auf.

enum Phase { OFF, INHALE, ACTIVE, DEFLATE }

const INHALE_TIME := 1.5
const SWELL_AT := 0.7          ## s nach dem Ansetzen: ab hier bläht er sich auf
const SWELL_TIME := 0.6
const DEFLATE_TIME := 1.1
const WARN_TIME := 5.0         ## s vor dem Ende: Anzeige blinkt
const REFILL_BELOW := 0.5      ## neuer Zug erst, wenn höchstens so viel übrig ist
const INHALE_SPEED := 0.55     ## beim Inhalieren geht er langsamer
const SPEED := 2.0
const STRENGTH := 3.0

var phase := Phase.OFF
var level := 0.0               ## 0 normal bis 1 prall gefüllt
var left := 0.0                ## s Wirkung übrig (nur beim eigenen Blob genau)
var seconds := 30.0
var speed_factor := SPEED
var strength_factor := STRENGTH
var _t := 0.0
var _refill := false           ## neuer Zug, während der alte noch wirkt: bleibt prall
var _remote := false


## Maske ansetzen. false, wenn er schon inhaliert oder noch voll genug ist.
func start(duration := 30.0, speed_x := SPEED, strength_x := STRENGTH) -> bool:
	if not can_start():
		return false
	seconds = duration
	speed_factor = speed_x
	strength_factor = strength_x
	_enter(Phase.INHALE)
	return true


func can_start() -> bool:
	match phase:
		Phase.INHALE:
			return false
		Phase.ACTIVE:
			return left <= seconds * REFILL_BELOW
	return true


## Beim Ansetzen unterbrochen (umgefallen, Flasche weg). Was noch wirkt, wirkt weiter.
func cancel() -> void:
	if phase == Phase.INHALE:
		_enter(Phase.ACTIVE if left > 0.0 else (Phase.DEFLATE if level > 0.0 else Phase.OFF))


## Ein Schritt. Gibt true zurück, wenn der Zug gerade zu Ende eingeatmet ist.
func step(dt: float) -> bool:
	_t += dt
	var filled := false
	if phase == Phase.INHALE:
		left = maxf(left - dt, 0.0)
		if _t >= INHALE_TIME and not _remote:
			left = seconds
			filled = true
			_enter(Phase.ACTIVE)
	elif phase == Phase.ACTIVE and not _remote:
		left = maxf(left - dt, 0.0)
		if left <= 0.0:
			_enter(Phase.DEFLATE)
	var full := phase == Phase.ACTIVE or phase == Phase.INHALE and (_t >= SWELL_AT or _refill)
	level = move_toward(level, 1.0 if full else 0.0, dt / (SWELL_TIME if full else DEFLATE_TIME))
	if phase == Phase.DEFLATE and level <= 0.0:
		_enter(Phase.OFF)
	return filled


## Mitspieler: Phase aus dem Netz übernehmen. Die Zeit zählt nur bei ihm selbst.
func follow(p: int) -> void:
	_remote = true
	p = clampi(p, Phase.OFF, Phase.DEFLATE)
	if p == Phase.OFF and level > 0.0:
		p = Phase.DEFLATE   # Paket verpasst: trotzdem weich schrumpfen
	if p != phase:
		_enter(p as Phase)


func speed() -> float:
	return lerpf(1.0, speed_factor, level) * (INHALE_SPEED if phase == Phase.INHALE else 1.0)


func strength() -> float:
	return lerpf(1.0, strength_factor, level)


## So viele zusätzliche Blobs ersetzt seine Kraft (Server einschieben).
func extra_hands() -> int:
	return maxi(roundi(strength() - 1.0), 0)


func inhaling() -> bool:
	return phase == Phase.INHALE


func active() -> bool:
	return phase == Phase.ACTIVE


## Anteil der Wirkung, der noch übrig ist (Anzeige).
func rest() -> float:
	return clampf(left / maxf(seconds, 0.01), 0.0, 1.0)


func ending() -> bool:
	return phase == Phase.ACTIVE and left <= WARN_TIME


## 0..1: wie weit die Maske am Gesicht ist.
func mask_pose() -> float:
	if phase != Phase.INHALE:
		return 0.0
	return smoothstep(0.0, 0.28, _t) * (1.0 - smoothstep(INHALE_TIME - 0.22, INHALE_TIME, _t))


func _enter(p: Phase) -> void:
	_refill = p == Phase.INHALE and phase == Phase.ACTIVE
	phase = p
	_t = 0.0
