class_name NavZoom
extends RefCounted
## Tab im Van: Die Kamera fliegt ans Navi heran wie beim Hinsetzen an den Laptop und wieder
## zurück. Hier stehen Ablauf und Maßstab, die Lage davor rechnet DashNav.docked().

const IN_S := 0.5
const OUT_S := 0.38
const FOV := 30.0                                  ## schmal, damit der Bildschirm nicht verzerrt
const FILL := 0.9                                  ## so viel vom Fenster nimmt der Bildschirm ein
const SPANS := [140.0, 280.0, 560.0, 1100.0, 2200.0]   ## m quer über die Karte, Mausrad
const START := 2                                   ## Maßstab beim Öffnen

var open := false
var level := START
var _t := 0.0                                      ## 0 im Sitz … 1 am Navi


func toggle() -> void:
	open = not open
	if open and _t <= 0.0:
		level = START


func close() -> void:
	open = false


## Sofort zurück in den Sitz (ein- und aussteigen)
func reset() -> void:
	open = false
	_t = 0.0


## Mausrad: dir +1 näher heran, −1 weiter weg. false = schon am Anschlag.
func wheel(dir: int) -> bool:
	var was := level
	level = clampi(level - dir, 0, SPANS.size() - 1)
	return level != was


func span() -> float:
	return SPANS[level]


## Einen Schritt weiter; Rückgabe ist das weiche Gewicht der Lage vor dem Navi (0–1).
func step(dt: float) -> float:
	_t = move_toward(_t, 1.0 if open else 0.0, dt / (IN_S if open else OUT_S))
	return weight()


func weight() -> float:
	return smoothstep(0.0, 1.0, _t)


## Kamera nicht mehr im Sitz?
func active() -> bool:
	return open or _t > 0.0


## Angekommen: Der Bildschirm steht pixelgenau vor der Kamera.
func docked() -> bool:
	return open and _t >= 1.0


static func blend(from: Transform3D, to: Transform3D, w: float) -> Transform3D:
	var turn := from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), w)
	return Transform3D(Basis(turn), from.origin.lerp(to.origin, w))
