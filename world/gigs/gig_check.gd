class_name GigCheck
extends Node
## --pizzatest: Host und Gast fahren eine Tour. Der Gast holt den Stapel, fährt mit ihm auf dem Schoß mit, der
## Host klingelt ohne Pizza (gibt nichts) und schüttelt den Van, der Gast gibt ab. Dann verschwindet der Stapel,
## Raidolfo backt neu, und die Tour wird abgebrochen. Exit-Code 0/1. show() stellt die Lagen für --pizza her.

const TIMEOUT := 45.0
const LOADING := 90.0

var world: Node
var _t := 0.0
var _alone := true                 ## bis der Gast da ist
var _over := false
var _step := "Start"
var _said := {}


func _init(w: Node) -> void:
	world = w
	name = "GigCheck"


func _ready() -> void:
	if Net.is_host():
		_host.call_deferred()
	else:
		_guest.call_deferred()


func _process(delta: float) -> void:
	_t += delta
	if _t > (LOADING if _alone else TIMEOUT) and not _over:
		var b: Blob = world.local_blob
		_finish(false, "Zeitüberschreitung bei „%s“ (trägt %s, Tour %s)" % [_step, b.carried if b else null, _run().to_dict() if _run() else {}])


func _run() -> PizzaRun:
	return world.gigs.run()


# --- Hinstellen (auch für --pizza) -----------------------------------------------------------------

## Eigenen Blob samt dem, was er trägt, an einen Ort stellen; er schaut nach look.
static func go(w: Node, at: Vector3, look: Vector3) -> void:
	var b: Blob = w.local_blob
	var dir := look - at - Vector3.UP * Blob.EYE_HEIGHT
	b.velocity = Vector3.ZERO
	b.global_position = at
	b.look_yaw = atan2(-dir.x, -dir.z)
	b.look_pitch = atan2(dir.y, Vector2(dir.x, dir.z).length())
	b.reset_physics_interpolation()
	if b.carried:
		b.carried.linear_velocity = Vector3.ZERO
		b.carried.global_position = b.hold_point()
		b.carried.reset_physics_interpolation()


static func to_counter(w: Node) -> void:
	var c: PizzaCounter = w.gigs.counter
	go(w, c.to_global(Vector3(0.05, 0.03, 1.35)), c.to_global(Vector3(0.0, 1.05, 0)))


## Vor die Haustür der Bestellung i
static func to_door(w: Node, i: int, off := 2.0) -> void:
	var door: Transform3D = w.gigs.door_of(w.gigs.run().orders[i].lot)
	var at := door * Vector3(0.0, 0.0, off)
	at.y = maxf(w.valley.height(at.x, at.z), door.origin.y) + 0.15
	go(w, at, door * Vector3(-0.1, 1.15, 0))


## --pizza counter|door|van|lap
static func show(w: Node, mode: String) -> void:
	var tree := w.get_tree()
	while w.gigs.counter == null or w.local_blob == null:
		await tree.process_frame
	to_counter(w)
	if mode == "counter":
		return
	await tree.create_timer(0.6).timeout
	w.gigs.take()
	await tree.create_timer(0.8).timeout
	var van: Van = w.van
	var b: Blob = w.local_blob
	match mode:
		"door", "ring":
			var i := 0
			for k in w.gigs.run().orders.size():          # am liebsten dort, wo jemand drinnen ist
				if w.talk.life() and w.talk.life().who_answers(w.gigs.run().orders[k].lot) != "":
					i = k
					break
			to_door(w, i)
			if mode == "ring":
				await tree.create_timer(0.8).timeout
				w.gigs.ring(w.gigs.run().orders[i].lot)
		"lap", "van":
			# Den Van zur ersten Adresse holen und dort einsteigen
			to_door(w, 0, 4.0)
			await tree.create_timer(0.5).timeout
			w.sync.request_van_rescue(true)
			await tree.create_timer(1.2).timeout
			go(w, van.to_global(Vector3(1.8, 0.2, -0.4)), van.global_position + Vector3.UP)
			await tree.create_timer(0.3).timeout
			if mode == "van":
				var p := b.let_go()
				if p:
					p.global_transform = van.cargo_transform(Vector3(0.0, 0.85, 0.9))
					p.linear_velocity = Vector3.ZERO
			w.sync.request_seat(1 if mode == "lap" else 0)
			await tree.create_timer(0.3).timeout
			b._outside_cam = Args.car_cam
	if Args.phone != "" and w.phone:
		b.let_go()                                        # mit vollen Händen kommt man nicht ans Telefon
		w.phone.open(StringName(Args.phone))


# --- Host -----------------------------------------------------------------------------------------

func _host() -> void:
	_step = "auf den Gast warten"
	if not await _until(func() -> bool: return _said.has("da")):
		return
	_alone = false
	_t = 0.0
	Game.sim.clock.hours = 13.0
	var left: int = Game.sim.gigs.tours_left(GigBoard.PIZZA, Game.sim.clock.day, 13.0)
	_step = "Gast holt die Pizzen"
	if not await _until(func() -> bool: return _said.has("sitzt")):
		return
	var p: Prop = world.gigs.stack()
	if p == null or not p.on_lap() or world.van.seats.seats[1] == 0 or world.van.to_local(p.global_position).length() > 2.0:
		_finish(false, "Stapel liegt beim Host nicht auf dem Schoß des Gasts: %s" % [world.van.to_local(p.global_position) if p else null])
		return
	_step = "Vollbremsung"
	var neat := _run().neat(0)
	for i in 3:
		world.van.linear_velocity = -world.van.global_basis.z * 9.0
		await _wait(0.25)
		world.van.linear_velocity = Vector3.ZERO
		await _wait(0.25)
	if not await _until(func() -> bool: return _run().neat(0) < neat - 0.02):
		return
	print("PIZZATEST Host: Belag nach dem Bremsen %.2f" % _run().neat(0))
	_step = "ohne Pizza klingeln"
	var cash: float = Game.sim.ledger.cash
	to_door(world, 1)
	await _wait(0.3)
	world.gigs.ring(_run().orders[1].lot)
	await _wait(GigSync.OPENS_S + 0.5)
	if _run().count(PizzaRun.State.DONE) != 0 or _paid() != 0.0:
		_finish(false, "Lohn ohne Pizza")
		return
	_say("aussteigen", true)
	_step = "Gast gibt ab"
	if not await _until(func() -> bool: return _said.has("abgegeben")):
		return
	var got := _paid()
	if got < 90.0 or got > 150.0 or Game.sim.gigs.earners().is_empty() or absf(got - Game.sim.gigs.total()) > 0.01:
		_finish(false, "Lohn %.0f €, Beiträge %s (Kasse vorher %.0f €)" % [got, Game.sim.gigs.earners(), cash])
		return
	_step = "Stapel verschwindet"
	world.remove_prop(world.gigs.stack())
	if not await _until(func() -> bool: return _run().count(PizzaRun.State.COUNTER) == 2):
		return
	Game.send_state()
	_say("weg", true)
	_step = "Gast holt neue und bricht ab"
	if not await _until(func() -> bool: return _said.has("fertig")):
		return
	if _run() != null or Game.sim.gigs.tours_left(GigBoard.PIZZA, Game.sim.clock.day, Game.sim.clock.hours) != left - 1:
		_finish(false, "Tour läuft noch oder zählt nicht")
		return
	_finish(true, "Host: eine Pizza für %.0f € abgegeben, zwei neu gebacken" % got)


## Lohn, der als Minijob gebucht ist
func _paid() -> float:
	var sum := 0.0
	for e: Dictionary in Game.sim.ledger.entries:
		if e.category == GigBoard.CATEGORY:
			sum += float(e.amount)
	return sum


# --- Gast -----------------------------------------------------------------------------------------

func _guest() -> void:
	_step = "Snapshot"
	if not await _until(func() -> bool: return world.sync.has_snapshot and world.local_blob != null and world.gigs.counter != null and Game.sim != null):
		return
	_alone = false
	_t = 0.0
	var b: Blob = world.local_blob
	_say("da", true)
	_step = "aus der Ferne bestellen"
	world.gigs.take()
	world.gigs.ring("quatsch")
	await _wait(1.6)
	if b.carried or _run() != null:
		_finish(false, "Pizza quer durchs Tal bekommen")
		return
	if not await _grab(3):
		return
	_step = "einsteigen"
	go(world, world.van.to_global(Vector3(1.9, 0.3, -0.4)), world.van.global_position + Vector3.UP)
	await _wait(0.5)
	if world.van.preferred_seat(b) != 1:
		_finish(false, "mit Pizza ans Steuer")
		return
	world.sync.request_seat(1)
	if not await _until(func() -> bool: return b.vehicle != null and b.carried != null and b.carried.on_lap()):
		return
	await _wait(0.8)
	_say("sitzt", true)
	_step = "mitfahren"
	if not await _until(func() -> bool: return _said.has("aussteigen")):
		return
	world.sync.request_seat(-1)
	if not await _until(func() -> bool: return b.vehicle == null):
		return
	await _wait(0.5)
	if b.carried == null or b.carried.on_lap() or b.carried.freeze:
		_finish(false, "Stapel beim Aussteigen verloren")
		return
	_step = "abgeben"
	to_door(world, 0)
	await _wait(0.6)
	if world.gigs.goal().is_empty():
		_finish(false, "kein Ziel auf der Tour")
		return
	world.gigs.ring(_run().orders[0].lot)
	if not await _until(func() -> bool: return _run().count(PizzaRun.State.DONE) == 1):
		return
	await _wait(0.4)
	var key: String = world.talk.key_of(world.gigs.me())
	print("PIZZATEST Gast: „%s“ (%s)" % [TalkSync.line_of(world.talk.talks[key].beat) if key != "" else "sagt nichts", key])
	if b.carried == null or (b.carried.get_node(^"Kartons") as PizzaStack).level != 2:
		_finish(false, "im Stapel fehlt nicht genau ein Karton")
		return
	_say("abgegeben", true)
	_step = "neu backen"
	if not await _until(func() -> bool: return _said.has("weg") and b.carried == null):
		return
	if not await _grab(2):
		return
	_step = "ablegen und wieder nehmen"
	var p := b.let_go()
	await _wait(1.4)
	if p.global_basis.y.y < 0.3 or _run().neat(_run().next()) < 0.99:
		_finish(false, "Ablegen kostet Belag: %.2f, Lage %s" % [_run().neat(_run().next()), p.global_basis.y])
		return
	b.pick_up(p)
	if not await _until(func() -> bool: return b.carried == p):
		return
	_step = "abbrechen"
	world.gigs.quit()
	if not await _until(func() -> bool: return _run() == null and b.carried == null):
		return
	_say("fertig", true)
	_finish(true, "Gast: geholt, mitgefahren, abgegeben, neu geholt, abgebrochen")


## Zur Ausgabe gehen und E drücken; n Kartons müssen es sein.
func _grab(n: int) -> bool:
	_step = "%d Pizzen nehmen" % n
	var b: Blob = world.local_blob
	to_counter(world)
	await _wait(0.6)
	world.gigs.counter.interact(b)
	if not await _until(func() -> bool: return b.carried != null and _run() != null and _run().in_stack(b.carried.uid()).size() == n):
		return false
	await _wait(0.6)
	if b.carried == null or (b.carried.get_node(^"Kartons") as PizzaStack).level != n:
		_finish(false, "Stapel zeigt nicht %d Kartons" % n)
		return false
	return true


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
	print("PIZZATEST %s: %s" % ["ok" if ok else "FEHLER", text])
	await get_tree().create_timer(0.5).timeout
	get_tree().quit(0 if ok else 1)
