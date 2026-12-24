class_name FishingCheck
extends Node
## --fishingtest: Der Gast leiht am Seesteg eine Rute, fängt einen Fisch vom Steg, setzt sich mit dem Host ins
## Boot, der ihm beim Schwertfisch den Kescher hält, und verkauft beides. Exit-Code 0/1.
## show() stellt die Lagen für --fishing her.

const TIMEOUT := 70.0
const LOADING := 90.0
const LAKE := 1                  ## Nummer des Seestegs in HarborPlan.docks()

var world: Node
var _t := 0.0
var _alone := true
var _over := false
var _step := "Start"
var _said := {}


func _init(w: Node) -> void:
	world = w
	name = "FishingCheck"


func _ready() -> void:
	if Net.is_host():
		_host.call_deferred()
	else:
		_guest.call_deferred()


func _process(delta: float) -> void:
	_t += delta
	if _t > (LOADING if _alone else TIMEOUT) and not _over:
		var h: RodHand = world.fishing.hand
		_finish(false, "Zeitüberschreitung bei „%s“ (Phase %s)" % [_step, h.angler.phase if h else null])


# --- Hinstellen (auch für --fishing) ---------------------------------------------------------------

static func to_stand(w: Node) -> void:
	var s: Node3D = w.fishing.stands[LAKE]
	GigCheck.go(w, s.to_global(Vector3(0.1, 0.05, -1.7)), s.to_global(Vector3(0.0, 1.0, 0)))


static func to_market(w: Node) -> void:
	var m: Node3D = w.fishing.markets[LAKE]
	GigCheck.go(w, m.to_global(Vector3(0.35, 0.05, -1.6)), m.to_global(Vector3(0.3, 1.0, 0)))


## Ans Ende des Seestegs, Blick auf den See
static func to_pier(w: Node) -> void:
	var at := Vector3(HarborPlan.LAKE.x + 16.4, HarborPlan.DECK + 0.05, HarborPlan.LAKE.y - 1.2)
	GigCheck.go(w, at, at + Vector3(12.0, 0.4, -1.0))


## Schlauchboot vom Seesteg an die nächste gute Stelle legen
static func boat_out(w: Node, off := 12.0) -> Boat:
	var boat := BoatDemo.pick(w.boats.boats, "dinghy2")
	var home := HarborPlan.LAKE
	var best: Dictionary = {}
	for s: Dictionary in w.fishing.spots():
		if not s.river and (best.is_empty() or s.pos.distance_to(home) < (best.pos as Vector2).distance_to(home)):
			best = s
	var spot: Vector2 = best.pos if not best.is_empty() else home + Vector2(80, 0)
	var way := (home - spot).normalized()
	var at := spot + way * off
	boat.wake_up()
	boat.place(Transform3D(Basis(Vector3.UP, atan2(way.x, way.y)), Vector3(at.x, ValleyLayout.WATER_LEVEL + 0.05, at.y)))
	return boat


static func give(w: Node, id: StringName, kg := 0.0) -> void:
	var it: ItemInstance = w.make_item(id)
	if kg > 0.0:
		it.extra["kg"] = kg
	w.local_blob.inventory.add(it)


static func hold_rod(w: Node) -> void:
	var inv: Inventory = w.local_blob.inventory
	if not inv.has_tool(&"rod"):
		give(w, FishingSync.ROD)
	for i in inv.hotbar.size():
		if RodHold.holds(inv.hotbar[i]):
			inv.select(i)


## --fishing <ort>[:<fisch|stufe|bot>[,out][,quick]]: ort = stand, market, pier, boat oder spot;
## quick: Der Fisch ist schon fast müde
static func show(w: Node, option: String) -> void:
	var tree := w.get_tree()
	while w.fishing.hand == null:
		await tree.process_frame
	var place := option.get_slice(":", 0)
	var more := option.get_slice(":", 1).split(",") if option.contains(":") else PackedStringArray()
	match place:
		"stand":
			to_stand(w)
			return
		"market":
			give(w, &"cache_cod", 2.2)
			give(w, &"phishing_pike", 8.0)
			give(w, &"quantum_koi", 6.0)
			to_market(w)
		"boat", "spot":
			var boat := boat_out(w, 12.0 if place == "boat" else 45.0)
			await tree.create_timer(0.3).timeout
			w.boats.request_seat(boat.index, 0)
			hold_rod(w)
			await tree.create_timer(0.6).timeout
		_:
			to_pier(w)
			hold_rod(w)
	if more.is_empty():
		return
	w.fishing.hurry = true
	var what := StringName(more[0])
	for i in FishRarity.NAMES.size():
		if FishRarity.NAMES[i].to_lower() == more[0].to_lower():
			for f in FishBook.fish():
				if f.rarity == i and not f.junk:
					what = f.id
	if FishBook.find(what):
		w.fishing.force = what
	if more.has("out"):
		w.add_child(FishingView.new(w))
	var bot := AnglerBot.new(w.fishing.hand, 0.95, 99)
	bot.quick = more.has("quick")
	w.fishing.add_child(bot)


# --- Host -----------------------------------------------------------------------------------------

func _host() -> void:
	_step = "auf den Gast warten"
	if not await _until(func() -> bool: return _said.has("da")):
		return
	_alone = false
	_t = 0.0
	Game.sim.clock.hours = 13.0
	Game.send_state()
	var f: FishingSync = world.fishing
	f.hurry = true
	f.force = &"cache_cod"
	_say("los", true)
	_step = "Gast fängt am Steg"
	if not await _until(func() -> bool: return f.book().total() == 1 and _find(&"cache_cod") != null):
		return
	var cod := _find(&"cache_cod")
	if f.stock[LAKE] != FishingSync.RODS - 1 or f.book().entry(&"cache_cod").get("n", 0) != 1:
		_finish(false, "Ständer %s, Fangbuch %s" % [f.stock, f.book().to_dict()])
		return
	print("FISHINGTEST Host: %s, %s vom Steg" % [cod.data.display_name, FishText.kg(FishingSync.weight_of(cod.item))])
	_step = "ins Boot"
	f.force = &"password_swordfish"
	var boat := BoatDemo.pick(world.boats.boats, "dinghy2")
	world.boats.request_seat(boat.index, 0)
	_say("boot", boat.index)
	_step = "Gast am Schwertfisch"
	if not await _until(func() -> bool: return f.hand.net_friend() != 0):
		return
	if boat.tug.length() <= 1.0:
		_finish(false, "Der Fisch zieht nicht am Boot")
		return
	await _wait(0.5)
	if not f.hand.net_key():
		_finish(false, "Kescher halten geht nicht")
		return
	_step = "Schwertfisch an Bord"
	if not await _until(func() -> bool: return f.book().total() == 2 and _find(&"password_swordfish") != null):
		return
	await _wait(0.4)
	var sword := _find(&"password_swordfish")
	if not world.boats.stowed.has(sword.uid()) or boat.to_local(sword.global_position).length() > 2.5:
		_finish(false, "Schwertfisch liegt nicht im Boot: %s" % boat.to_local(sword.global_position))
		return
	_say("verkaufen", true)
	_step = "Gast verkauft"
	if not await _until(func() -> bool: return _paid() > 0.0):
		return
	await _wait(0.4)
	var want := f.book().sold_today(Game.sim.clock.day, 13.0)
	if want != 2 or f.fish_around() != 0 or absf(_paid() - Game.sim.gigs.total()) > 0.01 or _paid() < 150.0 or _paid() > 350.0:
		_finish(false, "verkauft %d, übrig %d, Lohn %.0f €, Beiträge %s" % [want, f.fish_around(), _paid(), Game.sim.gigs.earners()])
		return
	_step = "Rute zurück"
	if not await _until(func() -> bool: return _said.has("fertig") and f.stock[LAKE] == FishingSync.RODS):
		return
	_finish(true, "Host: zwei Fische für %.0f € verkauft, Rute zurück" % _paid())


func _find(id: StringName) -> Prop:
	for p: Prop in world.all_props():
		if p.data.id == id:
			return p
	return null


func _paid() -> float:
	var sum := 0.0
	for e: Dictionary in Game.sim.ledger.entries:
		if e.category == GigBoard.CATEGORY:
			sum += float(e.amount)
	return sum


# --- Gast -----------------------------------------------------------------------------------------

func _guest() -> void:
	_step = "Snapshot"
	if not await _until(func() -> bool: return world.sync.has_snapshot and world.local_blob != null and world.fishing.hand != null and Game.sim != null):
		return
	_alone = false
	_t = 0.0
	var f: FishingSync = world.fishing
	var inv: Inventory = world.local_blob.inventory
	_say("da", true)
	if not await _until(func() -> bool: return _said.has("los")):
		return
	_step = "Rute leihen"
	f.ask_rod(LAKE)                                    # viel zu weit weg
	await _wait(0.6)
	if inv.has_tool(&"rod"):
		_finish(false, "Rute quer durchs Tal bekommen")
		return
	to_stand(world)
	await _wait(0.5)
	f.stands[LAKE].interact(world.local_blob)
	if not await _until(func() -> bool: return inv.has_tool(&"rod")):
		return
	hold_rod(world)
	_step = "vom Steg angeln"
	to_pier(world)
	await _wait(0.6)
	f.add_child(AnglerBot.new(f.hand, 1.0))
	if not await _until(func() -> bool: return _find(&"cache_cod") != null):
		return
	await _wait(0.5)
	var cod := _find(&"cache_cod")
	if cod.global_position.distance_to(world.local_blob.global_position) > 3.0:
		_finish(false, "Kabeljau liegt weit weg: %s" % cod.global_position)
		return
	world.local_blob.focus = cod
	world.local_blob.interact()
	if not await _until(func() -> bool: return _find(&"cache_cod") == null and _pocket() == 1):
		return
	_step = "ins Boot"
	if not await _until(func() -> bool: return _said.has("boot")):
		return
	world.boats.request_seat(int(_said.boot), 1)
	if not await _until(func() -> bool: return world.local_blob.aboard.active()):
		return
	hold_rod(world)
	await _wait(0.6)
	_step = "Schwertfisch drillen"
	var bot := AnglerBot.new(f.hand, 1.0)
	bot.nets = false
	f.add_child(bot)
	if not await _until(func() -> bool: return f.hand.angler.phase == Angler.Phase.FIGHT):
		return
	await _wait(0.8)
	f.hand.angler.fight.energy = 0.0                   # sonst dauert es eine halbe Minute
	f.hand.angler.fight.distance = 3.0
	if not await _until(func() -> bool: return _said.has("verkaufen")):
		return
	_step = "verkaufen"
	world.boats.request_seat(-1, -1)
	if not await _until(func() -> bool: return not world.local_blob.aboard.active()):
		return
	to_market(world)
	await _wait(1.2)
	var market: FishMarket = f.markets[LAKE]
	print("FISHINGTEST Gast: „%s“" % market.interaction_prompt(world.local_blob))
	market.interact(world.local_blob)
	if not await _until(func() -> bool: return _pocket() == 0):
		return
	_step = "Rute zurückstellen"
	to_stand(world)
	hold_rod(world)
	await _wait(0.4)
	f.stands[LAKE].interact(world.local_blob)
	if not await _until(func() -> bool: return not inv.has_tool(&"rod") and f.stock[LAKE] == FishingSync.RODS):
		return
	_say("fertig", true)
	_finish(true, "Gast: geliehen, vom Steg und im Boot gefangen, verkauft, zurückgestellt")


func _pocket() -> int:
	var n := 0
	for it: ItemInstance in world.local_blob.inventory.hotbar:
		n += int(it != null and it.data is FishData)
	return n


# --- Gemeinsames ----------------------------------------------------------------------------------

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _say(what: String, value: Variant) -> void:
	_heard.rpc(what, value)


@rpc("any_peer", "call_remote", "reliable")
func _heard(what: String, value: Variant) -> void:
	_said[what] = value


func _until(ready: Callable) -> bool:
	while not ready.call():
		if _over:
			return false
		await get_tree().process_frame
	return not _over


func _finish(ok: bool, text: String) -> void:
	if _over:
		return
	_over = true
	print("FISHINGTEST %s: %s" % ["ok" if ok else "FEHLER", text])
	await get_tree().create_timer(0.5).timeout
	get_tree().quit(0 if ok else 1)
