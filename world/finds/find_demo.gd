class_name FindDemo
extends Node
## --finds <Stelle>[,dig[,wait]|,<Schritte>]: stellt den eigenen Blob mit Schaufel oder Akkuschrauber vor eine
## Fundstelle (tree, lake, hill, rack) oder an den Schaufelständer (stand). Mit Schritten ist die Stelle so
## weit bearbeitet (nur Host), mit dig arbeitet er von selbst und nimmt den Fund heraus (mit zusätzlichem
## wait erst, wenn ein Mitspieler da ist). Der Testblob aus --dummy gräbt gegenüber mit.

const AWAY := 1.45             ## m vor der Mitte

var world: Node
var what := &"tree"
var steps := 0
var dig := false
var partner := false           ## wait: erst anfangen, wenn ein Zweiter da ist

var _t := 0.0
var _done_t := -1.0


static func parts(text: String) -> Array:
	var list := text.split(",")
	return [StringName(list[0]), list.has("dig"), int(list[1]) if list.size() > 1 and list[1].is_valid_int() else 0]


func _init(w: Node, text: String) -> void:
	world = w
	name = "FindDemo"
	var p := parts(text)
	what = p[0]
	dig = p[1]
	steps = p[2]
	partner = text.contains(",wait")


func _ready() -> void:
	var finds: FindSync = world.finds
	var b: Blob = world.local_blob
	if what == &"stand":
		_stand_at(b, finds.stand.global_transform, 2.3, -0.12)
		return
	var spot: FindSpot = finds.spots.get(what)
	if spot == null:
		push_warning("--finds: %s gibt es nicht (%s, stand)" % [what, ", ".join(finds.spots.keys())])
		queue_free()
		return
	var is_dig := FindPlan.is_dig(what)
	b.inventory.add(world.make_item(&"schaufel" if is_dig else &"akkuschrauber"))
	_stand_at(b, spot.global_transform, AWAY, -0.72 if is_dig else -0.08)
	if finds.decides():
		for i in mini(steps, FindLog.steps(what)):
			finds.log.work(what, 0, i)
		spot.show_stage(finds.log.site(what).stage)
	var d: Blob = world.blobs.get(99)
	if d and is_dig:
		var side := spot.global_transform.rotated_local(Vector3.UP, 2.2)
		_stand_at(d, side, 1.75, -0.5)
		d.visual.hold_item(world.make_item(&"schaufel"))
	_tell("steht vor %s" % what)


## Blob vor die Vorderseite (−Z) stellen, Blick zur Mitte.
func _stand_at(b: Blob, at: Transform3D, away: float, pitch: float) -> void:
	var front := (at.basis * Vector3.FORWARD * Vector3(1, 0, 1)).normalized()
	var p := at.origin + front * away
	p.y = world.valley.height(p.x, p.z) + 0.1
	b.global_position = p
	b.velocity = Vector3.ZERO
	b.look_yaw = atan2(front.x, front.z)
	b.look_pitch = pitch
	b.reset_physics_interpolation()
	if not b.local:
		b.rotation.y = b.look_yaw


func _physics_process(dt: float) -> void:
	var finds: FindSync = world.finds
	var spot: FindSpot = finds.spots.get(what)
	if spot == null:
		return
	if partner and world.blobs.size() < 2:
		return
	_t += dt
	var d: Blob = world.blobs.get(99)
	if d and FindPlan.is_dig(what) and not spot.done() and _t > 1.0 and not d.visual.dig.busy():
		finds._strike[99] = [&"", spot.global_position + Vector3(randf_range(-0.3, 0.3), 0.05, randf_range(-0.3, 0.3))]
		d.visual.dig.start()
	if spot.taken and _done_t < 0.0:
		_done_t = _t + 2.0
	if _done_t > 0.0 and _t > _done_t:
		_done_t = INF
		_tell("fertig nach %.1f s" % (_t - 2.0))
	if not dig:
		return
	finds.auto = _t > 1.5 and not spot.done()
	if spot.done() and not spot.taken and _t > 2.0:
		finds.request_open(what)
		dig = false


## Für Prüfungen ohne Bild: Stand aller Stellen und wie viele Karten der eigene Blob hat.
func _tell(what_now: String) -> void:
	var cards := 0
	for it: ItemInstance in world.local_blob.inventory.all_items():
		if it.data is HardwareData:
			cards += 1
	var state := PackedStringArray()
	for s in world.finds.log.sites:
		state.append("%s %d%s" % [s.id, s.stage, " leer" if s.taken else ""])
	print("FINDS %s: %d Karten im Inventar | %s | %d Schaufeln im Ständer" % [what_now, cards, ", ".join(state), world.finds.log.shovels])
