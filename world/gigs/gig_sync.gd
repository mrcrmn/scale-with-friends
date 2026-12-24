class_name GigSync
extends Node
## Minijobs über das Netz: Der Host vergibt Touren, backt neu, zahlt aus und räumt auf. Der Stand steht in
## Game.sim.gigs und kommt mit dem Spielstand der Simulation zu allen. Liegt als Kind „Gigs“ unter der Welt.
##
## Ablauf der Pizza: E an der Ausgabe (PizzaCounter) → Kartonstapel in den Händen (PizzaStack am Prop) → E an
## der Haustür (DoorBell) → jemand kommt heraus (TownLife.call_to_door), nimmt den Karton und sagt etwas dazu.

const REACH := 4.0               ## m bis zur Theke (Prüfung auf dem Host)
const DOOR_REACH := 5.0
const BRING := 5.0               ## so nah an der Tür muss der Stapel sein
const GONE := 30.0               ## m: So weit weg von der Theke gilt er als verloren, und es gibt neue
const OPENS_S := 1.7             ## vom Klingeln, bis jemand draußen steht
const STAYS_S := 3.5
const LOST_S := 6.0              ## Stapel ist nirgends zu finden: Raidolfo backt neu
const WATCH := 0.25
const TIP_AFTER := 45.0          ## s nach dem ersten Training: Raidolfo fragt, ob jemand fahren will
const NEAR_STACK := 14.0         ## m: So nah am Stapel führt das Navi zur nächsten Tür
const WARN := [0.3, 0.7]         ## ab so viel verrutschtem Belag gibt es einen Hinweis

var world: Node
var counter: PizzaCounter
var roof: PizzaSign
var _bells := {}                 ## Haus → DoorBell
var _ringing := {}               ## Haus → wahr, solange jemand zur Tür kommt
var _doors := {}                 ## Haus → Lage der Haustür
var _watch := 0.0
var _missing := 0.0
var _stray := {}                 ## uid → Sekunden: Kartons, die zu keiner Tour gehören
var _rng := RandomNumberGenerator.new()


func _init(w: Node) -> void:
	world = w
	name = "Gigs"
	_rng.randomize()


func _ready() -> void:
	Game.sim_event.connect(_on_sim_event)


func me() -> int:
	return Net.my_id()


## Entscheidet dieser Rechner (Host oder ohne Netz)?
func decides() -> bool:
	return not Net.is_online() or Net.is_host()


func board() -> GigBoard:
	return Game.sim.gigs if Game.sim else null


func run() -> PizzaRun:
	return Game.sim.gigs.run if Game.sim else null


## Der Kartonstapel der laufenden Tour, null = keiner unterwegs
func stack() -> Prop:
	return world.prop(run().stack_uid()) if run() and run().stack_uid() != 0 else null


## Liegt der Stapel weit weg von der Theke (oder nirgends)? Dann gibt es dort neue Pizzen.
func stack_is_gone() -> bool:
	var p := stack()
	return p == null or counter != null and p.global_position.distance_to(counter.global_position) > GONE


# --- An der Theke ---------------------------------------------------------------------------------

func take() -> void:
	if decides():
		_serve(me())
	else:
		_req_take.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _req_take() -> void:
	if Net.is_host():
		_serve(multiplayer.get_remote_sender_id())


func _serve(peer: int) -> void:
	var guest: Blob = world.blobs.get(peer)
	if Game.sim == null or guest == null or counter == null or counter.global_position.distance_to(guest.global_position) > REACH:
		return
	var full: Prop = guest.carried if guest.carried else guest.remote_load
	if is_instance_valid(full):
		_tell(peer, "You need both hands for the pizzas")
		return
	var day := Game.sim.clock.day
	var hours := Game.sim.clock.hours
	if run() == null:
		var no := board().refusal(GigBoard.PIZZA, day, hours)
		if no != "":
			_tell(peer, no)
			return
		if not board().begin(GigBoard.PIZZA, addresses(hours), day, hours, Game.sim.time_h, Net.player_name(peer)):
			return
	elif run().stack_uid() != 0:
		if not stack_is_gone():
			_tell(peer, "Off you go, they get cold!")
			return
		_drop_stack()
	var it: ItemInstance = world.make_item(PizzaStack.ID)
	run().hand_out(it.uid, Game.sim.time_h)
	_missing = 0.0
	# Erst der Stand, dann der Stapel: Er soll gleich mit allen Kartons entstehen
	Game.send_state()
	var at := guest.global_position + Vector3.UP * 1.0 - Basis(Vector3.UP, guest.look_yaw).z * (Blob.RADIUS + it.data.size.z * 0.5 + 0.05)
	world.spawn_prop(it, Transform3D(Basis(Vector3.UP, guest.look_yaw), at))
	if peer == me():
		_hand_over(it.uid)
	else:
		_hand_over.rpc_id(peer, it.uid)
	world.sync.fx_all(&"sound", counter.to_global(Vector3(0.3, 1.1, 0.1)), ["bell", -8.0, 1.5])


## Der Stapel ist eben auf allen Rechnern entstanden: gleich in die Hände.
@rpc("authority", "call_remote", "reliable")
func _hand_over(uid: int) -> void:
	var p: Prop = world.prop(uid)
	if p and world.local_blob:
		world.local_blob.pick_up(p)


## Häuser für eine Tour: wo gerade jemand wach ist, notfalls auch die anderen.
func addresses(hours: float) -> Array:
	var up := []
	var asleep := []
	var plan := StoryPlan.of(world.town)
	for lot in world.town.of_kind(&"house"):
		var home: Household = plan.homes[lot.id]
		if (home.data.people as Array).is_empty():
			continue
		var e := {"lot": lot.id, "number": home.number, "name": home.title(), "pos": lot.pos}
		(up if home.is_up(hours) else asleep).append(e)
	var pieces := board().find(GigBoard.PIZZA).pieces
	var from := counter.global_position if counter else Vector3.ZERO
	return PizzaRun.pick(up if up.size() >= pieces else up + asleep, pieces, Vector2(from.x, from.z), _rng)


# --- An der Haustür -------------------------------------------------------------------------------

## Lage der Haustür in der Welt: Schwelle in der Mitte, +Z zeigt zur Straße
func door_of(house: String) -> Transform3D:
	if not _doors.has(house):
		for lot in world.town.of_kind(&"house"):
			if lot.id == house:
				var facade: FacadePlan = StoryPlan.of(world.town).facades[house]
				_doors[house] = TownLife.house_transform(lot) * facade.front(facade.door_x, 0.0)
	return _doors.get(house, Transform3D(Basis(), Vector3.INF))


func is_ringing(house: String) -> bool:
	return _ringing.has(house)


func ring(house: String) -> void:
	if decides():
		_host_ring(me(), house)
	else:
		_req_ring.rpc_id(1, house)


@rpc("any_peer", "call_remote", "reliable")
func _req_ring(house: String) -> void:
	if Net.is_host():
		_host_ring(multiplayer.get_remote_sender_id(), house)


func _host_ring(peer: int, house: String) -> void:
	var guest: Blob = world.blobs.get(peer)
	if run() == null or guest == null or run().for_lot(house) < 0 or is_ringing(house):
		return
	if guest.global_position.distance_to(door_of(house).origin) > DOOR_REACH:
		return
	var life: TownLife = world.talk.life()
	var key := life.who_answers(house) if life else ""
	_rang(house, key)
	if Net.is_online():
		_rang.rpc(house, key)
	await get_tree().create_timer(OPENS_S).timeout
	_answer(peer, house, key)


## Bei allen: Es klingelt, und jemand macht sich auf den Weg zur Tür.
@rpc("authority", "call_remote", "reliable")
func _rang(house: String, key: String) -> void:
	_ringing[house] = true
	get_tree().create_timer(OPENS_S + STAYS_S).timeout.connect(func() -> void: _ringing.erase(house))
	Sfx.play("bell", door_of(house) * Vector3(-1.0, 1.3, 0.1), -3.0, 1.0)
	var life: TownLife = world.talk.life()
	if key != "" and life:
		life.call_to_door(key, STAYS_S)


func _answer(peer: int, house: String, key: String) -> void:
	var i := run().for_lot(house) if run() else -1
	if i < 0:
		return
	var job := board().find(run().gig)
	var home: Household = StoryPlan.of(world.town).homes[house]
	var p := stack()
	var door := door_of(house)
	if p == null or p.on_lap() or p.global_position.distance_to(door.origin) > BRING or not run().in_stack(p.uid()).has(i):
		_speak(peer, key, home, _pick(job.lines[&"missing"]))
		return
	var got := run().deliver(i, job, Game.sim.time_h)
	var sum: float = got.pay + got.tip
	Game.sim.ledger.book(sum, GigBoard.CATEGORY, job.title, Game.sim.time_h)
	board().earn(job.id, sum, Net.player_name(peer), Game.sim.clock.day, Game.sim.clock.hours)
	var own: bool = got.mood in [&"perfect", &"good"] and job.homes.has(home.story)
	_speak(peer, key, home, job.homes[home.story] if own else _pick(job.lines[got.mood]))
	world.sync.fx_all(&"sound", door * Vector3(0, 1.2, 0.8), ["ui_cash", -4.0, 1.0])
	_paid(int(run().orders[i].number), got.pay, got.tip)
	if Net.is_online():
		_paid.rpc(int(run().orders[i].number), got.pay, got.tip)
	if run().in_stack(p.uid()).is_empty():
		world.remove_prop(p)
	if run().over():
		_finish()
	Game.send_state()


func _pick(lines: PackedStringArray) -> String:
	return lines[_rng.randi() % lines.size()]


## Der Bewohner sagt es an der Tür. Ist er gerade im Garten oder redet schon, steht es als Meldung da.
func _speak(peer: int, key: String, home: Household, line: String) -> void:
	if key == "" or not world.talk.tell(peer, key, line):
		_tell(peer, line, home.title(), false)


@rpc("authority", "call_remote", "reliable")
func _paid(number: int, pay: float, tip: float) -> void:
	if world.hud:
		var text := tr("No. %d paid %s, tip %s") % [number, Fmt.money(pay), Fmt.money(tip)] if tip > 0.0 else tr("No. %d paid %s, no tip") % [number, Fmt.money(pay)]
		world.hud.toast(text, UiKit.MINT)


func _finish() -> void:
	var pay := 0.0
	var tip := 0.0
	for o in run().orders:
		pay += float(o.pay)
		tip += float(o.tip)
	var job := board().find(run().gig)
	Game.sim.report({"type": &"gig_done", "title": job.title, "cash": pay + tip, "tip": tip,
		"left": board().tours_left(job.id, Game.sim.clock.day, Game.sim.clock.hours)})
	board().stop()


# --- Aufgeben -------------------------------------------------------------------------------------

## Tour abbrechen (Knopf im Telefon). Kostet nichts, aber die Tour ist verbraucht.
func quit() -> void:
	if decides():
		_host_quit()
	else:
		_req_quit.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _req_quit() -> void:
	if Net.is_host():
		_host_quit()


func _host_quit(late := false) -> void:
	if run() == null:
		return
	var job := board().find(run().gig)
	_drop_stack()
	board().stop()
	Game.sim.report({"type": &"gig_over", "title": job.title, "late": late})
	Game.send_state()


## Host: Stapel aus der Welt nehmen; was noch darin lag, wartet wieder an der Theke.
func _drop_stack() -> void:
	var p := stack()
	run().lost(run().stack_uid())
	if p:
		world.remove_prop(p)


# --- Belag ----------------------------------------------------------------------------------------

## Der Stapel hat etwas abbekommen (meldet, wer Van oder Stapel rechnet).
func shaken(uid: int, amount: float, flipped: bool) -> void:
	if decides():
		_host_shaken(uid, amount, flipped)
	else:
		_req_shaken.rpc_id(1, uid, amount, flipped)


@rpc("any_peer", "call_remote", "reliable")
func _req_shaken(uid: int, amount: float, flipped: bool) -> void:
	if Net.is_host():
		_host_shaken(uid, amount, flipped)


func _host_shaken(uid: int, amount: float, flipped: bool) -> void:
	if run() == null or run().in_stack(uid).is_empty():
		return
	var i := run().in_stack(uid)[0]
	var before := run().neat(i)
	run().spoil(uid, amount)
	if flipped and run().flip(uid):
		_warn_all("Upside down. That makes it a calzone.")
		return
	for limit: float in WARN:
		if before > 1.0 - limit and run().neat(i) <= 1.0 - limit:
			_warn_all("Careful, the topping is sliding!" if limit < 0.5 else "The topping has left the pizza.")


func _warn_all(text: String) -> void:
	_warn(text)
	if Net.is_online():
		_warn.rpc(text)


## Nur wer beim Stapel ist, bekommt es mit.
@rpc("authority", "call_remote", "reliable")
func _warn(text: String) -> void:
	if on_tour() and world.hud:
		Sfx.play("slosh", stack().global_position, -4.0, 0.8)
		world.hud.toast(tr(text), Palette.ZONE)


# --- Aufpassen und zeigen -------------------------------------------------------------------------

func _process(delta: float) -> void:
	_watch += delta
	if _watch < WATCH or Game.sim == null:
		return
	if counter == null and world.stores.stores.has(StoreShelf.RACKLORD):
		counter = PizzaCounter.new(self)
		world.stores.stores[StoreShelf.RACKLORD].inside().add_child(counter)
	if roof == null and world.van:
		roof = PizzaSign.new(world.van)
		world.van.add_child(roof)
	_hang_bells()
	if decides():
		_look_after(_watch)
	_watch = 0.0


func _hang_bells() -> void:
	var open := {}
	if run():
		for o in run().orders:
			if int(o.state) != PizzaRun.State.DONE:
				open[String(o.lot)] = true
	for house: String in _bells.keys():
		if not open.has(house):
			(_bells[house] as Node).queue_free()
			_bells.erase(house)
	for house: String in open:
		if not _bells.has(house) and door_of(house).origin.is_finite():
			_bells[house] = DoorBell.new(self, house, door_of(house))
			world.add_child(_bells[house])


func _look_after(passed: float) -> void:
	if board().expired(Game.sim.time_h):
		_host_quit(true)
	if run() and run().stack_uid() != 0 and stack() == null:
		_missing += passed
		if _missing > LOST_S:
			_missing = 0.0
			run().lost(run().stack_uid())
			Game.send_state()
	else:
		_missing = 0.0
	# Kartons ohne Tour, z. B. aus einem alten Spielstand
	var mine := run().stack_uid() if run() else 0
	for p: Prop in world.all_props():
		if p.data.id != PizzaStack.ID or p.uid() == mine:
			_stray.erase(p.uid())
			continue
		_stray[p.uid()] = float(_stray.get(p.uid(), 0.0)) + passed
		if _stray[p.uid()] > LOST_S:
			_stray.erase(p.uid())
			world.remove_prop(p)


func _tell(peer: int, text: String, who := "", bad := true) -> void:
	if peer == me():
		_told(text, who, bad)
	else:
		_told.rpc_id(peer, text, who, bad)


@rpc("authority", "call_remote", "reliable")
func _told(text: String, who: String, bad: bool) -> void:
	if bad:
		Sfx.play("ui_deny", null, -4.0)
	if world.hud:
		world.hud.toast(tr(text) if who == "" else "%s: %s" % [tr(who), tr(text)], Palette.ZONE if bad else Palette.WHITE)


# --- Führung --------------------------------------------------------------------------------------

## Ist der eigene Blob mit den Pizzen unterwegs?
func on_tour() -> bool:
	var p := stack()
	var b: Blob = world.local_blob
	return p != null and is_instance_valid(b) and p.global_position.distance_to(b.global_position) < NEAR_STACK


## Ziel für GoalTracker, solange man auf Tour ist (leer = nicht): wie GoalGuide.plan(), dazu „point“.
func goal() -> Dictionary:
	if not on_tour():
		return {}
	return GigViews.goal(run(), Game.sim.time_h, door_of(run().orders[run().next()].lot).translated_local(Vector3(0, 1.5, 0.4)).origin)


# --- Hinweis beim ersten Training -----------------------------------------------------------------

func _on_sim_event(e: Dictionary) -> void:
	if e.get("type", &"") != &"training_started" or not decides() or board() == null or board().tipped:
		return
	board().tipped = true
	get_tree().create_timer(TIP_AFTER).timeout.connect(give_tip)


func give_tip() -> void:
	if Game.sim:
		var job := board().find(GigBoard.PIZZA)
		Game.sim.report({"type": &"gig_tip", "boss": job.boss, "pay": job.pay, "pieces": job.pieces})
