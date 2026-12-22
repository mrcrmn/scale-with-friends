class_name ParticleRing
extends RefCounted
## Buchführung eines Teilchenvorrats: feste Zahl an Plätzen im Ring. Ist er voll, muss das
## älteste Teilchen gehen; der Vorrat wächst nie. Zeichnen übernimmt FxParticles.

var capacity: int
var _next := 0
var _ends := PackedFloat32Array()
var _last_end := -1.0


func _init(size: int) -> void:
	capacity = maxi(size, 1)
	_ends.resize(capacity)
	_ends.fill(-1.0)


## Platz für ein Teilchen, das zur Zeit born beginnt und life Sekunden lebt.
func take(born: float, life: float) -> int:
	var i := _next
	_next = (_next + 1) % capacity
	_ends[i] = born + life
	_last_end = maxf(_last_end, born + life)
	return i


## Lebt noch irgendein Teilchen (oder kommt noch eins)?
func alive(now: float) -> bool:
	return now < _last_end


func count(now: float) -> int:
	var n := 0
	for e in _ends:
		if e > now:
			n += 1
	return n
