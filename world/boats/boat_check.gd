class_name BoatCheck
extends Node
## --boattest: Host und Gast fahren zusammen Boot und vergleichen, was sie sehen. Erst steuert der Host, der Gast
## sitzt daneben und eine Kiste fährt mit; dann übernimmt der Gast. Danach steigen beide aus, das Boot ruht bei
## beiden an derselben Stelle, und Lage und Ladung überstehen den Spielstand. Zum Schluss geht der Gast mitten in
## der Fahrt aus dem Spiel: Das Boot rollt beim Host aus und wird wieder frei. Exit-Code 0/1.

const TIMEOUT := 60.0
const ALONE := 200.0
const PORTION := 0.8
const FAR := 25.0                ## m, die jeder fahren muss

var world: Node
var sync: BoatSync
var boat: Boat
var _t := 0.0
var _over := false
var _stage := 0
var _report := {}
var _bot: BoatBot
var _mark := Vector3.ZERO
var _crate := 0


func _init(w: Node) -> void:
	world = w
	sync = w.boats
	name = "BoatCheck"


func _ready() -> void:
	for b in sync.boats:
		if b.tune.id == &"workboat":
			boat = b
	if Net.is_host():
		_host.call_deferred()
	else:
		_guest.call_deferred()


func _process(dt: float) -> void:
	_t += dt
	if _t > (TIMEOUT if Net.players.size() > 1 else ALONE) and not _over:
		_finish(false, "Zeitüberschreitung (Stufe %d, Boot %s, Sitze %s, ruht %s)" % [_stage, boat.global_position, boat.seats.seats, boat.resting])


func _physics_process(_dt: float) -> void:
	if _bot and boat.simulating:
		boat.auto_input = _bot.drive(boat.global_transform, boat.linear_velocity)


# --- Host ---------------------------------------------------------------------------------------

func _host() -> void:
	var item: ItemInstance = world.make_item(&"server_racklord_2u")
	_crate = item.uid
	world.spawn_prop(item, boat.global_transform * Transform3D(Basis(), Vector3(0.1, 0.75, 2.0)))
	if not await _until(func() -> bool: return sync.stowed.has(_crate)):
		return
	print("BOATTEST Host: Ladung festgezurrt")
	if not await _until(func() -> bool: return _stage >= 1):
		return
	sync.request_seat(boat.index, 0)
	if not await _until(func() -> bool: return boat.seats.seats[0] == 1 and boat.seats.seats[1] != 0):
		return
	_step(2)
	if not await _drive():
		return
	if not await _compare("Host am Steuer"):
		return
	# Gast übernimmt: Der Host rückt auf einen freien Platz
	sync.request_seat(boat.index, 2)
	_step(3)
	_mark = boat.global_position
	if not await _until(func() -> bool: return _stage >= 4):
		return
	if boat.simulating or boat.global_position.distance_to(_mark) < FAR * 0.8:
		_finish(false, "beim Host ist der Gast nicht gefahren (%.1f m)" % boat.global_position.distance_to(_mark))
		return
	if not await _compare("Gast am Steuer"):
		return
	sync.request_seat(-1, -1)
	_step(5)
	if not await _until(func() -> bool: return boat.resting):
		return
	await _wait(PORTION)
	if not await _compare("Boot ruht"):
		return
	if not _check_save():
		return
	var swimmer: Blob = world.local_blob
	if not await _until(func() -> bool: return swimmer.swim.swims or swimmer.is_on_floor()):
		return
	print("BOATTEST Host nach dem Aussteigen: %s" % ("schwimmt" if swimmer.swim.swims else "steht"))
	_step(6)
	if not await _until(func() -> bool: return Net.players.size() < 2):
		return
	if not await _until(func() -> bool: return boat.simulating and boat.seats.seats.count(0) == boat.seats.seats.size()):
		return
	if not await _until(func() -> bool: return boat.resting):
		return
	if not sync.stowed.has(_crate) or boat.global_position.y < ValleyLayout.WATER_LEVEL - 1.0:
		_finish(false, "ohne Gast: Boot auf %.1f m, Ladung %s" % [boat.global_position.y, sync.stowed.has(_crate)])
		return
	_finish(true, "Host: gemeinsam gefahren, Ladung, Ruhen, Spielstand und Abschied des Fahrers stimmen")


func _check_save() -> bool:
	var before := sync.to_save()
	var d := SaveGame.decode(SaveGame.encode(world.saver.capture().merged({"version": 1})))
	var kept: Variant = (d.get("world", {}) as Dictionary).get("boats")
	var home := boat.global_transform
	boat.rest(sync.berths[boat.index].xf)
	sync.apply_save(kept)
	if boat.global_position.distance_to(home.origin) > 0.1 or not sync.stowed.has(_crate) or before.boats.size() != (kept as Dictionary).boats.size():
		_finish(false, "Spielstand: Boot %.2f m daneben, Ladung %s" % [boat.global_position.distance_to(home.origin), sync.stowed.has(_crate)])
		return false
	return true


# --- Gast ---------------------------------------------------------------------------------------

func _guest() -> void:
	if not await _until(func() -> bool: return world.sync.has_snapshot and world.local_blob != null):
		return
	if sync.stowed.is_empty():
		_finish(false, "Ladung fehlt nach dem Beitritt")
		return
	_crate = sync.stowed.keys()[0]
	_cheat()
	sync.request_seat(boat.index, 1)
	_tell(1)
	if not await _until(func() -> bool: return _stage >= 3):
		return
	sync.request_seat(boat.index, 0)
	if not await _until(func() -> bool: return boat.seats.seats[0] == Net.my_id() and boat.simulating):
		return
	if not await _drive():
		return
	_tell(4)
	if not await _until(func() -> bool: return _stage >= 5):
		return
	_bot = null
	boat.auto_input = {}
	sync.request_seat(-1, -1)
	if not await _until(func() -> bool: return _stage >= 6):
		return
	sync.request_seat(boat.index, 0)
	if not await _until(func() -> bool: return boat.simulating):
		return
	_bot = BoatBot.new(BoatBot.LAKE_LAP)
	await _wait(2.5)
	_finish(true, "Gast: mitgefahren, selbst gesteuert, verglichen")


## Was ein veränderter Client schicken könnte: fremdes Steuer, falsche Plätze, erfundene Lage.
func _cheat() -> void:
	sync._req_seat.rpc_id(1, 99, 0)
	sync._req_seat.rpc_id(1, -5, 77)
	sync._state.rpc_id(1, boat.index, Vector3(0, 50, 0), Quaternion.IDENTITY, Vector3.ZERO, Vector3.ZERO, Vector4.ZERO)


# --- Gemeinsames --------------------------------------------------------------------------------

## So lange fahren, bis das Boot weit genug gekommen ist.
func _drive() -> bool:
	_mark = boat.global_position
	_bot = BoatBot.new(BoatBot.LAKE_LAP, 0.8)
	var ok := await _until(func() -> bool: return boat.global_position.distance_to(_mark) > FAR)
	_bot = null
	boat.auto_input = {}
	return ok


## Host fragt den Gast, wie es bei ihm aussieht. Fahrend dürfen sie um die Laufzeit auseinanderliegen.
func _compare(what: String) -> bool:
	_report = {}
	_ask.rpc()
	if not await _until(func() -> bool: return not _report.is_empty()):
		return false
	var mine := _facts()
	var gap: float = (mine.boat as Vector3).distance_to(_report.boat)
	var limit := 0.05 if boat.resting else 2.5
	var bad := ""
	if gap > limit:
		bad = "Boot %.2f m auseinander" % gap
	elif not _report.stowed or not mine.stowed:
		bad = "Ladung nicht mehr festgezurrt"
	elif (mine.crate as Vector3).distance_to(_report.crate) > 0.05:
		bad = "Ladung liegt an Deck verschieden"
	elif mine.seats != _report.seats:
		bad = "Sitze verschieden: %s ≠ %s" % [mine.seats, _report.seats]
	elif float(mine.sits) > 0.4 or float(_report.sits) > 0.4:
		bad = "jemand sitzt neben seinem Platz (%.2f / %.2f m)" % [mine.sits, _report.sits]
	if bad != "":
		_finish(false, "%s: %s" % [what, bad])
		return false
	print("BOATTEST %s: Boot %.2f m auseinander, Ladung gleich, alle auf ihren Plätzen" % [what, gap])
	return true


func _facts() -> Dictionary:
	var p: Prop = world.prop(_crate)
	var worst := 0.0
	for id: int in world.blobs:
		var b: Blob = world.blobs[id]
		if b.aboard.active():
			worst = maxf(worst, b.global_position.distance_to(b.aboard.boat.seat_transform(b.aboard.seat).origin))
	return {"boat": boat.global_position, "crate": boat.deck().affine_inverse() * p.global_position if p else Vector3.INF, "stowed": sync.stowed.has(_crate),
		"seats": boat.seats.seats, "sits": worst}


@rpc("authority", "call_remote", "reliable")
func _ask() -> void:
	_answer.rpc_id(1, _facts())


@rpc("any_peer", "call_remote", "reliable")
func _answer(facts: Dictionary) -> void:
	_report = facts


func _step(stage: int) -> void:
	_t = 0.0
	_tell(stage)


func _tell(stage: int) -> void:
	_reached.rpc(stage)


@rpc("any_peer", "call_remote", "reliable")
func _reached(stage: int) -> void:
	_stage = stage
	_t = 0.0


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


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
	print("BOATTEST %s: %s" % ["ok" if ok else "FEHLER", text])
	await _wait(0.5)
	if ok and Net.is_host():
		for k in 50:
			if Net.players.size() < 2:
				break
			await _wait(0.2)
	get_tree().quit(0 if ok else 1)
