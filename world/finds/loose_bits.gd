class_name LooseBits
extends RefCounted
## Kleinteile, die davonfliegen, einmal hüpfen und liegen bleiben (Äste, Klappen, Schnur). Reine Optik ohne
## Physikkörper; jeder Rechner zeigt sie für sich.

var _bits: Array[Dictionary] = []


## vel und spin in Koordinaten des Elternteils; ground: Callable(Vector3) -> float, Bodenhöhe dort.
func toss(n: Node3D, vel: Vector3, spin: Vector3, ground: Callable, sound := "drop") -> void:
	_bits.append({"node": n, "vel": vel, "spin": spin, "ground": ground, "sound": sound, "hits": 0})


func busy() -> bool:
	return not _bits.is_empty()


func clear() -> void:
	_bits.clear()


func step(dt: float) -> void:
	for f in _bits.duplicate():
		var n: Node3D = f.node
		if not is_instance_valid(n):
			_bits.erase(f)
			continue
		f.vel += Vector3.DOWN * 9.8 * dt
		n.position += f.vel * dt
		n.basis = Basis.from_euler((f.spin as Vector3) * dt) * n.basis
		var floor_y: float = (f.ground as Callable).call(n.position)
		if n.position.y > floor_y or f.vel.y > 0.0:
			continue
		n.position.y = floor_y
		f.hits += 1
		if f.hits > 2 or absf(f.vel.y) < 0.8:
			_bits.erase(f)
			continue
		Sfx.play(f.sound, n.global_position, -14.0, randf_range(0.9, 1.2))
		f.vel = Vector3(f.vel.x * 0.45, -f.vel.y * 0.28, f.vel.z * 0.45)
		f.spin *= 0.35
