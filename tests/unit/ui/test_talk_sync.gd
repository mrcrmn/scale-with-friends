extends GutTest
## Gespräche auf dem Host und die Untertitel: ansprechen, annehmen, übergeben, Dank, Kauf, Speichern,
## Snapshot. Die Figuren stehen hier frei im Raum (TalkSpot), Bewohner prüft test_stories.gd.

class FakeHud extends Node:
	var visible := true
	var said: Array[String] = []
	func toast(text: String, _c: Color) -> void:
		said.append(text)

class FakeClock extends RefCounted:
	var hours := 12.0

class FakeDay extends RefCounted:
	var clock := FakeClock.new()

class FakeSync extends Node:
	var world: Node
	func give_item(_peer: int, it: ItemInstance) -> void:
		world.local_blob.inventory.add(it)
	func fx_all(_kind: StringName, _pos: Vector3, _args: Array = []) -> void:
		pass

class FakeRack extends Node3D:
	var built := true

class FakeWorld extends Node3D:
	var hud := FakeHud.new()
	var sync := FakeSync.new()
	var day_night := FakeDay.new()
	var town: TownPlan
	var places: Places
	var blobs := {}
	var local_blob: Blob
	var phone: PhoneOverlay
	var casino: Node3D
	var courier: Node
	var talk: TalkSync
	var spawned: Array[StringName] = []
	var _uid := 0
	func make_item(id: StringName) -> ItemInstance:
		_uid += 1
		return ItemInstance.new(ItemDB.get_item(id), _uid)
	func spawn_prop(it: ItemInstance, _xf: Transform3D) -> Prop:
		spawned.append(it.data.id)
		return null

static var _town: TownPlan
var world: FakeWorld
var talk: TalkSync
var blob: Blob


func before_all() -> void:
	_town = TownPlan.new(ValleyLayout.new())


func before_each() -> void:
	Controls.ensure()
	Game.start()
	world = FakeWorld.new()
	world.add_to_group(&"world")
	world.town = _town
	world.places = Places.new(_town.layout, _town)
	world.add_child(world.hud)
	world.add_child(world.sync)
	world.sync.world = world
	add_child_autofree(world)
	blob = Blob.new()
	blob.setup(1, true, Color.CORAL, "Mo", &"")
	world.add_child(blob)
	blob.set_physics_process(false)
	world.local_blob = blob
	world.blobs[1] = blob
	talk = TalkSync.new(world)
	for f in talk.book.favors.duplicate():       # Funde brauchen die echte Garage
		if f.goal == FavorData.Goal.FIND:
			talk.book.favors.erase(f)
	world.talk = talk
	world.add_child(talk)


func _npc(dialog: StringName, who := 0, at := Vector3(0, 0, -1.5)) -> String:
	var s := TalkSpot.new(dialog, "test/%s" % dialog, who)
	world.add_child(s)
	s.position = at
	return s.key


func _give(id: StringName) -> void:
	assert_true(blob.inventory.add(world.make_item(id)))


## Bis zur Frage blättern und antworten
func _until_choice(n: int) -> void:
	for i in 8:
		if talk.key_of(1) == "" or not talk.talks[talk.key_of(1)].beat.choices.is_empty():
			break
		talk.press()
	talk.pick(n)


func _finish() -> void:
	for i in 8:
		if talk.key_of(1) != "":
			talk.press()


func _types() -> Array:
	return Game.sim.take_events().map(func(e: Dictionary) -> StringName: return e.type)


func test_ansprechen_nur_in_reichweite_und_einer_nach_dem_anderen() -> void:
	var far := _npc(&"boat", 0, Vector3(0, 0, -9))
	talk.start(far)
	assert_eq(talk.key_of(1), "")
	var key := _npc(&"hedge", 1)
	talk.start(key)
	assert_eq(talk.key_of(1), key)
	assert_eq(talk.title_of(key), "Edna Trimble")
	assert_true(talk.partner_of(key).is_finite())
	talk._begin(1, far, [])
	assert_eq(talk.talks.size(), 1)
	talk.leave()
	assert_eq(talk.talks, {})
	assert_false(talk.partner_of(key).is_finite())


func test_wer_weggeht_beendet_das_gespraech() -> void:
	var key := _npc(&"boat")
	talk.start(key)
	blob.position = Vector3(0, 0, 20)
	talk._check = 0.0
	talk._process(0.3)
	assert_eq(talk.talks, {})


func test_bier_bringen() -> void:
	var key := _npc(&"surfer")
	talk.start(key)
	_until_choice(0)
	assert_eq(talk.book.state(&"kai_beer"), FavorBook.State.OPEN)
	assert_has(_types(), &"favor_open")
	_finish()
	assert_eq(talk.talks, {})
	talk.start(key)
	assert_eq(talk.talks[key].beat.choices, [], "ohne Bier keine Übergabe")
	_finish()
	_give(&"beer")
	talk.start(key)
	talk.pick(0)
	assert_eq(talk.book.state(&"kai_beer"), FavorBook.State.DONE)
	assert_eq(blob.inventory.count(), 0, "das Bier ist weg")
	assert_eq(world.spawned, [&"fan_frostbyte"] as Array[StringName], "der Lüfter steht daneben")
	assert_has(_types(), &"favor_done")
	_finish()
	talk.start(key)
	_finish()
	assert_eq(world.spawned.size(), 1, "Dank gibt es einmal")


func test_ablehnen_laesst_die_bitte_offen() -> void:
	var key := _npc(&"surfer")
	talk.start(key)
	_until_choice(1)
	_finish()
	assert_eq(talk.book.state(&"kai_beer"), FavorBook.State.NEW)


func test_schrauber_zeigen_und_behalten() -> void:
	var cash := Game.sim.ledger.cash
	talk.book.accept(&"landlock_door")
	_give(&"akkuschrauber_profi")
	talk.start(_npc(&"boat"))
	talk.pick(0)
	assert_eq(talk.book.state(&"landlock_door"), FavorBook.State.DONE)
	assert_eq(blob.inventory.count(), 1)
	assert_eq(Game.sim.ledger.cash, cash + 450.0)


func test_ausrichten_und_schrauber_bekommen() -> void:
	talk.book.accept(&"grumbel_peace")
	talk.start(_npc(&"band", 1))
	_finish()
	assert_eq(talk.book.state(&"grumbel_peace"), FavorBook.State.READY)
	talk.start(_npc(&"grumbler", 0, Vector3(1, 0, -1)))
	assert_eq(blob.inventory.all_items()[0].data.id, &"akkuschrauber_profi")
	assert_eq(talk.book.state(&"grumbel_peace"), FavorBook.State.DONE)


func test_kuchen_kaufen_und_die_enkelin_bewirbt_sich() -> void:
	var names := func() -> Array: return Game.sim.available_candidates().map(func(c: Dictionary) -> StringName: return c.id)
	var cash := Game.sim.ledger.cash
	var cafe := _npc(&"cafe_serve")
	talk.start(cafe)
	_until_choice(0)
	_finish()
	assert_eq(blob.inventory.all_items()[0].data.id, &"cake")
	assert_eq(Game.sim.ledger.cash, cash - ItemDB.get_item(&"cake").price)
	assert_does_not_have(names.call(), &"enkelin")
	talk.book.accept(&"edna_cake")
	talk.start(_npc(&"hedge", 1, Vector3(1, 0, -1)))
	talk.pick(0)
	assert_eq(blob.inventory.count(), 0)
	assert_has(names.call(), &"enkelin")


func test_kein_geld_oder_kein_platz_kein_kuchen() -> void:
	var cafe := _npc(&"cafe_serve")
	Game.sim.ledger.cash = 3.0
	talk.start(cafe)
	_until_choice(0)
	_finish()
	assert_eq(blob.inventory.count(), 0)
	assert_eq(Game.sim.ledger.cash, 3.0)
	Game.sim.ledger.cash = 500.0
	for i in Inventory.HOTBAR_SIZE:
		_give(&"water")
	talk.start(cafe)
	_until_choice(0)
	assert_eq(Game.sim.ledger.cash, 500.0)
	assert_eq(world.hud.said.size(), 1, "sagt, warum")


func test_spielstand_und_spaetes_beitreten() -> void:
	talk.book.accept(&"kai_beer", "Mo", 2)
	var saved: Variant = JSON.parse_string(JSON.stringify(talk.to_save()))
	talk.start(_npc(&"boat"))
	var sent := talk.snapshot()
	var late: TalkSync = autofree(TalkSync.new(world))
	late.apply_save(saved)
	assert_eq(late.book.state(&"kai_beer"), FavorBook.State.OPEN)
	late._life = null
	late.apply_snapshot(sent)
	assert_eq(late.talks.keys(), ["test/boat"])
	assert_eq(late.talks["test/boat"].beat.text, talk.talks["test/boat"].beat.text)
	late.apply_save(null)
	late.apply_snapshot(null)


func test_bedingungen_fuer_hinweise() -> void:
	assert_false(talk.holds(&"gibt_es_nicht"))
	assert_false(talk.holds(&"training"))
	talk.conditions[&"fund"] = func() -> bool: return true
	assert_true(talk.holds(&"fund"))


func test_telefon_und_karte_zeigen_offene_bitten() -> void:
	assert_eq(FavorViews.phone(world).open, [])
	assert_eq(FavorViews.marks(world), [] as Array[Dictionary])
	talk.book.accept(&"edna_cake")
	talk.book.accept(&"grumbel_peace")
	var view := FavorViews.phone(world)
	assert_eq(view.open.size(), 2)
	for row: Dictionary in view.open:
		assert_ne(row.dist_text, "", row.title)
	var marks := FavorViews.marks(world)
	assert_eq(marks.size(), 3, "Edna, das Café und die Band")
	assert_eq(marks.filter(func(m: Dictionary) -> bool: return m.pos == world.places.get_place(&"cafe").pos).size(), 1)
	_give(&"cake")
	assert_eq(FavorViews.marks(world).size(), 2, "mit Kuchen braucht man das Café nicht mehr")


# --- Untertitel ----------------------------------------------------------------------------------------

func _key(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	get_viewport().push_input(e)


func test_zahlen_antworten_und_lassen_die_hotbar_in_ruhe() -> void:
	var sub := Subtitles.new(talk)
	world.add_child(sub)
	talk._subtitles = sub
	_key("slot_3")
	assert_eq(blob.inventory.selected, 2, "ohne Gespräch schaltet die Hotbar")
	talk.start(_npc(&"surfer"))
	sub._process(0.01)
	assert_true(sub._card.visible)
	assert_eq(sub._name.text, "Kai Drywell")
	_key("slot_1")
	assert_eq(blob.inventory.selected, 2, "im Gespräch nicht")
	_key("interact")
	assert_eq(talk.talks.values()[0].beat.text, sub._beat.text)
	assert_eq(sub._shown, float(sub._text.get_total_character_count()), "erst den Satz zu Ende zeigen")
	for i in 6:
		_key("interact")
	assert_eq(sub._answers.get_child_count(), 2)
	_key("slot_2")
	sub._process(0.01)
	assert_eq(sub._text.text, talk.book.find(&"kai_beer").refused)
	_key("interact")
	_key("interact")
	assert_eq(talk.talks, {})
	sub._process(0.01)
	_key("slot_1")
	assert_eq(blob.inventory.selected, 0, "danach gehört die Taste wieder der Hotbar")
