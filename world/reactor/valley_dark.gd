class_name ValleyDark
extends Node
## Das Tal ist nach einer Notabschaltung kurz dunkel: Laternen, Haustüren und Reklame gehen aus und
## kommen nach und nach flackernd zurück. Nur zu sehen, in der Firma fällt nichts aus. Lampen an Blobs,
## Fahrzeugen und im Kraftwerk selbst bleiben an.
##
## Schaltet über light_cull_mask, weil visible und light_energy ihren Besitzern gehören (Street, PorchLights …).

const RETURN_S := 4.0

var world: Node
var left := 0.0
var _lamps: Array[Light3D] = []
var _masks: Array[int] = []


func _init(w: Node) -> void:
	world = w
	name = "TalDunkel"
	set_process(false)


func is_dark() -> bool:
	return left > 0.0


func start(seconds: float) -> void:
	left = maxf(left, seconds)
	set_process(true)
	for b: Variant in [world.garage, world.hall]:
		if b:
			b.flicker(1.6)
	if not _lamps.is_empty() or Args.is_headless():
		return
	for l: Light3D in world.find_children("*", "Light3D", true, false):
		if l is DirectionalLight3D or _keeps_power(l):
			continue
		_lamps.append(l)
		_masks.append(l.light_cull_mask)
		l.light_cull_mask = 0


func _keeps_power(l: Node) -> bool:
	var n := l
	while n and n != world:
		if n is PowerStation or n is Blob or n is Van or n is Traffic or n is Garage or n is Hall:
			return true
		n = n.get_parent()
	return false


func _process(delta: float) -> void:
	left -= delta
	if left < RETURN_S:
		# Straße für Straße kommt das Licht zurück, die erste Sekunde flackert es
		var back := 1.0 - maxf(left, 0.0) / RETURN_S
		for i in _lamps.size():
			var l := _lamps[i]
			if not is_instance_valid(l):
				continue
			var turn := fposmod(i * 0.618, 1.0) * 0.8
			var on := back >= 1.0 or back > turn and (back > turn + 0.15 or randf() < 0.4)
			l.light_cull_mask = _masks[i] if on else 0
	if left <= 0.0:
		left = 0.0
		_lamps.clear()
		_masks.clear()
		set_process(false)
