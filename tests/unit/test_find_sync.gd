extends GutTest
## Schatzsuche in der Welt: Der Host zählt nur, wer davorsteht und das richtige Werkzeug hält, der Fund geht
## an den Ersten, Modelle und Schriften folgen dem Stand, und Bewohner bekommen passende Hinweise.

## Nur das, was FindSync von der Welt liest
class FakeWorld extends Node3D:
	class FakeSync extends Node:
		var held := {}
		var given: Array = []

		func give_item(peer: int, it: ItemInstance) -> void:
			given.append([peer, it])

		func fx_all(_kind: StringName, _pos: Vector3, _args: Array = []) -> void:
			pass

	var valley: ValleyLayout
	var places: Places
	var blobs := {}
	var local_blob: Blob
	var hud: Node
	var finds: FindSync
	var sync := FakeSync.new()
	var _uid := 0

	func make_item(id: StringName) -> ItemInstance:
		_uid += 1
		return ItemInstance.new(ItemDB.get_item(id), _uid)

	func surface_at(_pos: Vector3) -> int:
		return Van.Surface.GRASS


var town: TownPlan
var world: FakeWorld
var finds: FindSync


func before_all() -> void:
	town = TownPlan.new(ValleyLayout.new())


func before_each() -> void:
	world = FakeWorld.new()
	world.valley = town.layout
	world.places = Places.new(town.layout, town)
	add_child_autofree(world)
	world.add_child(world.sync)
	finds = _sync(null)


func _sync(saved: Variant) -> FindSync:
	var f := FindSync.new(world, DecorSpots.new(town), saved)
	f.set_process(false)
	f.set_physics_process(false)
	world.finds = f
	world.add_child(f)
	return f


## Mitspieler mit diesem Gegenstand in der Hand vor eine Stelle stellen.
func _blob(peer: int, at: Vector3, item: StringName) -> Blob:
	var b := Blob.new()
	b.setup(peer, false, Color.WHITE, "Test")
	b.position = at
	world.add_child(b)
	b.set_physics_process(false)
	world.blobs[peer] = b
	world.sync.held[peer] = [item, -1]
	return b


func _finish(id: StringName) -> void:
	var s := finds.log.site(id)
	for i in FindLog.steps(id):
		finds.log.work(id, 0, 100.0 + i)
	finds._show_stage(id, s.stage, 0)


func test_jede_stelle_steht_in_der_welt() -> void:
	assert_eq(finds.spots.size(), FindPlan.FINDS.size())
	for id: StringName in finds.spots:
		var n: FindSpot = finds.spots[id]
		assert_almost_eq(n.global_position.y, world.valley.height(n.global_position.x, n.global_position.z), 0.001)
		assert_eq(n is FindSite, FindPlan.is_dig(id))
		assert_false(n.done())
	assert_not_null(finds.stand)
	assert_false(TownPlan.new(ValleyLayout.new()).lots.any(func(l: Dictionary) -> bool:
		return TownPlan.footprint(l).has_point(ShovelStand.PLACE)), "Schaufelständer steht frei")


func test_kiste_kommt_erst_mit_den_letzten_stichen() -> void:
	var site: FindSite = finds.spots[&"tree"]
	assert_false(site._hole.visible)
	assert_false(site._chest.visible)
	for n in range(1, FindLog.STABS + 1):
		site.show_stage(n)
		assert_true(site._hole.visible)
		assert_eq(site._solid.disabled, n < FindLog.STABS)
	assert_true(site._chest.visible)
	assert_almost_eq(site._chest.position.y, FindSite.UP, 0.001)


func test_rack_verliert_schraube_fuer_schraube() -> void:
	var rack: DesertRack = finds.spots[&"rack"]
	for n in range(0, FindLog.SCREWS + 1):
		rack.show_stage(n)
		assert_eq(rack._screws.filter(func(s: Node3D) -> bool: return s.visible).size(), FindLog.SCREWS - n)
	assert_true(rack._in_slot.visible)
	rack.show_taken(null)
	assert_false(rack._in_slot.visible)


func test_host_prueft_ort_und_werkzeug() -> void:
	var at: Vector3 = finds.point(finds.log.site(&"tree"))
	_blob(2, at + Vector3(1.4, 0, 0), &"schaufel")
	finds._work(2, &"tree")
	assert_eq(int(finds.log.site(&"tree").stage), 1)
	finds._work(2, &"rack")
	assert_eq(int(finds.log.site(&"rack").stage), 0, "zu weit weg")
	_blob(3, at + Vector3(-1.4, 0, 0), &"akkuschrauber")
	finds._work(3, &"tree")
	assert_eq(int(finds.log.site(&"tree").stage), 1, "mit dem Akkuschrauber gräbt niemand")
	world.sync.held[3] = [&"schaufel", -1]
	finds._work(3, &"tree")
	assert_eq(int(finds.log.site(&"tree").stage), 2, "zwei graben an derselben Stelle")


func test_kiste_gibt_es_einmal() -> void:
	var at: Vector3 = finds.point(finds.log.site(&"lake"))
	_blob(2, at + Vector3(1.4, 0, 0), &"schaufel")
	_blob(3, at + Vector3(-1.4, 0, 0), &"schaufel")
	finds._open(2, &"lake")
	assert_eq(world.sync.given.size(), 0, "noch nicht ausgegraben")
	_finish(&"lake")
	finds._open(3, &"lake")
	finds._open(2, &"lake")
	assert_eq(world.sync.given.size(), 1)
	var got: ItemInstance = world.sync.given[0][1]
	assert_eq([world.sync.given[0][0], got.data.id], [3, FindPlan.FINDS[&"lake"].item])
	assert_almost_eq(got.condition, float(FindPlan.FINDS[&"lake"].condition), 0.001, "gebraucht")
	var again := _sync(JSON.parse_string(JSON.stringify(finds.to_save())))
	assert_eq(again.log.sites, finds.log.sites, "nach dem Laden dieselben Stellen im selben Zustand")
	assert_true((again.spots[&"lake"] as FindSpot).taken)


func test_schaufel_nur_am_staender() -> void:
	_blob(2, finds.stand.global_position + Vector3(0, 0, 9), &"")
	finds._give_shovel(2)
	assert_eq(world.sync.given.size(), 0)
	(world.blobs[2] as Blob).position = finds.stand.position + Vector3(0, 0, 1)
	finds._give_shovel(2)
	assert_eq((world.sync.given[0][1] as ItemInstance).data.id, &"schaufel")
	assert_eq(finds.log.shovels, FindLog.SHOVELS - 1)
	assert_eq(finds.stand._shovels.filter(func(s: Node3D) -> bool: return s.visible).size(), FindLog.SHOVELS - 1)


func test_auskunft_fuer_bewohner() -> void:
	var list := finds.places()
	assert_eq(list.size(), FindPlan.FINDS.size())
	for p in list:
		assert_true(p.open)
		assert_ne(String(p.place), "")
		assert_between((p.hints as Array).size(), 2, 4)
	assert_eq(finds.hint(3), finds.hint(3), "gleiche Zahl, gleicher Satz")
	for n in 9:
		assert_eq(TalkSync.line_of(finds.rumor(n)), finds.hint(n), "Gerücht der Nachbarn, Satz %d" % n)
	for id: StringName in FindPlan.FINDS:
		finds.log.site(id).taken = true
	assert_eq(finds.hint(), "", "alles gefunden: niemand redet mehr davon")
	assert_eq(finds.rumor(), {})


func test_zettel_verraet_die_naechste_offene_stelle() -> void:
	assert_string_contains(finds.note_after(&"tree"), "by the lake")
	finds.log.site(&"lake").taken = true
	assert_string_contains(finds.note_after(&"tree"), "on a hill")
	for id: StringName in [&"hill", &"rack"]:
		finds.log.site(id).taken = true
	assert_string_contains(finds.note_after(&"tree"), "stop burying")


func test_schild_und_staender_nennen_keine_leere_stelle() -> void:
	var tree: FindSite = finds.spots[&"tree"]
	assert_string_contains(tree._note.text.replace("\n", " "), "by the lake")
	finds._show_taken(&"lake", 1)
	assert_string_contains(tree._note.text.replace("\n", " "), "on a hill", "die Stelle am See ist jetzt leer")
	for id: StringName in [&"tree", &"hill"]:
		finds.log.site(id).taken = true
	assert_string_contains(finds._stand_note(), "flag", "am Rack gibt es kein rotes Kreuz")


func test_spaeter_gast_uebernimmt_den_stand() -> void:
	_finish(&"hill")
	finds.log.take(&"hill")
	finds.log.work(&"rack", 1, 0.0)
	finds.log.take_shovel()
	var snap: Dictionary = bytes_to_var(var_to_bytes(finds.snapshot()))
	var guest := _sync(null)
	guest.apply_snapshot(snap)
	assert_eq(guest.log.sites, finds.log.sites)
	assert_true((guest.spots[&"hill"] as FindSpot).taken)
	assert_eq((guest.spots[&"rack"] as FindSpot).stage, 1)
	assert_eq(guest.places(), finds.places(), "dieselben Auskünfte wie beim Host")
