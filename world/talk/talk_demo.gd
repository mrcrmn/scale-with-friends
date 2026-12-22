class_name TalkDemo
extends Node
## Startargumente --talk und --favor (siehe CLAUDE.md): stellt den eigenen Blob vor eine Figur, spricht
## sie an und drückt der Reihe nach die Tasten. Mitgelesen wird mit „TALK …“ auf der Konsole.
##
##   --talk cats:eee1    Tabitha ansprechen, dreimal E, dann Antwort 1
##   --talk hedge/1      Person 1 des Haushalts (Edna)
##   --talk cats:eee1e,find,cats:ee    nacheinander; „find“ sammelt ein, was gesucht wird
##   --favor kai_beer    Gefallen ist schon angenommen, das Bier ist in der Tasche

const WAIT := 2.0                ## s, bis alles steht
const STEP := 1.1                ## s zwischen zwei Tasten
const FRONT := 1.75              ## m vor der Figur

var world: Node


func _init(w: Node) -> void:
	world = w
	name = "TalkDemo"


func _ready() -> void:
	await get_tree().create_timer(WAIT).timeout
	if Args.favor != &"":
		_favors()
	for step in Args.talk.split(",", false):
		if step == "find":
			await _find()
		else:
			await _speak(step.get_slice(":", 0), step.get_slice(":", 1) if ":" in step else "")
	if Args.talk != "":
		print("TALK Tasche: %s, Kasse %d" % [world.talk.bag(), Game.snapshot().stats.cash])
	if Args.save_name != "" and world.talk.decides():
		print("TALK gespeichert: %s" % world.saver.save())


func _speak(who: String, keys: String) -> void:
	var talk: TalkSync = world.talk
	var key := find_key(who)
	var at := talk.where(key) if key != "" else Vector3.INF
	if not at.is_finite():
		print("TALK niemand da: %s" % who)
		return
	_stand_before(key, at)
	await get_tree().create_timer(0.8).timeout
	talk.start(key)
	for c in keys:
		await get_tree().create_timer(STEP).timeout
		if c == "e":
			talk.press()
		elif c.is_valid_int():
			talk.pick(int(c) - 1)
	await get_tree().create_timer(STEP).timeout


func _find() -> void:
	for f: FavorData in world.talk.book.open_list():
		if f.goal == FavorData.Goal.FIND:
			world.local_blob.global_position = FavorFind.place(world, f.id).origin + Vector3(0.0, 0.1, 1.4)
			await get_tree().create_timer(0.8).timeout
			world.talk.found(f.id)
			await get_tree().create_timer(0.5).timeout


## Schlüssel zu „<Dialog>[/<Person>]“: bei Haushalten der, der um etwas bittet, sonst der nächste Spot.
func find_key(who: String) -> String:
	var part := who.split("/")
	var id := StringName(part[0])
	var lot: String = world.talk.home_of(id)
	if lot != "":
		return "home/%s/%s" % [lot, part[1] if part.size() > 1 else "0"]
	var best: TalkSpot = null
	for s: TalkSpot in get_tree().get_nodes_in_group(&"talk_spots"):
		if s.dialog == id and (best == null or _far(s) < _far(best)):
			best = s
	return best.key if best else ""


func _far(s: Node3D) -> float:
	return s.global_position.distance_squared_to(world.local_blob.global_position)


## Vor die Figur stellen, auf Augenhöhe und mit Blick zu ihr.
func _stand_before(key: String, at: Vector3) -> void:
	var blob: Blob = world.local_blob
	var ahead: Vector3 = world.talk.front_of(key)
	var spot := at + ahead * FRONT
	blob.global_position = Vector3(spot.x, maxf(at.y, world.valley.height(spot.x, spot.z)) + 0.05, spot.z)
	blob.reset_physics_interpolation()
	blob.look_yaw = atan2(ahead.x, ahead.z)
	blob.look_pitch = -0.12


func _favors() -> void:
	var talk: TalkSync = world.talk
	if not talk.decides():
		return
	for f in talk.book.favors:
		if Args.favor != &"all" and f.id != Args.favor:
			continue
		talk.book.accept(f.id, Net.player_name(Net.my_id()), 1)
		if f.item != &"":
			world.give_item_local(world.make_item(&"akkuschrauber" if f.item == &"screwdriver" else f.item))
	talk._share_book()
