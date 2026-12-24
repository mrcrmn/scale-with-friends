class_name WorldSaver
extends Node
## Spielstand der Welt: Simulation, Gegenstände, Racks, Van, Tore, Lieferungen, Inventare.
## Nur der Host speichert, automatisch bei jedem neuen Spieltag und beim Beenden.
## Gäste schicken ihr Inventar bei jeder Änderung; der Host merkt es sich unter ihrem
## Namen und gibt es zurück, wenn sie (auch nach dem Laden) wieder beitreten.

const HOST_KEY := "@host"
const KEEP := 5                 ## so viele automatisch benannte Spielstände bleiben
const INV_RATE := 1.0           ## Gast: Inventar höchstens so oft schicken (Sekunden)
const MAX_INV_BYTES := 32768    ## größere Inventare vom Gast werden ignoriert

var world: Node
var enabled := false            ## Host speichert (im Smoke- und Ablauf-Test nur mit --save)
var inventories := {}           ## Spielername → Inventar-Dict
var _inv_dirty := false
var _inv_t := 0.0
var _watched: Inventory


func _init(w: Node) -> void:
	world = w
	name = "Saver"


func _ready() -> void:
	enabled = Net.is_host() and (Args.save_name != "" or not (Args.smoke or Args.autotest or Args.board_test or Args.pitch_test or Args.bar_test or Args.sleep_test or Args.pool_test or Args.archery_test or Args.store_test or Args.curling_test or Args.stack_test or Args.boat_test or Args.pizza_test or Args.fishing_test or Args.taxi_test))
	Game.sim_event.connect(func(e: Dictionary) -> void:
		if e.get("type", &"") == &"new_day" and not world.sleep.dreaming():   # im Schlaf erst beim Aufwachen
			save())


func _notification(what: int) -> void:
	# Beim Laden geschlossen: Die halb aufgebaute Welt darf den Spielstand nicht überschreiben
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not BuildPulse.running():
		save()


func _process(delta: float) -> void:
	if Net.is_host():
		return
	var b: Blob = world.local_blob
	if b and b.inventory != _watched:
		_watched = b.inventory
		_watched.changed.connect(func() -> void: _inv_dirty = true)
		_inv_dirty = true
	_inv_t -= delta
	if _inv_dirty and _inv_t <= 0.0 and _watched:
		_inv_dirty = false
		_inv_t = INV_RATE
		_req_inventory.rpc_id(1, _watched.to_dict())


## Host: Inventar eines Gastes merken (nur zum Zurückgeben, es wird nichts daraus erzeugt).
@rpc("any_peer", "call_remote", "reliable")
func _req_inventory(d: Variant) -> void:
	if not multiplayer.is_server() or not (d is Dictionary):
		return
	if var_to_bytes(d).size() > MAX_INV_BYTES:
		return
	var id := multiplayer.get_remote_sender_id()
	inventories[Net.player_name(id)] = d


## Host: gemerktes Inventar für einen (wieder) beitretenden Spieler.
func inventory_for(id: int) -> Dictionary:
	return inventories.get(Net.player_name(id), {})


## Dasselbe zum Zurückgeben: ohne Stifte, die inzwischen wieder auf ihrer Ablage liegen, und ohne Ware,
## die noch dem Laden gehört.
func returned_inventory(id: int) -> Dictionary:
	return world.boards.clean_inventory(StoreSync.paid_only(inventory_for(id)))


func save() -> bool:
	if not enabled or Game.sim == null or Game.mirror:
		return false
	if Game.save_name == "":
		Game.save_name = SaveGame.new_name()
	var ok := SaveGame.write(Game.save_name, capture())
	if ok:
		SaveGame.prune(KEEP)
	print("SAVE %s: %s" % [Game.save_name, "gespeichert" if ok else "fehlgeschlagen"])
	return ok


func capture() -> Dictionary:
	var list := []
	for p: Prop in world.all_props():
		if p.is_inside_tree() and not p.is_unpaid():   # Unbezahltes steht nach dem Laden wieder im Regal
			list.append({"item": p.item.to_dict(), "xf": p.global_transform, "cut": p.cut_progress})
	var inv := inventories.duplicate(true)
	if world.local_blob:
		inv[HOST_KEY] = world.local_blob.inventory.to_dict()
	for who: String in inv:
		inv[who] = StoreSync.paid_only(inv[who])
	var d := Game.save_dict()
	d.world = {
		"props": list,
		"racks": world.sync.racks_dict(),
		"van": world.van.global_transform,
		"panels": world.van.panels.duplicate(),
		"rack_built": world.garage.rack.built,
		"doors": world.sync.doors_dict(),
		"next_uid": world._next_uid,
		"deliveries": world.deliveries.pending.duplicate(),
		"courier": world.courier.to_save(),
		"inventories": inv,
		"layout": TownPlan.LAYOUT_VERSION,
		"boards": world.pitch.original(world.boards.state()),
		"cords": world.cords.to_save(),
		"jump": world.jump.board.to_dict(),
		"finds": world.finds.to_save(),
		"house": world.house_sync.snapshot(),
		"wreck": world.wreck.to_save(),
		"talk": world.talk.to_save(),
		"darts": world.darts.to_save(),
		"damage": world.damage.to_save(),
		"archery": world.archery.book.to_dict(),
		"curling": world.curling.board.to_dict(),
		"stack": world.stack.to_save(),
		"boats": world.boats.to_save(),
	}
	d.summary = {"day": Game.sim.clock.day, "cash": Game.sim.ledger.cash}
	return d


## Rack vor dem ersten Abgleich mit der Simulation setzen (sonst fliegen die Server aus dem Pool).
func apply_rack(w: Dictionary) -> void:
	world.sync.apply_racks(w)


## Lage und Klappen des Autos aus einem Spielstand. Ältere Stände kennen nur den Kombi.
static func van_from(w: Dictionary) -> Dictionary:
	var out := {"panels": w.get("panels", [bool(w.get("trunk", true)), false, false])}
	var xf: Variant = w.get("van", w.get("kombi"))
	if xf is Transform3D:
		out.xf = xf
	return out


## Der Ladeboden des Vans liegt höher als der des alten Kombis: dessen Ladung mit anheben.
static func _lifted(xf: Transform3D, w: Dictionary) -> Transform3D:
	if w.has("van") or not (w.get("kombi") is Transform3D):
		return xf
	var lp: Vector3 = (w.kombi as Transform3D).affine_inverse() * xf.origin
	if absf(lp.x) < 0.8 and lp.y > 0.45 and lp.y < 1.75 and lp.z > 0.3 and lp.z < 2.3:
		xf.origin += Vector3.UP * (VanBody.CARGO_FLOOR - 0.5 + 0.02)
	return xf


## Gegenstände, Van, Tor und Lieferungen (Host, bevor jemand beitritt).
func apply_world(w: Dictionary) -> void:
	world._next_uid = maxi(int(w.get("next_uid", 1)), world._next_uid)
	world.boards.apply_state(w.get("boards"))   # vor den Gegenständen: Nur ausgegebene Stifte zählen
	# Spielstände vor Etappe 3: Ware in der alten Halle bzw. beim alten Händler zieht mit um
	var version := int(w.get("layout", 1))
	var car := van_from(w)
	# Ältere Karte: alles auf den heutigen Boden heben, Van notfalls auf die nächste Straße
	var move := LayoutMigration.new(world.valley, world.town, version, car.get("xf"))
	for e: Dictionary in w.get("props", []):
		var it := ItemInstance.from_dict(e.get("item", {}))
		if it == null or world.props.has(it.uid) or not world.boards.is_real(e.item):
			continue
		world._next_uid = maxi(world._next_uid, it.uid)
		var p: Prop = world.create_prop(it, move.prop_place(_lifted(e.get("xf", Transform3D()), w)))
		p.cut_progress = float(e.get("cut", 0.0))
	var pending: Dictionary = w.get("deliveries", {})
	for uid: int in pending:
		var p: Prop = world.props.get(uid)
		if p:
			world.deliveries.remember(uid, int(pending[uid]))
			p.carriers_changed.connect(world.claim_delivery.bind(p))
		elif Game.sim:
			# Ältere Spielstände: Eingestecktes Werkzeug galt weiter als „vor der Tür“
			Game.sim.collect_order(int(pending[uid]))
	if car.has("xf"):
		world.van.place(move.van_place())
	world.van.apply_panels(car.panels)
	world.garage.rack.set_built(bool(w.get("rack_built", true)))
	world.cords.apply_save(w.get("cords"))
	world.jump.apply_board(w.get("jump"))
	world.house_sync.apply_snapshot(w.get("house"))
	world.wreck.apply_save(w.get("wreck"))
	world.talk.apply_save(w.get("talk"))
	world.darts.apply_save(w.get("darts"))
	world.damage.apply_save(w.get("damage"))
	world.archery.apply_book(w.get("archery"))
	world.curling.apply_save(w.get("curling"))
	world.stack.apply_save(w.get("stack"))
	world.boats.apply_save(w.get("boats"))
	world.sync.apply_doors(w)
	world.courier.apply_save(w.get("courier"))   # nach Van und Gegenständen: sucht freie Plätze
	inventories = (w.get("inventories", {}) as Dictionary).duplicate(true)


## Inventar des Hosts zurück in seine Taschen.
func apply_host_inventory() -> void:
	var d: Dictionary = inventories.get(HOST_KEY, {})
	inventories.erase(HOST_KEY)
	if not d.is_empty() and world.local_blob:
		world.local_blob.inventory.load_dict(world.boards.clean_inventory(d))
