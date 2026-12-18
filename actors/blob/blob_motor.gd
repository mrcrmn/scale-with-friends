class_name BlobMotor
extends RefCounted
## Bewegung eines Blobs ohne Szene: Beschleunigung, Bremsen, Luftsteuerung,
## Coyote-Zeit und Sprungpuffer. Der Blob übergibt Eingaben und erhält die neue Geschwindigkeit.

const WALK_SPEED := 4.2
const SPRINT_SPEED := 6.6
const GROUND_ACCEL := 38.0       ## m/s² beim Losrennen
const GROUND_DECEL := 30.0       ## m/s² beim Loslassen
const TURN_ACCEL := 60.0         ## m/s² beim Richtungswechsel (macht Kurven knackig)
const AIR_ACCEL := 9.0
const GRAVITY := 20.0            ## etwas mehr als echt: Sprünge fühlen sich weniger schwebend an
const FALL_GRAVITY_BOOST := 1.45 ## schneller fallen als steigen
const JUMP_SPEED := 7.2
const JUMP_CUT := 0.45           ## Taste früh losgelassen: Sprung wird kürzer
const COYOTE_TIME := 0.12
const JUMP_BUFFER := 0.14
const MAX_FALL := 30.0

var velocity := Vector3.ZERO
var speed_factor := 1.0   ## Last oder Zustand bremsen den Blob
var jump_factor := 1.0
var _coyote := 0.0
var _buffer := 0.0
var _jumping := false


## Sprungtaste gedrückt (auch kurz vor der Landung erlaubt).
func press_jump() -> void:
	_buffer = JUMP_BUFFER


## Ein Physikschritt. wish: gewünschte Richtung in Weltkoordinaten (Länge 0..1).
## Gibt true zurück, wenn in diesem Schritt ein Sprung startet.
func step(dt: float, wish: Vector3, on_floor: bool, sprint: bool, jump_held: bool) -> bool:
	wish.y = 0.0
	if wish.length() > 1.0:
		wish = wish.normalized()
	var top := (SPRINT_SPEED if sprint else WALK_SPEED) * speed_factor
	var target := wish * top
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var accel: float
	if on_floor:
		if wish.length_squared() < 0.0001:
			accel = GROUND_DECEL
		elif flat.dot(target) < 0.0:
			accel = TURN_ACCEL
		else:
			accel = GROUND_ACCEL * lerpf(0.5, 1.0, speed_factor)
	else:
		accel = AIR_ACCEL
	flat = flat.move_toward(target, accel * dt)

	# Senkrecht: Coyote-Zeit, Puffer, Schwerkraft
	if on_floor:
		_coyote = COYOTE_TIME
		if velocity.y <= 0.0:
			_jumping = false
	else:
		_coyote = maxf(_coyote - dt, 0.0)
	_buffer = maxf(_buffer - dt, 0.0)
	var vy := velocity.y
	var jumped := false
	if _buffer > 0.0 and _coyote > 0.0 and jump_factor > 0.05:
		vy = JUMP_SPEED * lerpf(0.35, 1.0, jump_factor)
		_buffer = 0.0
		_coyote = 0.0
		_jumping = true
		jumped = true
	elif on_floor:
		vy = minf(vy, 0.0)
	else:
		var g := GRAVITY * (FALL_GRAVITY_BOOST if vy < 0.0 else 1.0)
		if _jumping and vy > 0.0 and not jump_held:
			vy *= 1.0 - (1.0 - JUMP_CUT) * minf(dt * 20.0, 1.0)
		vy = maxf(vy - g * dt, -MAX_FALL)
	velocity = Vector3(flat.x, vy, flat.z)
	return jumped


## Anteil der aktuellen Bodengeschwindigkeit an der Laufgeschwindigkeit (für Wackeln und Kamera).
func move_amount() -> float:
	return clampf(Vector2(velocity.x, velocity.z).length() / WALK_SPEED, 0.0, 1.6)
