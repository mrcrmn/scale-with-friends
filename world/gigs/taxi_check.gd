class_name TaxiCheck
extends Node
## --taxitest: Host und Gast helfen drei Robotaxis. Das erste kommt von selbst angefahren, der Gast zieht ihm den
## Pylon ab. Beim zweiten trägt der Gast die Hälfte des Rings weg, den Rest wirft der Host um. Das CAPTCHA des
## dritten geht erst daneben, dann klicken beide zusammen. Exit-Code 0/1. show() stellt die Lagen für --robotaxi her.

const TIMEOUT := 130.0
const LOADING := 90.0

var world: Node
var _t := 0.0
var _alone := true                 ## bis der Gast da ist
var _over := false
var _step := "Start"
var _said := {}


func _init(w: Node) -> void:
	world = w
	name = "TaxiCheck"


func _ready() -> void:
	if Net.is_host():
		_host.call_deferred()
	else:
		_guest.call_deferred()


func _process(delta: float) -> void:
	_t += delta
	if _t > (LOADING if _alone else TIMEOUT) and not _over:
		var c: TaxiCall = world.taxis.call_now()
		_finish(false, "Zeitüberschreitung bei „%s“ (Schritt %d, Einsatz %s)" % [_step, world.taxis._step, c.to_dict() if c else {}])


# --- Hinstellen (auch für --robotaxi) ---------------------------------------------------------------

static func pose(w: Node) -> Transform3D:
	var c: TaxiCall = w.taxis.call_now()
	var v: TrafficVisual = w.traffic.visuals.get(c.car) if c else null
	return v.global_transform if v else Transform3D(Basis(), Vector3.INF)


## Eigenen Blob neben das Taxi stellen: at und look in Fahrzeugkoordinaten (vorn ist −Z)
static func beside(w: Node, at: Vector3, look: Vector3) -> void:
	var xf := pose(w)
	var p := xf * at
	p.y = maxf(w.valley.height(p.x, p.z), xf.origin.y) + 0.12
	GigCheck.go(w, p, xf * look)


## --robotaxi cone|ring|captcha[:side|:open|:free]
static func show(w: Node, mode: String) -> void:
	var tree := w.get_tree()
	while w.local_blob == null or not w.traffic.enabled or w.traffic.graph == null:
		await tree.process_frame
	await tree.create_timer(0.5).timeout
	var part := mode.split(":")
	w.taxis.place_now(TaxiCall.cause_of(StringName(part[0])), w.garage.global_position)
	while w.taxis.waiting() == null or not w.traffic.visuals.has(w.taxis.waiting().car):
		await tree.process_frame
	await tree.create_timer(0.3).timeout
	var how := part[1] if part.size() > 1 else ""
	if how == "side" or part[0] == "captcha":
		beside(w, Vector3(3.1, 0, -1.2) if how == "side" else Vector3(2.1, 0, -0.45), Vector3(0.6, 1.0, -0.45))
	else:
		beside(w, Vector3(0.9, 0, -5.4) if part[0] == "ring" else Vector3(0.35, 0, -4.0), Vector3(0, 1.0, -1.0))
	if Args.phone != "" and w.phone:
		w.phone.open(StringName(Args.phone))
	await tree.create_timer(1.4).timeout
	match how:
		"open":
			if w.taxis.stage.tablet:
				w.taxis.stage.tablet.open(w.local_blob)
		"free":
			await tree.create_timer(1.6).timeout
			w.taxis._solve(w.taxis.me())


# --- Host -----------------------------------------------------------------------------------------

func _host() -> void:
	_step = "auf den Gast warten"
	if not await _until(func() -> bool: return _said.has("da")):
		return
	_alone = false
	_t = 0.0
	Game.sim.clock.hours = 13.0
	var t: TaxiSync = world.taxis
	_step = "Taxi fährt von selbst vor"
	t.board().tipped = true
	t.desk().next_h = 0.0
	if not await _until(func() -> bool: return t.waiting() != null):
		return
	print("TAXITEST Host: nach %.0f s steht eins auf %s, %.0f m von der Garage" % [_t, t.waiting().road, t.waiting().pos.distance_to(world.garage.global_position)])
	if t.waiting().cause != TaxiCall.Cause.CONE:
		_finish(false, "der erste Einsatz ist nicht der Pylon")
		return
	_step = "Gast zieht den Pylon ab"
	if not await _until(func() -> bool: return _said.has("pylon")):
		return
	if absf(_paid() - 200.0) > 0.01 or t._car == null or t._car.errand != TrafficCar.Errand.STOPPED:
		_finish(false, "Pylon: Lohn %.0f €" % _paid())
		return
	if not await _until(func() -> bool: return t.call_now() == null):
		return
	if not world.traffic.sim.cars.any(func(c: TrafficCar) -> bool: return c.errand == TrafficCar.Errand.LEAVING):
		_finish(false, "das Taxi fährt nach dem Dank nicht weiter")
		return
	_step = "Ring aufstellen"
	t.place_now(TaxiCall.Cause.RING, world.garage.global_position)
	if not await _until(func() -> bool: return t.waiting() != null):
		return
	var c := t.waiting()
	await _wait(1.2)
	if c.cause != TaxiCall.Cause.RING or c.total < 5 or c.left != c.total:
		_finish(false, "der Ring steht nicht: %s" % c.to_dict())
		return
	_say("ring", true)
	_step = "Gast trägt drei Pylone weg"
	if not await _until(func() -> bool: return _said.has("drei")):
		return
	if c.left != c.total - 3 or c.knocked != 0:
		_finish(false, "nach dreimal Tragen: %s" % c.to_dict())
		return
	_step = "Rest umfahren"
	beside(world, Vector3(-3.4, 0, 0.6), Vector3(0, 1.0, 0))      # wer danebensteht, war es
	await _wait(0.3)
	var total := c.total
	for uid: int in t._ring:
		var p: Prop = world.prop(uid)
		if not t._ring[uid].gone and p:
			p.linear_velocity = (p.global_position - pose(world).origin).normalized() * 9.0 + Vector3.UP * 3.0
	if not await _until(func() -> bool: return c.stage == TaxiCall.Stage.FREE):
		return
	var ring := _paid() - 200.0
	if c.knocked != total - 3 or ring < 150.0 or ring > 190.0 or c.helpers.size() < 2:
		_finish(false, "Ring: %.0f € für %s" % [ring, c.to_dict()])
		return
	print("TAXITEST Host: Ring aus %d weg, %.0f €" % [total, ring])
	_said.erase("drei")
	if not await _until(func() -> bool: return t.call_now() == null):
		return
	_step = "CAPTCHA"
	t.place_now(TaxiCall.Cause.CAPTCHA, world.garage.global_position)
	if not await _until(func() -> bool: return t.waiting() != null):
		return
	c = t.waiting()
	await _wait(0.5)
	beside(world, Vector3(2.2, 0, 0.5), Vector3(0.9, 1.0, -0.45))
	if not await _until(func() -> bool: return c.wrong == 1):
		return
	while c.is_open():
		_step = "CAPTCHA %d gemeinsam" % (c.solved + 1)
		var right := range(CaptchaRound.GRID).filter(func(i: int) -> bool: return t.round.is_right(i))
		for i: int in t.round.picked.keys():
			t.toggle(i)
		await _wait(0.3)
		var mine := right.slice(0, right.size() / 2)
		for i: int in mine:
			t.toggle(i)
		var solved := c.solved
		_say("kacheln", right.slice(right.size() / 2))
		if not await _until(func() -> bool: return c.solved > solved or c.wrong > 1):
			return
		if c.wrong > 1:
			_finish(false, "richtige Kacheln gelten als falsch")
			return
	var got := _paid() - 200.0 - ring
	if absf(got - 190.0) > 0.01:
		_finish(false, "CAPTCHA mit einem Fehler: %.0f €" % got)
		return
	if not await _until(func() -> bool: return _said.has("fertig")):
		return
	if t.desk().helped != 3 or t.board().tours_left(GigBoard.TAXI, Game.sim.clock.day, Game.sim.clock.hours) != 2 or absf(_paid() - t.board().total()) > 0.5:
		_finish(false, "%d geholfen, Beiträge %.0f von %.0f €" % [t.desk().helped, t.board().total(), _paid()])
		return
	_finish(true, "Host: drei Taxis frei, %.0f € verdient" % _paid())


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
	var t: TaxiSync = world.taxis
	if not await _until(func() -> bool: return world.sync.has_snapshot and world.local_blob != null and Game.sim != null):
		return
	_alone = false
	_t = 0.0
	var b: Blob = world.local_blob
	_say("da", true)
	_step = "auf das Taxi warten"
	if not await _until(func() -> bool: return t.waiting() != null and is_instance_valid(t.stage.cone) and t.stage.cone.is_inside_tree()):
		return
	t.pull()                                    # von der Garage aus: gilt nicht
	await _wait(0.5)
	if b.carried or t.waiting() == null:
		_finish(false, "Pylon quer durch die Stadt abgezogen")
		return
	_step = "Pylon abziehen"
	beside(world, Vector3(0.1, 0, -3.2), Vector3(0, 1.3, -1.6))
	if not await _until(func() -> bool: return b.focus == t.stage.cone):
		return
	if world.places.get_place(GigBoard.TAXI).is_empty() or world.goals.goal.is_empty():
		_finish(false, "Taxi fehlt auf der Karte")
		return
	b.input_enabled = true
	Input.action_press("interact")
	var held := await _until(func() -> bool: return b.carried != null and b.carried.data.id == TaxiSync.CONE)
	Input.action_release("interact")
	if not held:
		return
	if not await _until(func() -> bool: return t.waiting() == null and not is_instance_valid(t.stage.cone)):
		return
	await _wait(0.4)
	var key: String = world.talk.key_of(t.me())
	print("TAXITEST Gast: „%s“" % (TalkSync.line_of(world.talk.talks[key].beat) if key != "" else "sagt nichts"))
	if key != TaxiSync.KEY:
		_finish(false, "das Taxi bedankt sich nicht")
		return
	b.let_go()
	_say("pylon", true)
	_step = "auf den Ring warten"
	if not await _until(func() -> bool: return _said.has("ring") and t.waiting() != null and pose(world).origin.is_finite()):
		return
	await _wait(0.6)
	_step = "mit dem Taxi reden"
	beside(world, Vector3(2.9, 0, 0.6), Vector3(0, 1.0, 0.6))
	await _wait(0.4)
	world.talk.start(TaxiSync.KEY)
	if not await _until(func() -> bool: return world.talk.key_of(t.me()) == TaxiSync.KEY):
		return
	print("TAXITEST Gast: „%s“" % TalkSync.line_of(world.talk.talks[TaxiSync.KEY].beat))
	world.talk.leave()
	await _wait(0.2)
	for n in 3:
		_step = "Pylon %d wegtragen" % (n + 1)
		var left := t.waiting().left
		var data := CarLooks.car(t._type)
		var inv := pose(world).affine_inverse()
		var next: Prop = null
		for p: Prop in world.all_props():
			if p.data.id == TaxiSync.CONE and not p.is_carried() and TaxiCall.blocks(inv * p.global_position, data.width, data.span):
				next = p
		if next == null:
			_finish(false, "beim Gast steht kein Pylon mehr, beim Host %d" % left)
			return
		GigCheck.go(world, next.global_position + Vector3(0.0, -0.2, 0.0) + (next.global_position - pose(world).origin).normalized() * 1.1, next.global_position)
		await _wait(0.2)
		b.pick_up(next)
		if not await _until(func() -> bool: return b.carried == next):
			return
		await _wait(0.3)
		beside(world, Vector3(4.5 + n, 0, -8.0), Vector3(4.5 + n, 0.5, -12.0))
		await _wait(0.5)
		b.let_go()
		if not await _until(func() -> bool: return t.waiting() == null or t.waiting().left < left):
			return
	_say("drei", true)
	_step = "auf das CAPTCHA warten"
	if not await _until(func() -> bool: return t.waiting() != null and t.waiting().cause == TaxiCall.Cause.CAPTCHA and is_instance_valid(t.stage.tablet) and t.round.is_running()):
		return
	await _wait(1.0)
	beside(world, Vector3(2.25, 0, -0.45), Vector3(0.9, 1.0, -0.45))
	if not await _until(func() -> bool: return b.focus == t.stage.tablet):
		return
	t.stage.tablet.interact(b)
	await _wait(0.3)
	if not is_instance_valid(t.stage.tablet._overlay) or t.stage.tablet._overlay.tiles.size() != CaptchaRound.GRID:
		_finish(false, "das Tablet öffnet kein Fenster")
		return
	_step = "falsch antworten"
	for i in CaptchaRound.GRID:                 # alle neun: Das stimmt nie
		t.toggle(i)
	await _wait(0.4)
	if t.round.picked.size() != CaptchaRound.GRID:
		_finish(false, "%d Kacheln gewählt statt neun" % t.round.picked.size())
		return
	t.submit()
	while t.waiting():
		_step = "gemeinsam antworten"
		if not await _until(func() -> bool: return _said.has("kacheln") or t.waiting() == null):
			return
		if t.waiting() == null:
			break
		var list: Array = _said.kacheln
		_said.erase("kacheln")
		await _wait(0.3)
		for i: int in list:
			t.toggle(i)
		await _wait(0.3)
		t.submit()
		await _wait(0.6)
	if t.call_now() == null or t.call_now().helpers.size() != 2:
		_finish(false, "beim CAPTCHA haben nicht beide geholfen")
		return
	_say("fertig", true)
	_finish(true, "Gast: Pylon abgezogen, drei getragen, CAPTCHA gelöst")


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
	print("TAXITEST %s: %s" % ["ok" if ok else "FEHLER", text])
	await get_tree().create_timer(0.5).timeout
	get_tree().quit(0 if ok else 1)
