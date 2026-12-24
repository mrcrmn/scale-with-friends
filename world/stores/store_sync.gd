class_name StoreSync
extends Node
## Einkaufen im Laden über das Netz: Der Host nimmt Ware aus dem Regal, kassiert und passt auf, dass nichts
## Unbezahltes hinausgeht. Bestand und Rechnung stehen in Game.sim.shelves und kommen mit dem Spielstand der
## Simulation zu allen; der Gegenstand selbst trägt in extra.unpaid den Laden, dem er noch gehört.
## Liegt als Kind „Stores“ unter der Welt, damit der Node-Pfad auf allen Rechnern gleich ist.

const REACH := 5.0               ## m vom Fach bzw. von der Kasse (Prüfung auf dem Host)
const WATCH_S := 0.2
const LOST_S := 8.0              ## s: Stück ist nirgends zu finden, dann steht es wieder im Regal
const LEFT_ALONE := 28.0         ## m: So weit sind alle weg, dann räumt der Verkäufer auf
const ALARM_GAP := 2.2

var world: Node
var stores := {}                 ## Laden → Store
var _watch := 0.0
var _missing := {}               ## uid → Sekunden, seit das Stück fehlt oder allein liegt
var _alarmed := {}               ## Laden → Zeit bis zum nächsten Alarm


func _init(w: Node) -> void:
	world = w
	name = "Stores"


func add(s: Store) -> void:
	stores[s.id] = s


func me() -> int:
	return Net.my_id()


## Entscheidet dieser Rechner (Host oder ohne Netz)?
func decides() -> bool:
	return not Net.is_online() or Net.is_host()


## Welche Ware ist das? Bei Kartons der Inhalt.
static func ware_of(it: ItemInstance) -> StringName:
	if it == null or it.data == null:
		return &""
	var crate := it.data as CrateData
	return crate.contents if crate and crate.contents != &"" else it.data.id


# --- Nehmen und zurückstellen ---------------------------------------------------------------------

func take(store: StringName, item: StringName) -> void:
	if decides():
		_serve(me(), store, item)
	else:
		_req_take.rpc_id(1, store, item)


@rpc("any_peer", "call_remote", "reliable")
func _req_take(store: StringName, item: StringName) -> void:
	if Net.is_host():
		_serve(multiplayer.get_remote_sender_id(), store, item)


func _serve(peer: int, store: StringName, item: StringName) -> void:
	var guest: Blob = world.blobs.get(peer)
	var s: Store = stores.get(store)
	if Game.sim == null or guest == null or s == null:
		return
	var bay := s.bay_for(item)
	if bay == null or bay.global_position.distance_to(guest.global_position) > REACH:
		return
	var it: ItemInstance = world.make_item(Deliveries.crate_for(item))
	if it == null:
		return
	var r: Dictionary = Game.sim.take_from_shelf(item, it.uid)
	if not r.ok:
		_tell(peer, r.reason)
		return
	it.extra.unpaid = store
	if it.data.is_small():
		world.sync.give_item(peer, it)
	else:
		var at := guest.global_position + Vector3.UP * 1.0 - Basis(Vector3.UP, guest.look_yaw).z * (Blob.RADIUS + it.data.size.z * 0.5 + 0.05)
		world.spawn_prop(it, Transform3D(Basis(Vector3.UP, guest.look_yaw), at))
		if peer == me():
			_hand_over(it.uid)
		else:
			_hand_over.rpc_id(peer, it.uid)
	world.sync.fx_all(&"sound", bay.to_global(Vector3(0, 1.0, 0.4)), ["pop", -8.0, 1.05])
	Game.send_state()


## Großes gleich in die Hände: Der Karton ist eben auf allen Rechnern entstanden.
@rpc("authority", "call_remote", "reliable")
func _hand_over(uid: int) -> void:
	var p: Prop = world.prop(uid)
	if p and world.local_blob:
		world.local_blob.pick_up(p)


func put_back(uid: int) -> void:
	if decides():
		_host_back(me(), uid)
	else:
		_req_back.rpc_id(1, uid)


@rpc("any_peer", "call_remote", "reliable")
func _req_back(uid: int) -> void:
	if Net.is_host():
		_host_back(multiplayer.get_remote_sender_id(), uid)


func _host_back(peer: int, uid: int) -> void:
	var guest: Blob = world.blobs.get(peer)
	if Game.sim == null or guest == null or not Game.sim.shelves.cart.has(uid):
		return
	var line: Dictionary = Game.sim.shelves.cart[uid]
	var s: Store = stores.get(line.store)
	var bay := s.bay_for(line.item) if s else null
	if bay == null or bay.global_position.distance_to(guest.global_position) > REACH:
		return
	world.sync.fx_all(&"sound", bay.to_global(Vector3(0, 1.0, 0.4)), ["drop", -10.0, 1.1])
	_restock(uid)


## Host: Stück aus der Welt und aus allen Taschen nehmen und wieder ins Regal stellen.
func _restock(uid: int) -> void:
	_missing.erase(uid)
	var p: Prop = world.prop(uid)
	if p:
		world.remove_prop(p)
	_forget(uid)
	if Net.is_online():
		_forget.rpc(uid)
	Game.sim.put_back(uid)
	Game.send_state()


@rpc("authority", "call_remote", "reliable")
func _forget(uid: int) -> void:
	if world.local_blob:
		world.local_blob.inventory.remove_uid(uid)


# --- Bezahlen -------------------------------------------------------------------------------------

func pay(store: StringName) -> void:
	if decides():
		_checkout(me(), store)
	else:
		_req_pay.rpc_id(1, store)


@rpc("any_peer", "call_remote", "reliable")
func _req_pay(store: StringName) -> void:
	if Net.is_host():
		_checkout(multiplayer.get_remote_sender_id(), store)


func _checkout(peer: int, store: StringName) -> void:
	var guest: Blob = world.blobs.get(peer)
	var s: Store = stores.get(store)
	if Game.sim == null or guest == null or s == null or s.till.global_position.distance_to(guest.global_position) > REACH:
		return
	var r: Dictionary = Game.sim.pay_store(store)
	if not r.ok:
		_tell(peer, r.reason)
		return
	_paid(store, r.uids, r.total)
	if Net.is_online():
		_paid.rpc(store, r.uids, r.total)
	Game.send_state()


## Bei allen: Die Anhänger verschwinden, die Ware gehört jetzt der Firma.
@rpc("authority", "call_remote", "reliable")
func _paid(store: StringName, uids: Array, total: float) -> void:
	for uid: int in uids:
		_missing.erase(uid)
		var p: Prop = world.prop(uid)
		if p:
			p.item.extra.erase("unpaid")
			p.show_unpaid()
		var own: ItemInstance = world.local_blob.inventory.find_uid(uid) if world.local_blob else null
		if own:
			own.extra.erase("unpaid")
			world.local_blob.inventory.changed.emit()
	var s: Store = stores.get(store)
	if s:
		Sfx.play("ui_cash", s.till.to_global(Vector3(0, 1.1, 0)), 0.0, 1.0)
	if world.hud:
		world.hud.toast(tr("Paid %s at %s. Have a nice bubble!") % [Fmt.money(total), StoreShelf.title(store)], UiKit.MINT)


# --- Aufpassen ------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not decides() or Game.sim == null:
		return
	for id: StringName in _alarmed.keys():
		_alarmed[id] -= delta
		if _alarmed[id] <= 0.0:
			_alarmed.erase(id)
	_watch += delta
	if _watch < WATCH_S:
		return
	_look_around(_watch)
	_watch = 0.0


func _look_around(passed: float) -> void:
	var cart: Dictionary = Game.sim.shelves.cart
	for uid: int in _missing.keys():
		if not cart.has(uid):
			_missing.erase(uid)
	for uid: int in cart.keys():
		var s: Store = stores.get(cart[uid].store)
		var where := find(uid)
		if s == null or where.is_empty():
			_wait(uid, passed)               # gerade unterwegs zum Gast, oder verloren
			continue
		var p := s.to_local(where.pos)
		if not s.plan.holds(p):
			_ring(s, int(where.peer), tr("Nice try. It is back on the shelf."))
			_restock(uid)
		elif s.plan.at_gate(p):
			_missing.erase(uid)
			_ring(s, int(where.peer), tr("That is not paid yet. The register is inside."))
		elif int(where.peer) == 0 and _deserted(s):
			_wait(uid, passed)
		else:
			_missing.erase(uid)


func _wait(uid: int, passed: float) -> void:
	_missing[uid] = float(_missing.get(uid, 0.0)) + passed
	if _missing[uid] > LOST_S:
		_restock(uid)


func _deserted(s: Store) -> bool:
	for b: Blob in world.blobs.values():
		if is_instance_valid(b) and b.global_position.distance_to(s.global_position) < LEFT_ALONE:
			return false
	return true


## Wo ist das Stück? {"pos", "peer"} (0 = liegt herum), leer = nirgends.
func find(uid: int) -> Dictionary:
	var p: Prop = world.prop(uid)
	if p:
		var by := 0
		for id: int in p.holds:
			by = id
		return {"pos": p.global_position, "peer": by}
	for peer: int in world.blobs:
		var b: Blob = world.blobs[peer]
		if not is_instance_valid(b):
			continue
		var has := b.inventory.find_uid(uid) != null if peer == me() else holds_uid(world.saver.inventory_for(peer), uid)
		if has:
			return {"pos": b.global_position, "peer": peer}
	return {}


static func holds_uid(inv: Dictionary, uid: int) -> bool:
	for e: Variant in ((inv.get("hotbar", []) as Array) + (inv.get("backpack", []) as Array)):
		if e is Dictionary and int((e as Dictionary).get("uid", 0)) == uid:
			return true
	return false


## Inventar (Inventory.to_dict) ohne Unbezahltes, für Spielstand und Rückkehrer
static func paid_only(inv: Dictionary) -> Dictionary:
	var out := inv.duplicate(true)
	if out.get("hotbar") is Array:
		out.hotbar = (out.hotbar as Array).map(func(e: Variant) -> Variant: return {} if _owes(e) else e)
	if out.get("backpack") is Array:
		out.backpack = (out.backpack as Array).filter(func(e: Variant) -> bool: return not _owes(e))
	return out


static func _owes(e: Variant) -> bool:
	return e is Dictionary and ((e as Dictionary).get("extra", {}) as Dictionary).get("unpaid", &"") != &""


func _ring(s: Store, peer: int, text: String) -> void:
	if _alarmed.has(s.id):
		return
	_alarmed[s.id] = ALARM_GAP
	s.alarm()
	if Net.is_online():
		_rings.rpc(s.id)
	if peer != 0:
		_tell(peer, text)


@rpc("authority", "call_remote", "reliable")
func _rings(store: StringName) -> void:
	var s: Store = stores.get(store)
	if s:
		s.alarm()


func _tell(peer: int, text: String) -> void:
	if peer == me():
		_told(text)
	else:
		_told.rpc_id(peer, text)


@rpc("authority", "call_remote", "reliable")
func _told(text: String) -> void:
	Sfx.play("ui_deny", null, -4.0)
	if world.hud:
		world.hud.toast(tr(text), Palette.ZONE)
