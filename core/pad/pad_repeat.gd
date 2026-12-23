class_name PadRepeat
extends RefCounted
## Wiederholung einer gehaltenen Richtung, wie bei einer Taste: sofort, nach einer Pause, dann zügig.

const DELAY := 0.38
const EVERY := 0.11

var _dir := Vector2i.ZERO
var _t := 0.0


## Richtung, die jetzt einen Schritt auslöst (ZERO = keiner)
func step(dir: Vector2i, delta: float) -> Vector2i:
	if dir != _dir:
		_dir = dir
		_t = DELAY
		return dir
	if dir == Vector2i.ZERO:
		return dir
	_t -= delta
	if _t > 0.0:
		return Vector2i.ZERO
	_t = EVERY
	return dir


## Stick als Richtung: erst ab deutlichem Ausschlag, die stärkere Achse gewinnt.
static func of_stick(stick: Vector2) -> Vector2i:
	if stick.length() < 0.6:
		return Vector2i.ZERO
	return Vector2i(int(signf(stick.x)), 0) if absf(stick.x) > absf(stick.y) else Vector2i(0, int(signf(stick.y)))
