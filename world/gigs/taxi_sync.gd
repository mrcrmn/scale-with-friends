class_name TaxiSync
extends Node
## „Human in the Loop“ über das Netz: Der Host schickt ab und zu ein Robotaxi los, das am Straßenrand nicht
## weiterweiß, prüft die Hilfe und zahlt aus. Der Einsatz selbst (TaxiCall) steht in Game.sim.taxis und kommt
## mit dem Stand der Simulation zu allen; das CAPTCHA hat eigene RPCs, weil alle zugleich darauf klicken.
## Liegt als Kind „Taxis“ unter der Welt (world.taxis).
##
## Ablauf wie beim Paketboten: Das Taxi fährt ungesehen los (TrafficSpawner.send), hält am Rand und wartet. Der
## Pylon auf der Scheibe ist von Anfang an da, der Ring steht erst, wenn gerade niemand hinsieht.

signal round_changed

const KEY := "robotaxi"          ## Schlüssel im Gespräch (TalkSpot), zugleich der Dialog
const CONE := &"traffic_cone"
const WATCH := 0.2
const CALL_S := 14.0             ## so lange sucht es eine ungesehene Stelle zum Losfahren
const DRIVE_S := 90.0
const RING_S := 20.0             ## sieht so lange immer jemand hin, wird es ein CAPTCHA
const THANKS_S := 4.5
const REACH := 5.5               ## m bis zur Mitte des Autos (Prüfung auf dem Host)
const HOME := 170.0              ## wer so nah an der Garage ist, bekommt das Taxi dort
const LIKES := 85.0              ## m bis zum Taxi: gern so weit, zu Fuß eine halbe Minute
const NEAR_GOAL := 32.0          ## ab hier zeigt die Zielkarte, was zu tun ist
const TIDY_S := 60.0             ## so lange bleiben Pylone nach dem Einsatz liegen
const SOUVENIR := 25.0           ## m vom Einsatzort: Wer sie so weit trägt, darf sie behalten …
const MAX_CONES := 14            ## … bis zu dieser Zahl

enum Step { IDLE, CALL, DRIVE, RING, WAIT, THANKS }

var world: Node
var stage: TaxiStage
var round := CaptchaRound.new()  ## beim Gast ohne Lösung
var _step := Step.IDLE
var _t := 0.0                    ## s in diesem Schritt
var _watch := 0.0
var _type := -1                  ## Nummer des Robotaxis unter den Automodellen
var _cause := TaxiCall.Cause.CONE
var _look := 0
var _stop: ErrandRoute.Stop
var _trips: Array[ErrandRoute.Trip] = []
var _car: TrafficCar
var _ring := {}                  ## uid → {"held", "gone"}: Pylone dieses Einsatzes
var _bumped := false
var _shown := false              ## vorgeführt (place_now): Der Ring darf vor aller Augen entstehen
var _litter := {}                ## uid → Sekunden: Pylone, die niemand mehr braucht
var _spot := Vector3.INF         ## letzter Einsatzort
var _rng := RandomNumberGenerator.new()


func _init(w: Node) -> void:
	world = w
	name = "Taxis"
	_rng.randomize()
	for i in CarLooks.cars().size():
		if CarLooks.car(i).id == &"robotaxi":
			_type = i


func _ready() -> void:
	stage = TaxiStage.new(self)
	add_child(stage)
	for cause: StringName in TaxiCall.NAMES:
		world.talk.conditions[StringName("taxi_%s" % cause)] = func() -> bool: return call_now() != null and call_now().is_open() and call_now().id() == cause
	world.talk.conditions[&"taxi_free"] = func() -> bool: return call_now() == null or call_now().stage == TaxiCall.Stage.FREE


func me() -> int:
	return Net.my_id()


func decides() -> bool:
	return not Net.is_online() or Net.is_host()


func desk() -> TaxiDesk:
	return Game.sim.taxis if Game.sim else null


func board() -> GigBoard:
	return Game.sim.gigs


## Der laufende Einsatz, null = keiner
func call_now() -> TaxiCall:
	return Game.sim.taxis.call if Game.sim else null


## Steht gerade ein Taxi und wartet?
func waiting() -> TaxiCall:
	var c := call_now()
	return c if c and c.is_open() else null


func job() -> GigData:
	return board().find(GigBoard.TAXI)


# --- Host: Ablauf ---------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_watch += delta
	if _watch < WATCH or Game.sim == null:
		return
	var passed := _watch
	_watch = 0.0
	_mark_place()
	if decides() and _step == Step.IDLE and call_now():      # aus einem Spielstand: Das Auto dazu gibt es nicht mehr
		_spot = call_now().pos                 # dort liegen noch seine Pylone
		_retry()
	if decides() and world.traffic.enabled:
		_work(passed)
		_tidy(passed)


func _go(step: Step) -> void:
	_step = step
	_t = 0.0


func _work(passed: float) -> void:
	_t += passed
	var now: float = Game.sim.time_h
	if _step >= Step.DRIVE and not world.traffic.sim.cars.has(_car):
		_lost()                                # Auto weg (Verkehr aus, abgeräumt)
		return
	match _step:
		Step.IDLE:
			if desk().due(board(), now, Game.sim.clock.day, Game.sim.clock.hours):
				_plan()
		Step.CALL:
			if not world.traffic.spawner.viewers.is_empty():
				_car = world.traffic.spawner.send(_type, _trips, _stop, _look)
			if _car:
				desk().begin(_cause, _car.id)
				_go(Step.DRIVE)
				Game.send_state()
			elif _t > CALL_S:
				_retry()
		Step.DRIVE:
			if _car.is_parked():
				_go(Step.RING)
			elif _car.errand == TrafficCar.Errand.LEAVING or _t > DRIVE_S:
				world.traffic.sim.dismiss(_car)
				_retry()
		Step.RING:
			if call_now().cause != TaxiCall.Cause.RING:
				_open()
			elif _hidden_place() or _shown and world.traffic.visuals.has(_car.id):
				_draw_circle()
				_open()
			elif _t > RING_S:
				desk().change(TaxiCall.Cause.CAPTCHA)
				_open()
		Step.WAIT:
			_watch_bumps()
			if call_now().cause == TaxiCall.Cause.RING:
				_watch_ring()
			if _step == Step.WAIT and call_now().expired(now):
				_give_up()
		Step.THANKS:
			if _t > THANKS_S:
				world.traffic.sim.dismiss(_car)
				desk().close()
				_reset()
				Game.send_state()


## Ort, Ursache und Anfahrt für den nächsten Einsatz
func _plan() -> void:
	var g: LaneGraph = world.traffic.graph
	var data := CarLooks.car(_type)
	var keep := PackedVector3Array()
	for site: StringName in [Garage.SITE, Hall.SITE, Datacenter.SITE]:
		var door: Vector3 = world.parcel_place(site).origin
		keep.append(door)
		keep.append(CourierService.street(site, door, world.valley))
	keep.append(TownPlan.SHOP)
	var spots := BreakdownSpot.all(g, _center(), data, keep)
	var rank := {}
	for s in spots:
		rank[s] = absf(s.cost - LIKES) / LIKES + _rng.randf() * 1.6
	spots.sort_custom(func(a: ErrandRoute.Stop, b: ErrandRoute.Stop) -> bool: return rank[a] < rank[b])
	for s in spots.slice(0, 6):
		_trips = ErrandRoute.trips(g, s, data)
		if not _trips.is_empty():
			_stop = s
			_cause = desk().pick(_rng)
			_look = _pick_look()
			_go(Step.CALL)
			return
	_retry()


## Dort, wo die Spieler sind: am liebsten um die Garage
func _center() -> Vector3:
	var home: Vector3 = world.garage.global_position
	var all: Array[Vector3] = []
	for b: Blob in world.blobs.values():
		if b.has_meta("dummy"):
			continue
		if b.global_position.distance_to(home) < HOME:
			return home
		all.append(b.global_position)
	return all[_rng.randi() % all.size()] if not all.is_empty() else home


## Aussehen ohne eigenen Pylon auf der Haube, damit nur einer der Schuldige sein kann
func _pick_look() -> int:
	var pick := 0
	for _i in 20:
		pick = CarLooks.pick_seed(_rng, _type)
		if not CarLooks.look(_type, pick).wears(CarLooks.car(_type), &"Cone"):
			break
	return pick


func _reset() -> void:
	_car = null
	_shown = false
	_ring.clear()
	_go(Step.IDLE)


func _retry() -> void:
	desk().drop(Game.sim.time_h, _rng, true)
	_reset()
	Game.send_state()


func _lost() -> void:
	var c := call_now()
	if c and c.stage == TaxiCall.Stage.FREE:   # schon bezahlt
		desk().close()
	else:
		desk().drop(Game.sim.time_h, _rng, c == null or not c.is_open())
	_reset()
	Game.send_state()


func pose() -> Transform3D:
	return world.traffic.pose_of(_car)


func _open() -> void:
	var c := call_now()
	var at := pose()
	_spot = at.origin
	_bumped = _car.hazard > 1.0
	c.stuck(at.origin, String(world.traffic.graph.net.roads[world.traffic.graph.lanes[_car.lane].road].get("name", "")), Game.sim.time_h)
	c.left = _ring.size()
	c.total = c.left
	if c.cause == TaxiCall.Cause.CAPTCHA:
		round = CaptchaRound.new()
		round.deal(_rng, _profit())
		_share_round()
	Game.sim.report({"type": &"taxi_stuck", "boss": job().boss, "road": c.road, "cause": c.id(), "pay": job().pay, "tip": job().tip, "first": desk().helped == 0})
	_go(Step.WAIT)
	Game.send_state()


func _give_up() -> void:
	Game.sim.report({"type": &"taxi_over", "boss": job().boss, "text": _pick(job().lines[&"gone"])})
	world.traffic.sim.dismiss(_car)
	desk().drop(Game.sim.time_h, _rng)
	_reset()
	Game.send_state()


## Geschafft: auszahlen, bedanken, gleich weiterfahren.
func _solve(peer: int) -> void:
	var c := call_now()
	var day := Game.sim.clock.day
	var hours := Game.sim.clock.hours
	c.help(Net.player_name(peer))
	var got := desk().solve(board(), Game.sim.time_h, day, hours, _rng)
	Game.sim.ledger.book(got.pay + got.tip, GigBoard.CATEGORY, job().title, Game.sim.time_h)
	Game.sim.report({"type": &"taxi_done", "cash": got.pay + got.tip, "tip": got.tip, "left": board().tours_left(GigBoard.TAXI, day, hours)})
	_paid(got.pay, got.tip)
	if Net.is_online():
		_paid.rpc(got.pay, got.tip)
	world.sync.fx_all(&"sound", c.pos + Vector3.UP * 1.6, ["taxi_joy", 0.0, 1.0])
	world.sync.fx_all(&"sound", c.pos + Vector3.UP * 1.2, ["ui_cash", -6.0, 1.0])
	_speak(peer, _pick(job().lines[c.id()]))
	_go(Step.THANKS)
	Game.send_state()


@rpc("authority", "call_remote", "reliable")
func _paid(pay: float, tip: float) -> void:
	if world.hud:
		world.hud.toast(tr("Robotaxi set free: %s, tip %s") % [Fmt.money(pay), Fmt.money(tip)] if tip > 0.0 else tr("Robotaxi set free: %s, no tip") % Fmt.money(pay), UiKit.MINT)


func _pick(lines: PackedStringArray) -> String:
	return lines[_rng.randi() % lines.size()]


## Das Taxi sagt einen Satz; redet es gerade mit jemandem, hört dieses Gespräch auf.
func _speak(peer: int, line: String) -> void:
	world.talk.hush(KEY)
	if not world.talk.tell(peer, KEY, line):
		_tell(peer, line)


func _tell(peer: int, line: String) -> void:
	if peer == me():
		_told(line)
	else:
		_told.rpc_id(peer, line)


@rpc("authority", "call_remote", "reliable")
func _told(line: String) -> void:
	if world.hud:
		world.hud.toast("%s: %s" % [tr("Robotaxi"), tr(line)], Palette.WHITE)


## Ein Van ist dagegen gefahren: Der Verkehr setzt dann den Warnblinker neu (TrafficSim.bump).
func _watch_bumps() -> void:
	var hit := _car.hazard > 1.0
	if hit and not _bumped:
		call_now().bumps += 1
		var driver := int(world.van.seats.seats[0]) if world.van else 0
		_speak(driver if driver != 0 else me(), _pick(job().lines[&"bumped"]))
		Game.send_state()
	_bumped = hit


func _profit() -> bool:
	var l := Game.sim.ledger
	return l.revenue_per_day(Game.sim.time_h) > l.opex_per_day(Game.sim.time_h)


# --- Pylon auf der Scheibe ------------------------------------------------------------------------

## Der eigene Blob hat ihn losgerüttelt.
func pull() -> void:
	if decides():
		_host_pull(me())
	else:
		_req_pull.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _req_pull() -> void:
	if Net.is_host():
		_host_pull(multiplayer.get_remote_sender_id())


func _near(peer: int) -> Blob:
	var guest: Blob = world.blobs.get(peer)
	return guest if guest and _car and guest.global_position.distance_to(pose().origin) < REACH else null


func _host_pull(peer: int) -> void:
	var guest := _near(peer)
	if guest == null or _step != Step.WAIT or call_now().cause != TaxiCall.Cause.CONE:
		return
	var it: ItemInstance = world.make_item(CONE)
	var from := pose() * TaxiStage.NOSE
	var full: Prop = guest.carried if guest.carried else guest.remote_load
	world.spawn_prop(it, from, Vector3.ZERO if not is_instance_valid(full) else from.basis.y * 2.6)
	if not is_instance_valid(full):
		if peer == me():
			_hand_over(it.uid)
		else:
			_hand_over.rpc_id(peer, it.uid)
	_litter[it.uid] = 0.0
	world.sync.fx_all(&"sound", from.origin, ["cone_pop", 0.0, 1.0])
	_solve(peer)


@rpc("authority", "call_remote", "reliable")
func _hand_over(uid: int) -> void:
	var p: Prop = world.prop(uid)
	if p and world.local_blob:
		world.local_blob.pick_up(p)


# --- Ring aus Pylonen -----------------------------------------------------------------------------

func _draw_circle() -> void:
	var data := _car.data
	var xf := pose()
	for p in TaxiCall.ring(data.width, data.span):
		var it: ItemInstance = world.make_item(CONE)
		var at := _even(xf * p, (xf.basis.x * signf(p.x)).normalized())
		at.y += it.data.size.y * 0.5 + 0.01
		var turn := Basis(Vector3.UP, atan2(-(p.x), -(p.z)) + xf.basis.get_euler().y + _rng.randf_range(-0.3, 0.3))
		if world.is_place_free(Transform3D(turn, at), it.data.size):
			world.spawn_prop(it, Transform3D(turn, at))
			_ring[it.uid] = {"held": false, "gone": false}
	if _ring.size() < 3:                       # da steht schon etwas
		desk().change(TaxiCall.Cause.CAPTCHA)


## Ebener Fleck für einen Pylon: Auf der Bordsteinkante kippt er um, dann rückt er ein Stück nach außen.
func _even(at: Vector3, out: Vector3) -> Vector3:
	var best := at
	var least := INF
	for i in 7:
		var p := at + out * (0.1 * i)
		var h: Array[float] = []
		for c: Vector3 in [Vector3.ZERO, Vector3(0.19, 0, 0.19), Vector3(-0.19, 0, 0.19), Vector3(0.19, 0, -0.19), Vector3(-0.19, 0, -0.19)]:
			h.append(_ground(p + c))
		var step: float = h.max() - h.min()
		if step < least - 0.005:
			least = step
			best = Vector3(p.x, h.max(), p.z)
		if least < 0.035:
			break
	return best


func _ground(at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.5, at + Vector3.DOWN * 3.0, 1)
	var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else world.valley.height(at.x, at.z)


func _watch_ring() -> void:
	var c := call_now()
	var inv := pose().affine_inverse()
	var left := 0
	var last := 0
	for uid: int in _ring:
		var e: Dictionary = _ring[uid]
		if e.gone:
			continue
		var p: Prop = world.prop(uid)
		if p and p.is_carried():
			e.held = true
			for id: int in p.holds:
				c.help(Net.player_name(id))
				last = id
		if p and TaxiCall.blocks(inv * p.global_position, _car.data.width, _car.data.span):
			left += 1
			continue
		e.gone = true
		if not e.held:                         # umgefahren oder weggetreten
			c.knocked += 1
			last = _closest(pose().origin)
			c.help(Net.player_name(last))
	if left == c.left:
		return
	c.left = left
	if left == 0:
		for uid: int in _ring:
			_litter[uid] = 0.0
		_solve(last if last != 0 else _closest(pose().origin))
	else:
		Game.send_state()


func _closest(at: Vector3) -> int:
	var best := me()
	var dist := INF
	for id: int in world.blobs:
		var b: Blob = world.blobs[id]
		if not b.has_meta("dummy") and b.global_position.distance_to(at) < dist:
			dist = b.global_position.distance_to(at)
			best = id
	return best


# --- CAPTCHA --------------------------------------------------------------------------------------

func toggle(i: int) -> void:
	if decides():
		_host_toggle(me(), i)
	else:
		round.toggle(i, me())                  # gleich zeigen, der Host schickt den gültigen Stand
		round_changed.emit()
		_req_toggle.rpc_id(1, i)


func submit() -> void:
	if decides():
		_host_submit(me())
	else:
		_req_submit.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _req_toggle(i: int) -> void:
	if Net.is_host():
		_host_toggle(multiplayer.get_remote_sender_id(), i)


@rpc("any_peer", "call_remote", "reliable")
func _req_submit() -> void:
	if Net.is_host():
		_host_submit(multiplayer.get_remote_sender_id())


func _solving(peer: int) -> bool:
	return _step == Step.WAIT and call_now().cause == TaxiCall.Cause.CAPTCHA and _near(peer) != null


func _host_toggle(peer: int, i: int) -> void:
	if not _solving(peer):
		return
	round.toggle(i, peer)
	call_now().help(Net.player_name(peer))
	_share_round()


func _host_submit(peer: int) -> void:
	if not _solving(peer):
		return
	var ok := round.submit(_profit())
	call_now().help(Net.player_name(peer))
	call_now().solved = round.solved
	if not ok:
		call_now().wrong += 1
	world.sync.fx_all(&"sound", call_now().pos + Vector3.UP * 1.2, ["success" if ok else "taxi_no", -8.0 if ok else -3.0, 1.0])
	_share_round()
	if round.is_done():
		_solve(peer)
	else:
		if not ok:
			_speak(peer, _pick(job().lines[&"wrong"]))
		Game.send_state()


func _share_round() -> void:
	round_changed.emit()
	if Net.is_online():
		_round.rpc(round.view())


@rpc("authority", "call_remote", "reliable")
func _round(view: Dictionary) -> void:
	round.show(view)
	round_changed.emit()


# --- Aufräumen ------------------------------------------------------------------------------------

func _hidden(at: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	return CourierExit.hidden(at, world.traffic.spawner.viewers, func(from: Vector3, to: Vector3) -> bool:
		return not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty())


## Sieht gerade niemand auf das Auto und den Platz ringsum?
func _hidden_place() -> bool:
	var xf := pose()
	return TaxiCall.ring(_car.data.width, _car.data.span).all(func(p: Vector3) -> bool: return _hidden(xf * p))


## Übrige Pylone verschwinden, wenn niemand hinsieht. Wer einen weit genug wegträgt, darf ihn behalten.
func _tidy(passed: float) -> void:
	var cones: Array[Prop] = []
	for p: Prop in world.all_props():
		if p.data.id == CONE and not (_ring.has(p.uid()) and _step == Step.WAIT):
			cones.append(p)
	for uid: int in _litter.keys():
		if world.prop(uid) == null:
			_litter.erase(uid)
	for p in cones:
		if p.is_carried():
			_litter[p.uid()] = 0.0
			continue
		_litter[p.uid()] = float(_litter.get(p.uid(), 0.0)) + passed
		var near := _spot.is_finite() and p.global_position.distance_to(_spot) < SOUVENIR
		if _litter[p.uid()] > TIDY_S and (near or cones.size() > MAX_CONES or world.traffic.graph.covers(p.global_position)) and _hidden(p.global_position):
			world.remove_prop(p)
			return                             # einer nach dem anderen


# --- App, Karte und Ziel --------------------------------------------------------------------------

func set_on_call(on: bool) -> void:
	if decides():
		_host_on_call(on)
	else:
		_req_on_call.rpc_id(1, on)


@rpc("any_peer", "call_remote", "reliable")
func _req_on_call(on: bool) -> void:
	if Net.is_host():
		_host_on_call(on)


func _host_on_call(on: bool) -> void:
	desk().on_call = on
	Game.send_state()


## Der Ort des Taxis gilt fürs Navi wie jeder andere, solange es steht.
func _mark_place() -> void:
	var places: Places = world.get("places")
	if places == null:
		return
	var c := waiting()
	if c:
		places.moving[GigBoard.TAXI] = {"id": GigBoard.TAXI, "name": tr("Robotaxi"), "pos": Vector2(c.pos.x, c.pos.z), "kind": Places.PIN, "icon": "robotaxi", "sign": false}
	else:
		places.moving.erase(GigBoard.TAXI)


## Ziel für GoalTracker, solange man beim wartenden Taxi ist (leer = nicht)
func goal() -> Dictionary:
	var c := waiting()
	var b: Blob = world.local_blob
	if c == null or not is_instance_valid(b) or b.global_position.distance_to(c.pos) > NEAR_GOAL:
		return {}
	return GigViews.taxi_goal(c)


func snapshot() -> Dictionary:
	return round.view() if round.is_running() else {}


func apply_snapshot(d: Variant) -> void:
	if d is Dictionary and not (d as Dictionary).is_empty():
		_round(d)


# --- Vorführen und prüfen (--robotaxi, --taxitest) --------------------------------------------------

## Host: Taxi steht sofort da, ohne Anfahrt. at: Punkt, in dessen Nähe
func place_now(cause: TaxiCall.Cause, at: Vector3) -> void:
	if _step != Step.IDLE:
		return
	board().tipped = true
	var g: LaneGraph = world.traffic.graph
	var data := CarLooks.car(_type)
	var spots := BreakdownSpot.all(g, at, data)
	spots.sort_custom(func(a: ErrandRoute.Stop, b: ErrandRoute.Stop) -> bool: return a.cost < b.cost)
	if spots.is_empty():
		push_warning("Kein Platz für ein Robotaxi bei %s" % at)
		return
	var s := spots[0]
	_car = world.traffic.sim.add(_type, _pick_look(), s.lane, s.s, 0.0)
	_car.errand = TrafficCar.Errand.STOPPED
	_car.stop_lane = s.lane
	_car.stop_s = s.s
	var lane := g.lanes[s.lane]
	_car.off = (BreakdownSpot.pose(lane, s.s, data).origin - lane.at(s.s)).dot(lane.heading(s.s).cross(Vector3.UP).normalized())
	_car.off_rear = _car.off
	_car.off_goal = _car.off
	desk().begin(cause, _car.id)
	_shown = true
	_go(Step.RING)
