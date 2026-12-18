class_name Jiggle
extends RefCounted
## Gedämpfte Feder für Nachwackeln (Körper, Ärmchen, Kamera). Rechnet in festen Unterschritten,
## damit sie auch bei schwankender Bildrate stabil bleibt.

const MAX_SUBSTEP := 1.0 / 120.0
const LIMIT := 1.5

var stiffness := 180.0
var damping := 11.0
var value := Vector3.ZERO
var speed := Vector3.ZERO


func _init(k := 180.0, d := 11.0) -> void:
	stiffness = k
	damping = d


## Stoß von außen, z. B. bei der Landung oder beim Aufprall.
func kick(impulse: Vector3) -> void:
	speed += impulse


## force: äußere Beschleunigung (z. B. negative Beschleunigung des Körpers).
func step(dt: float, force := Vector3.ZERO) -> Vector3:
	var left := minf(dt, 0.1)
	while left > 0.0:
		var h := minf(left, MAX_SUBSTEP)
		var acc := force - value * stiffness - speed * damping
		speed += acc * h
		value += speed * h
		left -= h
	value = value.clamp(-Vector3.ONE * LIMIT, Vector3.ONE * LIMIT)
	return value
