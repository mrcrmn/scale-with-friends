class_name FindDemo
extends Node
## --finds <Stelle>[,dig|,<Schritte>]: stellt den eigenen Blob mit Schaufel oder Akkuschrauber vor eine
## Fundstelle (tree, lake, hill, rack) oder an den Schaufelständer (stand). Mit Schritten ist die Stelle so
## weit bearbeitet (nur Host), mit dig arbeitet er von selbst und nimmt den Fund heraus. Der Testblob aus
## --dummy gräbt gegenüber mit.

const AWAY := 1.45             ## m vor der Mitte

var world: Node
var what := &"tree"
var steps := 0
var dig := false

var _t := 0.0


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
	print("FINDS %s bei %s, Stand %d" % [what, spot.global_position, spot.stage])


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
	_t += dt
	var d: Blob = world.blobs.get(99)
	if d and FindPlan.is_dig(what) and not spot.done() and _t > 1.0 and not d.visual.dig.busy():
		finds._strike[99] = [&"", spot.global_position + Vector3(randf_range(-0.3, 0.3), 0.05, randf_range(-0.3, 0.3))]
		d.visual.dig.start()
	if not dig:
		return
	finds.auto = _t > 1.5 and not spot.done()
	if spot.done() and not spot.taken and _t > 2.0:
		finds.request_open(what)
		dig = false
