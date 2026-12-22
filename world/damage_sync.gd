class_name DamageSync
extends Node
## Schäden an Van und Verkehrsautos für alle: Wer den Van rechnet, meldet Treffer; der Host trägt sie ein
## und schickt den neuen Stand des Autos (höchstens 70 Byte). Nachzügler bekommen alles im Snapshot, der
## Van steht auch im Spielstand. Liegt als Kind „Damage“ unter der Welt, damit der Node-Pfad auf allen
## Rechnern gleich ist.

const VAN := 0                 ## Nummer des Vans, Verkehrsautos haben ihre id (ab 1)
const MOST := 40               ## so viele Verkehrsautos merkt sich der Host höchstens
const REACH := 14.0            ## m: weiter vom Van weg kann er kein Auto getroffen haben
const BUDGET := 24.0           ## Meldungen je Sekunde und Mitspieler
## Reparatur: Grundpreis und Zuschlag je Punkt Schaden (CarDamage.total)
const FEE := 25.0
const PER_POINT := 45.0

var world: Node
var cars := {}                 ## Auto-id → CarDamage
var _left := {}                ## Mitspieler → Rest seines Budgets


func _init(w: Node) -> void:
	world = w
	name = "Damage"


func _process(delta: float) -> void:
	for peer: int in _left:
		_left[peer] = minf(float(_left[peer]) + BUDGET * delta, BUDGET)


## Entscheidet dieser Rechner (Host oder ohne Netz)?
func decides() -> bool:
	return not Net.is_online() or Net.is_host()


func _van() -> VanDamage:
	return world.van.damage


# --- Treffer -----------------------------------------------------------------------------------

## Treffer an einem Auto, Ort und Richtung an ihm gemessen.
func report(target: int, at: Vector3, dir: Vector3, power: float, kind := CarDamage.Kind.HIT) -> void:
	if decides():
		_enter(target, at, dir, power, kind)
	else:
		_req_hit.rpc_id(1, target, at, dir, power, kind)


@rpc("any_peer", "call_remote", "reliable")
func _req_hit(target: int, at: Vector3, dir: Vector3, power: float, kind: CarDamage.Kind) -> void:
	var peer := multiplayer.get_remote_sender_id()
	# Nur wer den Van fährt, kann etwas anfahren
	if not Net.is_host() or world.van.seats.authority() != peer:
		return
	var left := float(_left.get(peer, BUDGET))
	if left < 1.0:
		return
	_left[peer] = left - 1.0
	_enter(target, at, dir, power, kind)


func _enter(target: int, at: Vector3, dir: Vector3, power: float, kind: CarDamage.Kind) -> void:
	var d: CarDamage
	if target == VAN:
		d = _van().state
	else:
		var v: TrafficVisual = world.traffic.visuals.get(target)
		if v == null or v.global_position.distance_to(world.van.global_position) > REACH + v.car.length():
			return
		d = cars.get(target)
		if d == null:
			if cars.size() >= MOST:
				return
			d = CarDamage.new()
			cars[target] = d
	if d.take(kind, at, dir, power):
		_tell(target, d)
	elif d.is_empty() and target != VAN:
		cars.erase(target)


func _tell(target: int, d: CarDamage) -> void:
	_show(target, true)
	if Net.is_online():
		_state.rpc(target, d.pack(), true)


@rpc("authority", "call_remote", "reliable")
func _state(target: int, data: PackedByteArray, live: bool) -> void:
	_take(target, data, live)


func _take(target: int, data: PackedByteArray, live: bool) -> void:
	if target == VAN:
		_van().state.unpack(data)
	else:
		var d := CarDamage.new()
		d.unpack(data)
		if d.is_empty():
			cars.erase(target)
			return
		cars[target] = d
	_show(target, live)


func _show(target: int, live: bool) -> void:
	if target == VAN:
		_van().show_state(live)
	else:
		dress(world.traffic.visuals.get(target))


# --- Verkehrsautos -----------------------------------------------------------------------------

## Ein Auto kommt neu auf den Bildschirm oder hat etwas abbekommen: seinen Schaden zeigen.
func dress(v: TrafficVisual) -> void:
	if v == null:
		return
	if Args.damage > 0.0 and decides() and not cars.has(v.car.id):
		cars[v.car.id] = demo_car(v.car.data, Args.damage, v.car.id)
	if cars.has(v.car.id):
		v.show_damage(cars[v.car.id])


## Das Auto ist weg, seine Nummer bekommt irgendwann ein anderes. Das sagt der Host: Beim Gast kann ein
## Auto auch nur kurz fehlen, weil Pakete ausbleiben, und soll dann verbeult wiederkommen.
func forget(id: int) -> void:
	if decides() and cars.erase(id) and Net.is_online():
		_state.rpc(id, PackedByteArray(), false)


# --- Reparatur ---------------------------------------------------------------------------------

## Was die Reparatur des Vans gerade kostet; 0 = nichts zu tun.
func price() -> int:
	var d := _van().state
	return 0 if d.is_empty() else int(snappedf(FEE + PER_POINT * d.total(), 5.0))


## Van an einer Werkbank reparieren lassen (RepairPoint).
func request_repair() -> void:
	if decides():
		_repair(Net.my_id())
	else:
		_req_repair.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _req_repair() -> void:
	if Net.is_host():
		_repair(multiplayer.get_remote_sender_id())


func _repair(peer: int) -> void:
	var who: Blob = world.blobs.get(peer)
	var cost := price()
	if cost <= 0 or who == null or not RepairPoint.serves(get_tree(), who.global_position, world.van.global_position):
		return
	if Game.sim:
		var r: Dictionary = Game.sim.pay_repair(cost)
		if not r.ok:
			if peer == Net.my_id():
				_refused(r.reason)
			else:
				_refused.rpc_id(peer, r.reason)
			return
		Game.send_state()
	_van().state.clear()
	_tell(VAN, _van().state)
	_repaired(cost)
	if Net.is_online():
		_repaired.rpc(cost)


@rpc("authority", "call_remote", "reliable")
func _repaired(cost: int) -> void:
	var at: Vector3 = world.van.global_position + Vector3.UP
	Sfx.play("drill", at, -2.0)
	Fx.steam(at, Fx.SMOKE, 16)
	if world.hud:
		world.hud.toast(tr("Van repaired for %s. Good as almost new") % Fmt.money(cost), UiKit.MINT)


@rpc("authority", "call_remote", "reliable")
func _refused(reason: String) -> void:
	Sfx.play("ui_deny", null, -4.0)
	if world.hud:
		world.hud.toast(tr(reason), Palette.ZONE)


# --- Snapshot und Spielstand -------------------------------------------------------------------

func snapshot() -> Dictionary:
	var list := {}
	for id: int in cars:
		list[id] = (cars[id] as CarDamage).pack()
	return {"van": to_save(), "cars": list}


func apply_snapshot(d: Variant) -> void:
	if not d is Dictionary:
		return
	apply_save(d.get("van"))
	for id: int in d.get("cars", {}):
		_take(id, d.cars[id], false)


func to_save() -> PackedByteArray:
	return _van().state.pack()


## Ältere Spielstände kennen keine Schäden: Dann ist der Van heil.
func apply_save(data: Variant) -> void:
	_take(VAN, data if data is PackedByteArray else PackedByteArray(), false)


# --- Vorführen (--damage) ----------------------------------------------------------------------

## Van rundum verbeult, die Stärke gilt für den schwersten Treffer.
func demo_van(power: float) -> void:
	var d := _van().state
	for e: Array in [[Vector3(0.55, 0.72, -2.4), Vector3(-0.1, 0.05, 1), 1.0], [Vector3(-0.98, 0.85, -0.7), Vector3(1, 0, 0.15), 0.75],
			[Vector3(-0.97, 1.1, 1.3), Vector3(1, 0, -0.1), 0.45], [Vector3(0.98, 1.0, 0.55), Vector3(-1, 0, 0.1), 0.6],
			[Vector3(1.0, 1.2, -0.95), Vector3(-1, 0, 0.4), 0.35], [Vector3(-0.45, 0.8, 2.36), Vector3(0.1, 0, -1), 0.7],
			[Vector3(0.3, 1.5, 2.34), Vector3(0, 0, -1), 0.3], [Vector3(0.2, 2.1, 0.6), Vector3(0, -1, 0), 0.4],
			[Vector3(-0.35, 1.55, -1.15), Vector3(0, -0.4, 1), 0.35]]:
		d.add(e[0], e[1], float(e[2]) * power)
	_tell(VAN, d)


static func demo_car(data: CarData, power: float, seed_value: int) -> CarDamage:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 5
	var d := CarDamage.new()
	var half := data.width * 0.5
	d.add(Vector3(rng.randf_range(-0.6, 0.6) * half, 0.65, data.span.x), Vector3(0, 0, 1), power)
	d.add(Vector3(half, 0.75, lerpf(data.span.x, data.span.y, rng.randf_range(0.3, 0.7))), Vector3(-1, 0, 0), power * 0.8)
	d.add(Vector3(-half, 0.8, lerpf(data.span.x, data.span.y, rng.randf_range(0.3, 0.8))), Vector3(1, 0, 0), power * 0.6)
	d.add(Vector3(rng.randf_range(-0.7, 0.7) * half, 0.7, data.span.y), Vector3(0, 0, -1), power * 0.7)
	return d
