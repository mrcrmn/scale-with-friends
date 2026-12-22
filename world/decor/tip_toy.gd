class_name TipToy
extends RefCounted
## Kleine Gartenfigur (Zwerg, Flamingo), die umkippt, wenn jemand sie streift: Sie fällt um eine
## Kante ihres Fußes, federt nach, bleibt liegen und steht irgendwann wieder auf. Reine Rechnung
## ohne Physik und ohne Netzwerk, jeder Spieler sieht nur seine eigene.

enum { STANDING, FALLING, LYING, RISING }

const LYING_FOR := 45.0          ## Sekunden im Gras
const RISE := 0.7

var state := STANDING
var angle := 0.0
var base: Transform3D
var flat := 1.5                  ## Winkel, bei dem die Figur aufliegt
var _foot := 0.12                ## Abstand der Kippkante von der Mitte
var _dir := Vector3.FORWARD
var _speed := 0.0
var _rest := 0.0


func _init(xf: Transform3D, foot := 0.12, lies_at := 1.5) -> void:
	base = xf
	_foot = foot
	flat = lies_at


## Anstoß in eine Richtung (x, z), force in m/s. Liegt die Figur schon, passiert nichts.
func hit(dir: Vector2, force: float) -> bool:
	if state != STANDING or dir.is_zero_approx():
		return false
	_dir = Vector3(dir.x, 0.0, dir.y).normalized()
	_speed = clampf(force * 1.1, 1.2, 9.0)
	state = FALLING
	return true


## Einen Zeitschritt rechnen. Gibt zurück, ob sich die Figur bewegt hat.
func step(delta: float) -> bool:
	match state:
		FALLING:
			_speed += 14.0 * sin(angle + 0.12) * delta
			angle += _speed * delta
			if angle >= flat:
				angle = flat
				_speed *= -0.32
				if absf(_speed) < 0.5:
					state = LYING
					_rest = LYING_FOR
			return true
		LYING:
			_rest -= delta
			if _rest <= 0.0:
				state = RISING
				_rest = RISE
		RISING:
			_rest = maxf(_rest - delta, 0.0)
			var t := 1.0 - _rest / RISE
			angle = flat * (1.0 - ease(t, 0.35)) + sin(t * PI * 3.0) * 0.12 * (1.0 - t)
			if _rest <= 0.0:
				angle = 0.0
				state = STANDING
			return true
	return false


func pose() -> Transform3D:
	var edge := base.origin + _dir * _foot
	var turn := Basis(Vector3.UP.cross(_dir).normalized(), angle)
	return Transform3D(turn * base.basis, edge + turn * (base.origin - edge))
