class_name Trauma
extends RefCounted
## Kamerawackeln nach dem Trauma-Modell: Stöße füllen einen Topf (0..1), der gleichmäßig
## ausläuft; der Ausschlag wächst mit dem Quadrat. Kleine Stöße bleiben klein, mehrere große
## addieren sich, aber nie über das Maximum hinaus.

const DECAY := 1.35                                 ## je Sekunde
const MAX_TILT := Vector3(0.022, 0.018, 0.034)      ## rad: Nicken, Schwenken, Rollen (rund 1 bis 2°)
const SPEED := 21.0                                 ## wie schnell es zittert

var strength := 1.0                                 ## Regler aus den Einstellungen, 0 = aus
var level := 0.0
var _t := 0.0


func add(amount: float) -> void:
	level = clampf(level + amount, 0.0, 1.0)


func step(dt: float) -> void:
	_t += dt
	level = maxf(level - DECAY * dt, 0.0)


func power() -> float:
	return level * level * strength


func active() -> bool:
	return level > 0.0 and strength > 0.0


## Drehung der Kamera um ihre eigenen Achsen (rad).
func tilt() -> Vector3:
	return Vector3(_wave(0.0), _wave(17.3), _wave(41.9)) * MAX_TILT * power()


## Weiches Zittern zwischen −1 und 1: drei Sinuswellen, die sich nicht wiederholen.
func _wave(shift: float) -> float:
	var x := _t * SPEED + shift
	return (sin(x) + sin(x * 1.73 + 1.1) * 0.6 + sin(x * 2.61 + 2.3) * 0.3) / 1.9
