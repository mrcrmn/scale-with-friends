class_name FindDemo
extends Node
## --finds <Stelle>[,dig[,wait]|,<Schritte>]: stellt den eigenen Blob mit dem passenden Werkzeug vor eine
## Fundstelle (tree, lake, hill, rack, sunk, van, safe, beep) oder an den Schaufelständer (stand). Mit Schritten
## ist die Stelle so weit bearbeitet (nur Host), mit dig arbeitet er von selbst und nimmt den Fund heraus (mit
## zusätzlichem wait erst, wenn ein Mitspieler da ist). Am Tresor kennt er dann auch die Zahlen. Der Testblob
## aus --dummy gräbt gegenüber mit. „tour“ nimmt mit dig alle Stellen der Reihe nach,
## „far“ schaut aus 8 m Entfernung schräg darauf.

const AWAY := 1.45             ## m vor der Mitte
const TOOLS := {&"shovel": &"schaufel", &"screwdriver": &"akkuschrauber", &"cutter": &"cuttermesser"}
## Abstand und Blick nach unten je Art; negativ = auf der Rückseite (an der Winde steht man auf der Landseite)
const STANDS := {FindPlan.Kind.DIG: Vector2(AWAY, -0.72), FindPlan.Kind.RACK: Vector2(AWAY, -0.08), FindPlan.Kind.HAUL: Vector2(-1.5, -0.22),
	FindPlan.Kind.VAN: Vector2(2.35, -0.12), FindPlan.Kind.SAFE: Vector2(1.55, -0.30), FindPlan.Kind.BEEP: Vector2(1.9, -0.38)}

var world: Node
var what := &"tree"
var steps := 0
var dig := false
var far := false
var partner := false           ## wait: erst anfangen, wenn ein Zweiter da ist

var _tour: Array = []          ## Stellen, die noch kommen
var _t := 0.0
var _done_t := -1.0
var _asked := false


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
	far = text.contains(",far")


func _ready() -> void:
	var finds: FindSync = world.finds
	if what == &"tour":
		_tour = FindPlan.FINDS.keys()
		what = _tour.pop_front()
	_begin()


func _begin() -> void:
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
	_equip(b, FindLog.tool_for(what))
	var place: Vector2 = STANDS[FindPlan.kind(what)]
	if far:
		_stand_at(b, spot.global_transform.rotated_local(Vector3.UP, 0.75), 8.0 * signf(place.x), -0.02)
	else:
		_stand_at(b, spot.global_transform, place.x, place.y)
	if finds.decides():
		if what == &"safe" and (dig or steps > 0):
			for i in FindLog.DIGITS:
				finds.log.learn(i)
			(spot as ColdSafe).refresh()
			if Net.is_online():
				finds._know.rpc(finds.log.known)
		for i in mini(steps, FindLog.steps(what)):
			finds.log.work(what, 0, i)
		spot.show_stage(finds.log.site(what).stage)
	var d: Blob = world.blobs.get(99)
	if d and is_dig:
		var side := spot.global_transform.rotated_local(Vector3.UP, 2.2)
		_stand_at(d, side, 1.75, -0.5)
		d.visual.hold_item(world.make_item(&"schaufel"))
	_tell("steht vor %s" % what)


## Werkzeug in die Hand; auf dem Rundgang bleibt sonst nichts in den Taschen.
func _equip(b: Blob, tool: StringName) -> void:
	if not _tour.is_empty() or _t > 0.0:
		for it in b.inventory.all_items():
			b.inventory.remove_uid(it.uid)
	if tool != &"":
		b.inventory.add(world.make_item(TOOLS[tool]))
	b.inventory.select(0)


## Blob vor die Vorderseite (−Z) stellen, bei negativem Abstand dahinter, Blick zur Mitte.
func _stand_at(b: Blob, at: Transform3D, away: float, pitch: float) -> void:
	var front := (at.basis * Vector3.FORWARD * Vector3(1, 0, 1)).normalized() * signf(away)
	var p := at.origin + front * absf(away)
	if b == world.local_blob and Net.is_online() and not Net.is_host():
		# Gäste daneben, sonst stehen zwei auf demselben Fleck und keiner sieht die Stelle
		p += front.cross(Vector3.UP) * 0.65
		front = ((p - at.origin) * Vector3(1, 0, 1)).normalized()
	p.y = world.valley.height(p.x, p.z) + 0.1
	b.global_position = p
	b.velocity = Vector3.ZERO
	b.look_yaw = atan2(front.x, front.z)
	b.look_pitch = pitch - atan2(p.y - 0.1 - at.origin.y, absf(away))      # am Hang trotzdem auf die Stelle schauen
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
		if not _tour.is_empty():
			what = _tour.pop_front()
			_done_t = -1.0
			_asked = false
			_t = 0.1
			_begin()
			return
	if not dig:
		return
	finds.auto = _t > 1.5 and not spot.done()
	if spot.done() and not spot.taken and _t > 2.0 and not _asked:
		_asked = true
		finds.request_open(what)


## Für Prüfungen ohne Bild: Stand aller Stellen und wie viele Karten der eigene Blob hat.
func _tell(what_now: String) -> void:
	var cards := 0
	for it: ItemInstance in world.local_blob.inventory.all_items():
		if it.data is HardwareData:
			cards += 1
	var state := PackedStringArray()
	for s in world.finds.log.sites:
		state.append("%s %d%s" % [s.id, s.stage, " leer" if s.taken else ""])
	print("FINDS %s: %d Karten im Inventar | %s | %d Schaufeln im Ständer, %d Zahlen vom Tresor" % [what_now, cards, ", ".join(state),
		world.finds.log.shovels, world.finds.log.known_count()])
