class_name VanFeel
extends RefCounted
## Was man im Van spürt, ohne Nodes: Beschleunigung, Rütteln, Rutschen, Luft unter den Rädern.
## Rechnet nur aus Bewegung und Bodenkontakt, deshalb kommt bei Fahrer, Mitfahrer und Zuschauer
## dasselbe heraus. Kamera, Figur am Armaturenbrett und klappernde Ladung hängen daran.

signal bumped(strength: float)     ## Stoß von unten, 0..1
signal landed(strength: float)     ## wieder am Boden nach einem Sprung, 0..1
signal caught(angle: float)        ## Rutscher sauber abgefangen, größter Winkel (rad)

const SMOOTH := 11.0               ## 1/s: Glättung der Beschleunigung
const BUMP := 5.0                  ## m/s² nach oben, ab hier ist es ein Stoß
const BUMP_FULL := 26.0
const BUMP_WAIT := 0.11
const AIR := 0.16                  ## s ohne Bodenkontakt, ab hier war es ein Sprung
const ROUGH := 0.007               ## Unebenheit (m), die voll rüttelt (Schotter)
const SLIDE := 0.22                ## rad: so weit muss er quer stehen …
const SLIDE_TIME := 0.35           ## … und so lange, damit das Abfangen zählt
const STRAIGHT := 0.06

var acc := Vector3.ZERO            ## lokal im Van, geglättet (m/s²): x rechts, y oben, z hinten
var speed := 0.0                   ## m/s vorwärts
var rumble := 0.0                  ## 0..1, Rütteln vom Belag
var slide := 0.0                   ## rad, positiv = rutscht nach rechts (geglättet)
var air := 0.0                     ## s ohne Bodenkontakt
var turn := 0.0                    ## −1..1, wie hart es nach rechts um die Kurve geht

var _vel := Vector3.INF
var _fast := 0.0                   # Beschleunigung nach oben, wenig geglättet
var _wait := 0.0
var _side := 0.0                   # so lange steht er schon quer
var _side_max := 0.0
var _drop := 0.0


## Ein Physikschritt. grounded: Räder am Boden, bump: Unebenheit des Belags (m).
func step(dt: float, basis: Basis, vel: Vector3, grounded: int, bump: float) -> void:
	if _vel == Vector3.INF or vel.distance_to(_vel) > 30.0:
		_vel = vel                 # erster Schritt oder versetzt
	var raw := basis.inverse() * (vel - _vel) / dt
	_vel = vel
	acc = acc.lerp(raw.limit_length(60.0), 1.0 - exp(-SMOOTH * dt))
	_fast = lerpf(_fast, raw.y, 1.0 - exp(-45.0 * dt))
	speed = -vel.dot(basis.z)
	var pace := absf(speed)
	turn = clampf(acc.x / 8.0, -1.0, 1.0) * smoothstep(1.5, 6.0, pace)
	var rough := clampf(bump / ROUGH, 0.0, 1.0) * smoothstep(0.5, 12.0, pace) if grounded > 0 else 0.0
	rumble = lerpf(rumble, rough, 1.0 - exp(-8.0 * dt))
	var beta := atan2(vel.dot(basis.x), maxf(absf(speed), 0.5)) if pace > 2.0 else 0.0
	slide = lerpf(slide, beta, 1.0 - exp(-9.0 * dt))
	_bumps(dt)
	_flight(dt, vel, grounded)
	_catch(dt, pace)


func _bumps(dt: float) -> void:
	_wait = maxf(_wait - dt, 0.0)
	if _wait <= 0.0 and absf(_fast) > BUMP and air <= 0.0:
		_wait = BUMP_WAIT
		bumped.emit(clampf((absf(_fast) - BUMP) / (BUMP_FULL - BUMP), 0.05, 1.0))


func _flight(dt: float, vel: Vector3, grounded: int) -> void:
	if grounded == 0:
		air += dt
		_drop = maxf(-vel.y, 0.0)
		return
	if air > AIR:
		landed.emit(clampf(0.2 + _drop / 7.0, 0.0, 1.0))
		_wait = BUMP_WAIT
	air = 0.0


## Quer gestanden und wieder gerade, ohne stehen zu bleiben: abgefangen.
func _catch(dt: float, pace: float) -> void:
	var a := absf(slide)
	if a > SLIDE and pace > 4.0:
		_side += dt
		_side_max = maxf(_side_max, a)
	elif _side > 0.0 and (pace < 3.0 or a < STRAIGHT):
		if pace > 5.0 and _side > SLIDE_TIME and _side_max < 1.5:
			caught.emit(_side_max)
		_side = 0.0
		_side_max = 0.0
