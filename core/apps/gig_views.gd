class_name GigViews
extends RefCounted
## Texte der Minijobs für Telefon, Karte und Zielkarte. Rechnet aus GigBoard und Uhr, ohne Nodes.

const State := PizzaRun.State


## Bildschirm „Gigs“: {"jobs": [{id, title, icon, pitch, boss_text, pay_text, left_text, open}], "run": {} oder
## {title, orders: [{title, body, tone, heat, neat}], can_quit}, "earners": [[Name, Betrag]], "total_text"}
static func phone(sim: GameSim) -> Dictionary:
	var out := {"jobs": [], "run": {}, "earners": [], "total_text": ""}
	if sim == null:
		return out
	var board := sim.gigs
	for j in board.jobs:
		var left := board.tours_left(j.id, sim.clock.day, sim.clock.hours)
		var no := board.refusal(j.id, sim.clock.day, sim.clock.hours)
		out.jobs.append({"id": j.id, "title": Fmt.t(j.title), "icon": j.icon, "pitch": Fmt.t(j.pitch), "place": j.place,
			"boss_text": Fmt.t("%s · open %s") % [Fmt.t(j.boss), j.hours_text()],
			"pay_text": Fmt.t("%s a door, up to %s tip") % [Fmt.money(j.pay), Fmt.money(j.tip)],
			"left_text": Fmt.t(no) if no != "" else Fmt.t("%d of %d tours left today") % [left, j.tours_per_day], "open": no == ""})
	if board.run:
		out.run = {"title": Fmt.t(board.find(board.run.gig).title), "orders": range(board.run.orders.size()).map(func(i: int) -> Dictionary: return order(board.run, i, sim.time_h))}
	out.earners = board.earners().slice(0, 4).map(func(e: Array) -> Array: return [e[0], Fmt.money(e[1])])
	out.total_text = Fmt.money(board.total())
	return out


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


## Offene Adressen und der Stapel für die Karte (Einträge wie in MapView)
static func marks(world: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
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
