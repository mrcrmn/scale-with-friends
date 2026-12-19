class_name WorldSaver
extends Node
## Spielstand der Welt: Simulation, Gegenstände, Racks, Kombi, Tore, Lieferungen, Inventare.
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
	enabled = Net.is_host() and (Args.save_name != "" or not (Args.smoke or Args.autotest))
	Game.sim_event.connect(func(e: Dictionary) -> void:
		if e.get("type", &"") == &"new_day":
			save())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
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
	for uid: int in world.props:
		var p: Prop = world.props[uid]
		if not is_instance_valid(p) or not p.is_inside_tree():
			continue
		list.append({"item": p.item.to_dict(), "xf": p.global_transform, "cut": p.cut_progress})
	var inv := inventories.duplicate(true)
	if world.local_blob:
		inv[HOST_KEY] = world.local_blob.inventory.to_dict()
	var d := Game.save_dict()
	d.world = {
		"props": list,
		"racks": world.sync.racks_dict(),
		"kombi": world.kombi.global_transform,
		"trunk": world.kombi.trunk_open,
		"rack_built": world.garage.rack.built,
		"doors": world.sync.doors_dict(),
		"next_uid": world._next_uid,
		"pickups": world._pickups,
		"deliveries": world.deliveries.pending.duplicate(),
		"inventories": inv,
		"layout": TownPlan.LAYOUT_VERSION,
	}
	d.summary = {"day": Game.sim.clock.day, "cash": Game.sim.ledger.cash}
	return d


## Rack vor dem ersten Abgleich mit der Simulation setzen (sonst fliegen die Server aus dem Pool).
func apply_rack(w: Dictionary) -> void:
	world.sync.apply_racks(w)


## Gegenstände, Kombi, Tor und Lieferungen (Host, bevor jemand beitritt).
func apply_world(w: Dictionary) -> void:
	world._next_uid = maxi(int(w.get("next_uid", 1)), world._next_uid)
	world._pickups = int(w.get("pickups", 0))
	# Spielstände vor Etappe 3: Ware in der alten Halle bzw. beim alten Händler zieht mit um
	var version := int(w.get("layout", 1))
	for e: Dictionary in w.get("props", []):
		var it := ItemInstance.from_dict(e.get("item", {}))
		if it == null or world.props.has(it.uid):
			continue
		world._next_uid = maxi(world._next_uid, it.uid)
		var p: Prop = world.create_prop(it, TownPlan.moved(e.get("xf", Transform3D()), version))
		p.cut_progress = float(e.get("cut", 0.0))
	var pending: Dictionary = w.get("deliveries", {})
	for uid: int in pending:
		var p: Prop = world.props.get(uid)
		if p:
			world.deliveries.remember(uid, int(pending[uid]))
			p.carriers_changed.connect(world._claim_delivery.bind(p))
	if w.has("kombi"):
		world.kombi.place(TownPlan.moved(w.kombi, version))
	world.kombi.set_trunk(bool(w.get("trunk", true)), true)
	world.garage.rack.set_built(bool(w.get("rack_built", true)))
	world.sync.apply_doors(w)
	inventories = (w.get("inventories", {}) as Dictionary).duplicate(true)


## Inventar des Hosts zurück in seine Taschen.
func apply_host_inventory() -> void:
	var d: Dictionary = inventories.get(HOST_KEY, {})
	inventories.erase(HOST_KEY)
	if not d.is_empty() and world.local_blob:
		world.local_blob.inventory.load_dict(d)
