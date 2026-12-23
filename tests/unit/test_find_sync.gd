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
	var spawned: Array = []
	var _uid := 0

	func spawn_prop(it: ItemInstance, _xf: Transform3D, _vel := Vector3.ZERO) -> Prop:
		spawned.append(it)
		return null

	func make_item(id: StringName) -> ItemInstance:
		_uid += 1
		return ItemInstance.new(ItemDB.get_item(id), _uid)

	func surface_at(_pos: Vector3) -> int:
		return Van.Surface.GRASS


var town: TownPlan
var world: FakeWorld
var finds: FindSync
var free_spots: DecorSpots
var _clock := 100.0


func before_all() -> void:
	town = TownPlan.new(ValleyLayout.new())
	free_spots = DecorSpots.new(town, NaturePlan.new(town.layout, town))    # ohne Bäume kein Wald


func after_each() -> void:
	Game.stop()


func before_each() -> void:
	world = FakeWorld.new()
	world.valley = town.layout
	world.places = Places.new(town.layout, town)
	add_child_autofree(world)
	world.add_child(world.sync)
	finds = _sync(null)


func _sync(saved: Variant) -> FindSync:
	var f := FindSync.new(world, free_spots, saved)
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
	for i in FindLog.DIGITS:
		finds.log.learn(i)
	for i in FindLog.steps(id):
		_clock += 1.0
		finds.log.work(id, 0, _clock)
	finds._show_stage(id, s.stage, 0)


func test_jede_stelle_steht_in_der_welt() -> void:
	assert_eq(finds.spots.size(), FindPlan.FINDS.size())
	for id: StringName in finds.spots:
		var n: FindSpot = finds.spots[id]
		assert_almost_eq(n.global_position.y, world.valley.height(n.global_position.x, n.global_position.z), 0.001)
		assert_eq(n is FindSite, FindPlan.is_dig(id))
		assert_eq(n.work_time() > 0.0, not FindPlan.is_dig(id), "%s: Taste halten oder graben" % id)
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
	var at: Vector3 = finds.point(finds.log.site(&"tree"))
	_blob(2, at + Vector3(1.4, 0, 0), &"schaufel")
	_blob(3, at + Vector3(-1.4, 0, 0), &"schaufel")
	finds._open(2, &"tree")
	assert_eq(world.sync.given.size(), 0, "noch nicht ausgegraben")
	_finish(&"tree")
	finds._open(3, &"tree")
	finds._open(2, &"tree")
	assert_eq(world.sync.given.size(), 1)
	var got: ItemInstance = world.sync.given[0][1]
	assert_eq([world.sync.given[0][0], got.data.id], [3, FindPlan.FINDS[&"tree"].item])
	assert_almost_eq(got.condition, float(FindPlan.FINDS[&"tree"].condition), 0.001, "gebraucht")
	var again := _sync(JSON.parse_string(JSON.stringify(finds.to_save())))
	assert_eq(again.log.sites, finds.log.sites, "nach dem Laden dieselben Stellen im selben Zustand")
	assert_true((again.spots[&"tree"] as FindSpot).taken)


## Jeder Fund: erst arbeiten, dann bekommt genau einer alles, was drin ist; Bargeld geht an die Firma.
func test_jeder_fund_wird_einmal_ausgegeben() -> void:
	Game.start()
	for id: StringName in FindPlan.FINDS:
		world.sync.given.clear()
		world.spawned.clear()
		var cash: float = Game.sim.ledger.cash
		var at: Vector3 = finds.point(finds.log.site(id))
		_blob(2, at + Vector3(1.2, 0, 0), &"")
		_blob(3, at + Vector3(-1.2, 0, 0), &"")
		finds._open(2, id)
		assert_eq(world.sync.given.size() + world.spawned.size(), 0, "%s: noch zu" % id)
		_finish(id)
		finds._open(2, id)
		finds._open(3, id)
		finds._open(2, id)
		var got: Array = world.sync.given.map(func(g: Array) -> StringName: return g[1].data.id)
		got.append_array(world.spawned.map(func(it: ItemInstance) -> StringName: return it.data.id))
		var want := FindPlan.loot(id)
		got.sort()
		want.sort()
		assert_eq(got, Array(want), "%s: alles genau einmal" % id)
		assert_true(world.sync.given.all(func(g: Array) -> bool: return g[0] == 2 and g[1].data.is_small()), "%s: an den Ersten" % id)
		assert_almost_eq(Game.sim.ledger.cash - cash, float(FindPlan.cash(id)), 0.01, "%s: Bargeld" % id)
		assert_ne(FindSync.prize(id), "")
		assert_true((finds.spots[id] as FindSpot).taken)
	assert_eq(finds.log.open_sites().size(), 0)


func test_haende_und_cutter() -> void:
	var at: Vector3 = finds.point(finds.log.site(&"sunk"))
	_blob(2, at + Vector3(0, 0, 1.4), &"")
	finds._work(2, &"sunk")
	assert_eq(int(finds.log.site(&"sunk").stage), 1, "mit bloßen Händen")
	_blob(3, finds.point(finds.log.site(&"van")) + Vector3(0, 0, 2.0), &"")
	finds._work(3, &"van")
	assert_eq(int(finds.log.site(&"van").stage), 0, "ohne Cutter geht kein Paket auf")
	world.sync.held[3] = [&"cuttermesser", -1]
	finds._work(3, &"van")
	assert_eq(int(finds.log.site(&"van").stage), 1)


## Der Stand sieht nach dem Laden genauso aus wie nach dem Arbeiten.
func test_neue_stellen_zeigen_ihren_stand() -> void:
	var stump: BeepStump = finds.spots[&"beep"]
	var van: LostVan = finds.spots[&"van"]
	var safe: ColdSafe = finds.spots[&"safe"]
	var winch: HaulSite = finds.spots[&"sunk"]
	var far := Vector2(winch._barrel.position.x, winch._barrel.position.z).length()
	assert_gt(far, 4.0, "das Fass liegt draußen")
	assert_lt(winch._barrel.global_position.y, ValleyLayout.WATER_LEVEL, "… unter Wasser")
	winch.show_stage(FindLog.PULLS)
	assert_lt(Vector2(winch._barrel.position.x, winch._barrel.position.z).length(), 1.6, "am Ende neben der Winde")
	for n in range(0, FindLog.BRANCHES + 1):
		stump.show_stage(n)
		assert_eq(stump._branches.filter(func(b: Node3D) -> bool: return b.visible).size(), FindLog.BRANCHES - n)
	for n in range(0, FindLog.PARCELS + 1):
		van.show_stage(n)
		assert_eq(van._tapes.filter(func(b: Node3D) -> bool: return b.visible).size(), maxi(LostVan.PARCELS.size() - n, 0))
		assert_eq(van._twine.visible, n < FindLog.PARCELS)
	for n in range(0, FindLog.DIGITS + 1):
		safe.show_stage(n)
		assert_eq(safe._lamps.filter(func(b: Node3D) -> bool: return b.visible).size(), n)
	for s: FindSpot in [stump, van, safe, winch]:
		s.show_taken(null)
	assert_false(stump._beeper.visible or stump._jar.visible)
	assert_false(van._ours.visible)
	assert_false(safe._wallet.visible)
	assert_eq(safe._open, 1.0)


func test_bewohner_verraten_je_eine_zahl() -> void:
	var stories: Array = FindSync.SECRETS.map(func(s: Dictionary) -> StringName: return s.story)
	assert_eq(stories.size(), FindLog.DIGITS)
	for i in FindLog.DIGITS:
		assert_ne(TalkSync.nearest_home(town, stories[i]), "", "%s wohnt in der Stadt" % stories[i])
		var line := TalkSync.line_of(finds.secret_for(stories[i]))
		assert_string_contains(line, str(finds.log.digit(i)))
		assert_false(line.contains("%"), line)
		assert_string_contains(finds.safe_note(), "?")
		finds.log.learn(i)
		assert_eq(finds.secret_for(stories[i]), {}, "einmal reicht, die Zahl steht jetzt am Tresor")
	assert_false(finds.safe_note().contains("?"))
	assert_eq(finds.secret_for(&"courier"), {})
	finds.log.known = 0
	finds.log.site(&"safe").taken = true
	assert_eq(finds.secret_for(stories[0]), {}, "der Tresor ist leer")


func test_piepser_piept_auch_zu_hause() -> void:
	var call: BeeperCall = finds.get_node("Piepser")
	assert_eq(call.where(), Vector3.INF)
	world.local_blob = _blob(1, Vector3(3, 0, 4), &"")
	assert_eq(call.where(), Vector3.INF)
	world.local_blob.inventory.add(world.make_item(&"beeper"))
	assert_almost_eq(call.where(), Vector3(3, 0.6, 4), Vector3.ONE * 0.01)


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
	assert_string_contains(finds.note_after(&"tree"), "rope in the lake")
	finds.log.site(&"sunk").taken = true
	assert_string_contains(finds.note_after(&"tree"), "cold wallet", "vom Lieferwagen weiß Carl nichts")
	finds.log.site(&"safe").taken = true
	assert_string_contains(finds.note_after(&"tree"), "stop burying")


func test_schild_und_staender_nennen_keine_leere_stelle() -> void:
	var tree: FindSite = finds.spots[&"tree"]
	assert_string_contains(tree._note.text.replace("\n", " "), "by the lake")
	finds._show_taken(&"lake", 1)
	assert_string_contains(tree._note.text.replace("\n", " "), "on a hill", "die Stelle am See ist jetzt leer")
	for id: StringName in [&"tree", &"hill"]:
		finds.log.site(id).taken = true
	assert_string_contains(finds._stand_note(), "flag", "am Rack gibt es kein rotes Kreuz")
	finds.log.site(&"rack").taken = true
	assert_string_contains(finds._stand_note(), "buoy")
	finds.log.site(&"sunk").taken = true
	assert_string_contains(finds._stand_note(), "neighbors")
	finds.log.site(&"safe").taken = true
	assert_string_contains(finds._stand_note(), "All dug up")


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
