class_name GigViews
extends RefCounted
## Texte der Minijobs für Telefon, Karte und Zielkarte. Rechnet aus GigBoard und Uhr, ohne Nodes.

const State := PizzaRun.State


## Bildschirm „Gigs“: {"jobs": [{id, title, icon, pitch, boss_text, pay_text, left_text, open, book, duty}], "run": {} oder
## {title, orders: [{title, body, tone, heat, neat}], can_quit}, "earners": [[Name, Betrag]], "total_text"}
## „book“ ist das Fangbuch beim Angeln, siehe catch_book(), sonst leer. „duty“ gibt es nur bei den Robotaxis: {on, text}
static func phone(sim: GameSim) -> Dictionary:
	var out := {"jobs": [], "run": {}, "earners": [], "total_text": ""}
	if sim == null:
		return out
	var board := sim.gigs
	for j in board.jobs:
		if j.id == GigBoard.FISHING:
			out.jobs.append(_fishing(sim, j))
			continue
		if j.id == GigBoard.TAXI:
			out.jobs.append(_taxi(sim, j))
			continue
		var left := board.tours_left(j.id, sim.clock.day, sim.clock.hours)
		var no := board.refusal(j.id, sim.clock.day, sim.clock.hours)
		out.jobs.append({"id": j.id, "title": Fmt.t(j.title), "icon": j.icon, "pitch": Fmt.t(j.pitch), "place": j.place,
			"boss_text": Fmt.t("%s · open %s") % [Fmt.t(j.boss), j.hours_text()],
			"pay_text": Fmt.t("%s a door, up to %s tip") % [Fmt.money(j.pay), Fmt.money(j.tip)],
			"left_text": Fmt.t(no) if no != "" else Fmt.t("%d of %d tours left today") % [left, j.tours_per_day], "open": no == "", "book": {}, "duty": {}})
	out.jobs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _rank(a) < _rank(b))
	if board.run:
		out.run = {"title": Fmt.t(board.find(board.run.gig).title), "orders": range(board.run.orders.size()).map(func(i: int) -> Dictionary: return order(board.run, i, sim.time_h))}
	out.earners = board.earners().slice(0, 4).map(func(e: Array) -> Array: return [e[0], Fmt.money(e[1])])
	out.total_text = Fmt.money(board.total())
	return out


## Ein wartendes Taxi steht oben, das Angeln mit seinem langen Fangbuch immer unten.
static func _rank(job: Dictionary) -> int:
	match job.id:
		GigBoard.TAXI:
			return 0 if job.open else 2
		GigBoard.FISHING:
			return 3
	return 1


## Angeln hat keine Touren: Statt der Bestellungen stehen hier Preise, Marktlage und das Fangbuch.
static func _fishing(sim: GameSim, j: GigData) -> Dictionary:
	var worth := []
	for f in FishBook.fish():
		if not f.junk:
			worth.append_array([f.worth(f.kg.x), f.worth(f.kg.y)])
	return {"id": j.id, "title": Fmt.t(j.title), "icon": j.icon, "pitch": Fmt.t(j.pitch), "place": j.place,
		"boss_text": Fmt.t("%s · open around the clock") % Fmt.t(j.boss),
		"pay_text": Fmt.t("%s to %s a fish, by weight and rarity") % [Fmt.money(worth.min()), Fmt.money(worth.max())],
		"left_text": FishText.market(sim.fishing, sim.clock.day, sim.clock.hours), "open": true, "book": catch_book(sim.fishing), "duty": {}}


## Robotaxis kommen von selbst: Statt eines Wegs zum Chef gibt es einen Schalter und, wenn eins steht, den Weg dorthin.
static func _taxi(sim: GameSim, j: GigData) -> Dictionary:
	var desk := sim.taxis
	var left := sim.gigs.tours_left(j.id, sim.clock.day, sim.clock.hours)
	var stuck := desk.call != null and desk.call.is_open()
	return {"id": j.id, "title": Fmt.t(j.title), "icon": j.icon, "pitch": Fmt.t(j.pitch), "place": j.place,
		"boss_text": Fmt.t("%s · open around the clock") % Fmt.t(j.boss),
		"pay_text": Fmt.t("%s a rescue, up to %s tip") % [Fmt.money(j.pay), Fmt.money(j.tip)],
		"left_text": taxi_state(sim, left), "open": stuck, "book": {},
		"duty": {"on": desk.on_call, "text": Fmt.t("On call: they text when one is stuck")}}


static func taxi_state(sim: GameSim, left: int) -> String:
	var c := sim.taxis.call
	if c and c.is_open():
		return (Fmt.t("One is stuck on %s, blinking") % c.road) if c.road != "" else Fmt.t("One is stuck near you, blinking")
	if not sim.taxis.on_call:
		return Fmt.t("Off duty. The taxis apologize to each other.")
	if left == 0:
		return Fmt.t("That was enough humanity for today")
	return Fmt.t("All taxis moving · %d of %d rescues left today") % [left, sim.gigs.find(GigBoard.TAXI).tours_per_day]


## Fangbuch: {"head", "share", "rows": [{id, name, icon, tier, color, known, body}]}, die Seltensten zuletzt.
## Was noch niemand gefangen hat, bleibt ein Schatten, seine Stufe steht aber schon da.
static func catch_book(book: FishBook) -> Dictionary:
	var fish := FishBook.fish()
	var rows := []
	for f in fish:
		var e := book.entry(f.id)
		var known := not e.is_empty()
		rows.append({"id": f.id, "name": Fmt.t(f.display_name) if known else "???", "icon": f.icon, "tier": f.rarity as int, "known": known,
			"title": Fmt.t(FishRarity.title(f.rarity)), "color": FishRarity.color(f.rarity),
			"body": Fmt.t("%d caught · best %s, %s") % [int(e.n), FishText.kg(e.kg), e.who] if known else FishText.hint(f)})
	return {"head": Fmt.t("Catch book · %d of %d") % [book.species(), fish.size()], "share": float(book.species()) / maxf(fish.size(), 1.0), "rows": rows}


static func order(run: PizzaRun, i: int, now: float) -> Dictionary:
	var o := run.orders[i]
	var out := {"title": Fmt.t("No. %d · %s") % [int(o.number), Fmt.t(o.name)], "body": Fmt.t(o.what), "tone": &"neutral", "heat": -1.0, "neat": -1.0}
	match int(o.state):
		State.COUNTER:
			out.body = Fmt.t("%s, waiting at the counter") % Fmt.t(o.what)
		State.OUT:
			out.body = "%s, %s" % [Fmt.t(o.what), condition(run, i, now)]
			out.heat = run.heat(i, now)
			out.neat = run.neat(i)
			out.tone = &"warn"
		State.DONE:
			out.body = Fmt.t("Delivered: %s + %s tip") % [Fmt.money(o.pay), Fmt.money(o.tip)]
			out.tone = &"good"
	return out


## „71 °C, topping in place“
static func condition(run: PizzaRun, i: int, now: float) -> String:
	var n := run.neat(i)
	var top := "now a calzone" if bool(run.orders[i].flipped) else "topping in place" if n > 0.85 else "topping a bit off" if n > 0.45 else "topping all over the box"
	return "%s, %s" % [Fmt.temp(run.temp(i, now)), Fmt.t(top)]


## Kachel auf dem Startbildschirm
static func tile(sim: GameSim) -> String:
	if sim == null:
		return ""
	if sim.taxis.call and sim.taxis.call.is_open():
		return Fmt.t("A taxi needs help")
	if sim.gigs.run:
		return Fmt.t("%d of %d done") % [sim.gigs.run.count(State.DONE), sim.gigs.run.orders.size()]
	return Fmt.t("%d tours left") % sim.gigs.tours_left(GigBoard.PIZZA, sim.clock.day, sim.clock.hours)


## Zielkarte auf der Tour, wie GoalGuide.plan(), dazu „head“, „progress“ (Wärme) und „point“
static func goal(run: PizzaRun, now: float, at: Vector3) -> Dictionary:
	var i := run.next()
	var o := run.orders[i]
	return {"target": &"pizza", "title": Fmt.t("%s for No. %d") % [Fmt.t(o.what), int(o.number)], "urgent": false, "point": at,
		"head": Fmt.t("Gig · %d of %d") % [run.count(State.DONE) + 1, run.orders.size()], "progress": run.heat(i, now),
		"hint": Fmt.t("%s. Bring the boxes to the door and ring.") % condition(run, i, now)}


## Zielkarte neben einem wartenden Robotaxi
static func taxi_goal(c: TaxiCall) -> Dictionary:
	var out := {"target": &"robotaxi", "urgent": false, "point": c.pos + Vector3.UP * 2.3, "head": Fmt.t("Gig · Human in the Loop"), "progress": -1.0}
	match c.cause:
		TaxiCall.Cause.CONE:
			out.title = Fmt.t("Pull the cone off the windshield")
			out.hint = Fmt.t("Stand in front of the taxi and hold E.")
		TaxiCall.Cause.RING:
			out.title = Fmt.t("Carry the cones away")
			out.hint = Fmt.t("%d of %d still in the way. Knocking them over works too, but costs tip.") % [c.left, c.total]
			out.progress = 1.0 - float(c.left) / maxf(c.total, 1.0)
		TaxiCall.Cause.CAPTCHA:
			out.title = Fmt.t("Prove that it is not a robot")
			out.hint = Fmt.t("Press E at the tablet on its door. %d of %d solved.") % [c.solved, CaptchaRound.NEED]
			out.progress = float(c.solved) / CaptchaRound.NEED
	return out


## Offene Adressen, der Stapel, das wartende Robotaxi und die Schwärme für die Karte (Einträge wie in MapView)
static func marks(world: Node) -> Array[Dictionary]:
	var out := _shoals(world)
	var taxis: TaxiSync = world.get("taxis")
	var c := taxis.waiting() if taxis else null
	if c and Game.waypoint.get("place", &"") != GigBoard.TAXI:
		out.append({"kind": MapView.FAVOR, "pos": Vector2(c.pos.x, c.pos.z), "label": Fmt.t("Stuck robotaxi"), "icon": "robotaxi", "color": UiKit.BUTTER})
	var gigs: GigSync = world.get("gigs")
	if gigs == null or gigs.run() == null:
		return out
	var run := gigs.run()
	for i in run.orders.size():
		var o := run.orders[i]
		var at := gigs.door_of(o.lot).origin
		if int(o.state) != State.DONE and at.is_finite() and not (i == run.next() and gigs.on_tour()):
			out.append({"kind": MapView.FAVOR, "pos": Vector2(at.x, at.z), "label": Fmt.t("Pizza for No. %d") % int(o.number), "icon": "pizza", "color": UiKit.CORAL_BG})
	var p := gigs.stack()
	if p and not gigs.on_tour():
		out.append({"kind": MapView.FAVOR, "pos": Vector2(p.global_position.x, p.global_position.z), "label": Fmt.t("Your pizzas"), "icon": "pizza", "color": UiKit.BUTTER})
	return out


## Gute Stellen zeigt die Karte nur dem, der eine Rute dabeihat. Den Schimmer verrät sie nicht: Den muss man sehen.
static func _shoals(world: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var fishing: FishingSync = world.get("fishing")
	var blob: Blob = world.get("local_blob")
	if fishing == null or blob == null or not blob.inventory.all_items().any(func(it: ItemInstance) -> bool: return it.data.id == FishingSync.ROD):
		return out
	for s in fishing.spots():
		out.append({"kind": MapView.FAVOR, "pos": s.pos, "label": Fmt.t("Gulls circling"), "icon": "fish", "color": UiKit.SKY})
	return out
