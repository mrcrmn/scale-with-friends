class_name JumpMeter
extends RefCounted
## Weitsprung mit dem Van ohne Szene: Aus Lage, Bodenkontakt und Mitfahrern je Physikschritt wird
## ein Sprung mit Weite, Höhe, Überschlägen und verlorenen Kollegen. Gemessen wird vom letzten
## Bodenkontakt auf der Rampe bis zum ersten danach, waagerecht.

enum Phase { IDLE, READY, AIR, DONE }

const MIN_SPEED := 5.0            ## m/s beim Absprung, darunter rollt er nur von der Kante
const MIN_AIR := 0.35             ## s in der Luft, darunter ist es ein Hüpfer
const FLIP_AT := 0.8              ## ab diesem Anteil einer ganzen Drehung zählt der Überschlag
const FLIP_BONUS := 10.0          ## Punkte (Meter) je Überschlag oder Rolle
const LOST_BONUS := 5.0           ## je Mitfahrer, der unterwegs verloren geht
const UPRIGHT := 0.6              ## Hochachse nach oben: So gelandet steht er auf den Rädern
const SETTLE := 1.2               ## s nach dem Aufsetzen, in denen noch jemand herausfallen darf
const FORGET := 6.0               ## s, die er nach dem Verlassen der Rampe bereit bleibt
const OVERHANG := 3.0             ## m hinter der Kante: Dort ist die Mitte des Vans schon, während die Hinterräder noch auf der Rampe rollen

var phase := Phase.IDLE
var ramp: Rect2                   ## Rampe in der Karte (x, z), um OVERHANG über die Kante verlängert
var lane := Vector2(0, -1)        ## Richtung des Absprungs in der Karte
var result := {}                  ## letzter fertiger Sprung, siehe _finish
var _from := Vector3.ZERO
var _landed := Vector3.INF
var _last := Vector3.ZERO
var _basis := Basis.IDENTITY
var _pitch := 0.0                 ## gedreht um die Querachse seit dem Absprung (rad)
var _spin := 0.0                  ## gedreht um die Längsachse
var _air := 0.0
var _top := 0.0
var _riders := 0
var _crew := 0
var _upright := true
var _t := 0.0


func _init(ramp_rect := Rect2(), direction := Vector2(0, -1)) -> void:
	lane = direction.normalized()
	ramp = ramp_rect.merge(Rect2(ramp_rect.position + lane * OVERHANG, ramp_rect.size)) if ramp_rect.has_area() else ramp_rect


## Ein Physikschritt. wheels: Räder am Boden, riders: Leute im Van (mit Fahrer).
## Gibt true zurück, wenn gerade ein Sprung fertig gemessen ist (dann steht er in result).
func step(dt: float, xf: Transform3D, wheels: int, riders: int) -> bool:
	var pos := xf.origin
	var flat := Vector2(pos.x, pos.z)
	var speed := (flat - Vector2(_last.x, _last.z)).dot(lane) / maxf(dt, 0.0001)
	_last = pos
	_t += dt
	match phase:
		Phase.IDLE, Phase.READY:
			if wheels > 0 and ramp.has_point(flat):
				phase = Phase.READY
				_from = pos
				_t = 0.0
			elif phase == Phase.READY:
				if wheels == 0 and speed >= MIN_SPEED:
					_take_off(xf, riders)
				elif wheels > 0 or _t > FORGET:
					phase = Phase.IDLE     # neben der Rampe heruntergerollt
		Phase.AIR:
			_turn(xf.basis)
			_air += dt
			_top = maxf(_top, pos.y - _from.y)
			_riders = mini(_riders, riders)
			if wheels > 0:
				if _air < MIN_AIR or ramp.has_point(flat):
					phase = Phase.IDLE     # nur gehüpft oder wieder auf der Rampe
				else:
					_land(xf)
		Phase.DONE:
			_riders = mini(_riders, riders)
			if _t >= SETTLE:
				_finish()
				return true
	return false


## Er liegt auf dem Dach oder an der Wand: Kein Rad berührt den Boden, der Sprung ist trotzdem vorbei.
func touch(xf: Transform3D) -> void:
	if phase == Phase.AIR and _air >= MIN_AIR:
		_land(xf)


func reset() -> void:
	phase = Phase.IDLE


func flying() -> bool:
	return phase == Phase.AIR


## Sekunden seit dem Absprung.
func airtime() -> float:
	return _air


## Weite bis hierher (Anzeige während des Flugs).
func distance() -> float:
	var to := _landed if phase == Phase.DONE else _last
	return Vector2(to.x - _from.x, to.z - _from.z).length() if phase >= Phase.AIR else 0.0


static func score_of(meters: float, flips: int, lost: int) -> float:
	return meters + flips * FLIP_BONUS + lost * LOST_BONUS


func _take_off(xf: Transform3D, riders: int) -> void:
	phase = Phase.AIR
	_basis = xf.basis.orthonormalized()
	_pitch = 0.0
	_spin = 0.0
	_air = 0.0
	_top = 0.0
	_crew = riders
	_riders = riders


func _land(xf: Transform3D) -> void:
	phase = Phase.DONE
	_landed = xf.origin
	_upright = xf.basis.y.normalized().y >= UPRIGHT
	_t = 0.0


## Drehung seit dem letzten Schritt auf Quer- und Längsachse des Vans verteilen.
func _turn(now: Basis) -> void:
	now = now.orthonormalized()
	var q := (now * _basis.inverse()).get_rotation_quaternion()
	if q.w < 0.0:
		q = -q
	var turn := q.get_axis() * q.get_angle() if absf(q.w) < 0.9999999 else Vector3.ZERO
	_pitch += turn.dot(now.x)
	_spin += turn.dot(now.z)
	_basis = now


func _finish() -> void:
	var meters := snappedf(Vector2(_landed.x - _from.x, _landed.z - _from.z).length(), 0.1)
	var flips := _turns(_pitch) + _turns(_spin)
	var lost := maxi(_crew - _riders, 0)
	result = {"meters": meters, "air": snappedf(_air, 0.01), "height": snappedf(_top, 0.1), "flips": flips,
		"lost": lost, "crew": _crew, "clean": _upright, "score": snappedf(score_of(meters, flips, lost), 0.1)}
	phase = Phase.IDLE


static func _turns(angle: float) -> int:
	return int(absf(angle) / TAU + 1.0 - FLIP_AT)
