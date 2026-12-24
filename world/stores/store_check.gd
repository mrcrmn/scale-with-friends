class_name StoreCheck
extends Node
## --storetest: Host und Gast im Laden. Beide nehmen Karten aus dem Regal, der Gast darf Unbezahltes weder
## öffnen noch hinaustragen: An der Schranke piept es, draußen steht es wieder im Regal. Dann stellt er
## zurück, nimmt neu, und einer bezahlt für beide. Zum Schluss kauft er im Baumarkt Werkzeug für die Hotbar,
## auch das kommt unbezahlt nicht hinaus. Exit-Code 0/1.

const TIMEOUT := 25.0
const LOADING := 90.0
const CARD := &"gpu_verdia"
const TOOL := &"cuttermesser"

var world: Node
var _t := 0.0
var _alone := true                 ## bis der Gast da ist
var _over := false
var _step := "Start"
var _said := {}


func _init(w: Node) -> void:
	world = w
	name = "StoreCheck"


func _ready() -> void:
	if Net.is_host():
		_host.call_deferred()
	else:
		_guest.call_deferred()


func _process(delta: float) -> void:
	_t += delta
	if _t > (LOADING if _alone else TIMEOUT) and not _over:
		var b: Blob = world.local_blob
		_finish(false, "Zeitüberschreitung bei „%s“ (trägt %s, Korb %s, Regal %d)" % [_step, b.carried if b else null, _cart(), _left(CARD)])


func _store(id: StringName) -> Store:
	return world.stores.stores.get(id)


func _cart() -> Dictionary:
	return Game.sim.shelves.cart


func _left(item: StringName) -> int:
	return int(Game.sim.store_offer(item).get("stock", -99))


## Eigenen Blob im Laden hinstellen (Raumsystem); out schaut er zur Straße
func _go(id: StringName, at: Vector3, out := false) -> void:
	var b: Blob = world.local_blob
	b.velocity = Vector3.ZERO
	b.global_position = _store(id).to_global(at + Vector3.UP * (StorePlan.FLOOR + 0.03))
	b.look_yaw = _store(id).global_rotation.y + (PI if out else 0.0)
	b.reset_physics_interpolation()
	if b.carried:                       # sonst bliebe der Karton an den Regalen hängen
		b.carried.linear_velocity = Vector3.ZERO
		b.carried.global_position = b.global_position + Vector3.UP * 1.0 - Basis(Vector3.UP, b.look_yaw).z * 0.8


func _to_bay(id: StringName, item: StringName) -> StoreBay:
	var bay := _store(id).bay_for(item)
	_go(id, bay.position + bay.basis.z * (float(bay.plan.z1) + 1.0) - Vector3.UP * bay.position.y)
	return bay


func _to_till(id: StringName) -> void:
	var till := _store(id).till
	_go(id, till.position + till.basis.z * 1.3 - Vector3.UP * till.position.y)


# --- Host ----------------------------------------------------------------------------------

func _host() -> void:
	_step = "auf den Gast warten"
	if not await _until(func() -> bool: return _said.has("da")):
		return
	_alone = false
	_t = 0.0
	var full := _left(CARD)
	_step = "Gast nimmt eine Karte"
	if not await _until(func() -> bool: return _cart().size() == 1):
		return
	if _left(CARD) != full - 1:
		_finish(false, "Regal: %d statt %d" % [_left(CARD), full - 1])
		return
	_step = "Gast klaut"
	if not await _until(func() -> bool: return _said.has("draußen")):
		return
	if not _cart().is_empty() or _left(CARD) != full:
		_finish(false, "Gestohlenes steht nicht wieder im Regal: %s, %d" % [_cart(), _left(CARD)])
		return
	_step = "Gast stellt zurück und nimmt neu"
	if not await _until(func() -> bool: return _said.has("zurück")):
		return
	if not _cart().is_empty() or _left(CARD) != full:
		_finish(false, "Zurückgestelltes fehlt: %s, %d" % [_cart(), _left(CARD)])
		return
	_step = "Host nimmt auch etwas"
	var bay := _to_bay(StoreShelf.BLITZBYTE, CARD)
	await _wait(0.4)
	bay.interact(world.local_blob)
	if not await _until(func() -> bool: return world.local_blob.carried != null and _cart().size() == 1):
		return
	var kept := StoreSync.paid_only(world.local_blob.inventory.to_dict())
	var saved: Dictionary = world.saver.capture()
	if (saved.world.props as Array).any(func(e: Dictionary) -> bool: return (e.item as Dictionary).get("extra", {}).has("unpaid")) or kept.hotbar.size() != 6:
		_finish(false, "Unbezahltes steht im Spielstand")
		return
	# Aus dem Weg: Der Gast springt gleich vom Regal zur Kasse, das schlüge dem Host sonst die Karte aus den Händen
	_go(StoreShelf.BLITZBYTE, Vector3(4.0, 0, -1.6))
	await _wait(0.4)
	_say("host hat", true)
	_step = "Gast bezahlt für beide"
	var cash: float = Game.sim.ledger.cash
	if not await _until(func() -> bool: return _said.has("bezahlt")):
		return
	if not _cart().is_empty() or world.local_blob.carried == null or world.local_blob.carried.is_unpaid() or _left(CARD) != full - 2:
		_finish(false, "nach dem Bezahlen: %s, Regal %d" % [_cart(), _left(CARD)])
		return
	var paid: float = cash - Game.sim.ledger.cash
	var want := StoreShelf.price(Game.sim.store_offer(CARD)) * 2.0
	if absf(paid - want) > want * 0.02:
		_finish(false, "%.0f € abgebucht statt %.0f €" % [paid, want])
		return
	_step = "Gast kauft Werkzeug"
	_t = 0.0
	if not await _until(func() -> bool: return _said.has("fertig")):
		return
	_finish(true, "Host: zwei Karten für %.0f € bezahlt, Regal %d" % [paid, _left(CARD)])


# --- Gast ----------------------------------------------------------------------------------

func _guest() -> void:
	_step = "Snapshot"
	if not await _until(func() -> bool: return world.sync.has_snapshot and world.local_blob != null):
		return
	_alone = false
	_t = 0.0
	var b: Blob = world.local_blob
	var shop := _store(StoreShelf.BLITZBYTE)
	_step = "quer durch den Laden greifen"
	_go(shop.id, Vector3(4.0, 0, -1.6))
	_say("da", true)
	world.stores.take(shop.id, CARD)            # zu weit weg
	world.stores.take(shop.id, &"quatsch")
	world.stores.pay(shop.id)
	world.stores.put_back(123456)
	await _wait(0.8)
	if b.carried or not _cart().is_empty():
		_finish(false, "Ware quer durch den Raum bekommen")
		return
	_step = "nehmen"
	var p := await _grab()
	if p == null:
		return
	world.open_crate(p)                         # Unbezahltes bleibt zu
	await _wait(0.6)
	if not is_instance_valid(p) or b.carried != p:
		_finish(false, "unbezahlter Karton ließ sich öffnen")
		return
	_step = "Schranke"
	_go(shop.id, Vector3(0, 0, -2.0), true)
	if not await _until(func() -> bool: return shop._alarm > 0.0):
		return
	print("STORETEST Gast: Es piept an der Schranke")
	_step = "hinaustragen"
	if not await _until(func() -> bool: return shop.door.is_open()):
		return
	_go(shop.id, Vector3(0, 0, 1.8), true)
	if not await _until(func() -> bool: return b.carried == null and _cart().is_empty()):
		return
	_say("draußen", true)
	_step = "zurückstellen"
	p = await _grab()
	if p == null:
		return
	shop.bay_for(CARD).interact(b)
	if not await _until(func() -> bool: return b.carried == null and _cart().is_empty()):
		return
	await _wait(0.3)
	_say("zurück", true)
	if not await _until(func() -> bool: return _said.has("host hat")):
		return
	p = await _grab()
	if p == null:
		return
	_step = "bezahlen"
	_to_till(shop.id)
	await _wait(0.6)
	if int(shop.till.bill().count) != 2:
		_finish(false, "Kasse zählt %s" % shop.till.bill())
		return
	shop.till.interact(b)
	if not await _until(func() -> bool: return _cart().is_empty() and not p.is_unpaid()):
		return
	_say("bezahlt", true)
	_step = "hinausgehen"
	_go(shop.id, Vector3(0, 0, 1.8), true)
	await _wait(0.8)
	if b.carried != p:
		_finish(false, "bezahlte Ware an der Tür verloren (trägt %s, sie liegt bei %s, Blob %s)" % [b.carried, shop.to_local(p.global_position) if is_instance_valid(p) else null, shop.to_local(b.global_position)])
		return
	if not await _buy_tool():
		return
	_say("fertig", true)
	_finish(true, "Gast: Alarm, zurückgestellt, für beide bezahlt, Werkzeug gekauft")


## Kleines aus dem Regal des Baumarkts landet in der Hotbar und verschwindet daraus, wer nicht bezahlt.
func _buy_tool() -> bool:
	var b: Blob = world.local_blob
	var shop := _store(StoreShelf.BLISS)
	_t = 0.0
	if b.carried:
		b.drop()
		await _wait(0.4)
	var had := b.inventory.count()
	for paid: bool in [false, true]:
		_step = "Werkzeug nehmen"
		var bay := _to_bay(shop.id, TOOL)
		await _wait(0.5)
		bay.interact(b)
		if not await _until(func() -> bool: return b.inventory.count() == had + 1 and _cart().size() == 1):
			return false
		if paid:
			_step = "Werkzeug bezahlen"
			_to_till(shop.id)
			await _wait(0.6)
			shop.till.interact(b)
			if not await _until(func() -> bool: return _cart().is_empty()):
				return false
		_step = "mit Werkzeug hinausgehen"
		_go(shop.id, Vector3(0, 0, 1.8), true)
		if not paid and not await _until(func() -> bool: return b.inventory.count() == had and _cart().is_empty()):
			return false
		await _wait(0.6)
	if b.inventory.count() != had + 1:
		_finish(false, "bezahltes Werkzeug verloren")
		return false
	return true


## Karte aus dem Regal nehmen und warten, bis sie in den Händen liegt.
func _grab() -> Prop:
	var bay := _to_bay(StoreShelf.BLITZBYTE, CARD)
	await _wait(0.5)
	bay.interact(world.local_blob)
	if not await _until(func() -> bool: return world.local_blob.carried != null and _cart().size() > 0):
		return null
	var p: Prop = world.local_blob.carried
	if not p.is_unpaid():
		_finish(false, "genommene Ware gilt als bezahlt")
		return null
	await _wait(0.6)                            # bis der Karton in den Händen hängt
	return p


# --- Gemeinsames ---------------------------------------------------------------------------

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
	print("STORETEST %s: %s" % ["ok" if ok else "FEHLER", text])
	await get_tree().create_timer(0.5).timeout
	get_tree().quit(0 if ok else 1)
