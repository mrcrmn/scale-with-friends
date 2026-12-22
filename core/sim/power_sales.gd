class_name PowerSales
extends RefCounted
## Verbindet den Stromverkauf (PowerMarket) mit der Firma: Überschuss und Stadtbedarf hinein, Geld, Meldungen
## und Stimmung heraus. Der verkaufte Strom geht über ValleyGrid.feed_in_kw ins Netz des Tals.
##
## Kassenbuch: „stromverkauf“ ist eine laufende Einnahme und zählt für Burn und Runway, denn Brennstoff und Wartung
## der Kraftwerke stehen als „strom“ auf der Kostenseite. In den monatlichen Umsatz (mrr) und damit in die Runden
## der Investoren geht er nicht ein. Vertragsstrafen sind einmalig („stadtstrafe“) und zählen wie SLA-Gutschriften nicht.

const INCOME := &"stromverkauf"
const PENALTY := &"stadtstrafe"
const FAVOR := &"gemeinde"

## Dank der Nachbarn, wenn eine neue Stufe erreicht ist (Wohlwollen)
const STAGE_MOOD := 0.12

## Was der Befehl AppCommands.TOWN_POWER kann
const CONTRACT := &"contract"
const CANCEL := &"cancel"
const LINE := &"line"
const ANSWER := &"answer"
const SWITCH := &"switch"
const ACTIONS: Array[StringName] = [CONTRACT, CANCEL, LINE, ANSWER, SWITCH]


static func step(sim: GameSim, dt: float) -> void:
	var m := sim.power_market
	var r := m.step(dt, {"now": sim.time_h, "hour": sim.clock.hours, "surplus_kw": sim.sources.surplus_kw,
		"town_kw": sim.valley.town_at(sim.clock.hours), "price_kwh": wholesale(sim),
		"scarce": sim.valley.state != ValleyGrid.OK, "training": sim.training != null and sim.training.is_busy()})
	sim.valley.feed_in_kw = m.sold_kw
	sim.ledger.book(float(r.income) * GameSim.ECON_SCALE, INCOME, "Power sold to the town", sim.time_h)
	if float(r.penalty) > 0.0:
		sim.ledger.book(-float(r.penalty) * GameSim.ECON_SCALE, PENALTY, "Power contract: short delivery", sim.time_h)
	for e: Dictionary in r.events:
		_react(sim, e)


## Großhandelspreis jetzt (€/kWh): Tageszeit, Ereignisse, Tageslaune und Knappheit im Netz
static func wholesale(sim: GameSim) -> float:
	return PowerGrid.price_at(sim.clock.hours) * sim.events.factor(&"power_price") * sim.valley.price_factor(sim.clock.day)


static func _react(sim: GameSim, e: Dictionary) -> void:
	match e.type:
		&"town_stage":
			if bool(e.up) and bool(e.first):
				_mood(sim, STAGE_MOOD)
		&"town_answer":
			_mood(sim, float(e.get("mood", 0.0)))
		&"town_penalty":
			e.penalty = float(e.penalty) * GameSim.ECON_SCALE
	e.company = sim.brand.company
	sim._emit(e)


## Stimmung vor der Garage: Wohlwollen oder ein bisschen Ärger
static func _mood(sim: GameSim, by: float) -> void:
	if is_zero_approx(by):
		return
	var home := sim.sites.main()
	var fp: Footprint = home.footprint
	var before := fp.stage
	if by > 0.0:
		fp.please(by)
	else:
		fp.upset(minf(fp.anger - by, 1.0))
	if fp.stage != before:
		sim._emit_neighbors(home, before)


# --- Befehle ---------------------------------------------------------------------------

static func command(sim: GameSim, what: StringName, value: float) -> Dictionary:
	var m := sim.power_market
	match what:
		CONTRACT:
			var r := m.sign_contract(value, sim.time_h)
			if bool(r.ok):
				sim._emit({"type": &"town_contract", "kw": value, "price": float(m.contract.price)})
			return r
		CANCEL:
			if not m.cancel_contract():
				return sim._fail("There is no contract to cancel")
			sim._emit({"type": &"town_contract_end"})
			return {"ok": true}
		LINE:
			return _order_line(sim)
		ANSWER:
			return _answer(sim, value > 0.5)
		SWITCH:
			if not m.flip_switch(sim.time_h):
				return sim._fail("Nothing to switch on yet")
			_react(sim, {"type": &"town_switch", "share": m.share})
			return {"ok": true}
	return sim._fail("Unknown command")


static func _order_line(sim: GameSim) -> Dictionary:
	var m := sim.power_market
	var problem := m.line_problem()
	if problem != "":
		return sim._fail(problem)
	var up := m.line.next()
	if not sim.ledger.spend(float(up.cost), &"bau", "Feed-in line", sim.time_h):
		return sim._fail("Not enough money")
	m.line.order(sim.time_h, m.wait_factor())
	sim._emit({"type": &"town_line_ordered", "kw": up.kw, "hours": m.line.ready_h - sim.time_h})
	return {"ok": true}


static func _answer(sim: GameSim, yes: bool) -> Dictionary:
	var m := sim.power_market
	if yes and not m.plea.is_empty():
		var cost := -float((m.pleas[StringName(m.plea.id)] as Dictionary).get("cash", 0.0))
		if cost > 0.0 and not sim.ledger.can_afford(cost):
			return sim._fail("Not enough money")
	var r := m.answer(yes, sim.time_h)
	if not bool(r.ok):
		return r
	sim.ledger.book(float(r.cash), FAVOR, "A favor for the mayor", sim.time_h)
	_react(sim, r.event)
	return {"ok": true}


# --- Prüfen ----------------------------------------------------------------------------

## Startargument --surplus: eine Testquelle, die den eigenen Verbrauch deckt und so viel übrig lässt.
static func force_surplus(sim: GameSim, kw: float) -> void:
	var id := &"surplus"
	sim.sources.remove(id)
	if kw <= 0.0:
		return
	var s := SourceRoster.make(&"test_source")
	s.id = id
	s.set("kw", kw + sim.sources.demand_kw)
	sim.sources.add(s)
	var m := sim.power_market
	while m.line.kw() < kw and not m.line.next().is_empty():
		m.line.level += 1


const PULL := 5                ## --town-stage 5: jemand legt den Schalter gleich um (Feuerwerk ansehen); 6: die Feier war gestern


## Startargumente --surplus, --town-stage und --plea; negative Werte bzw. leer = nicht angegeben.
static func apply_args(sim: GameSim, surplus: float, town_stage: int, plea: StringName) -> void:
	if sim == null:
		return
	var m := sim.power_market
	if surplus >= 0.0:
		force_surplus(sim, surplus)
	if town_stage >= 0:
		if surplus < 0.0:
			force_surplus(sim, sim.valley.evening_kw * m.stage_at[clampi(town_stage, 1, m.stage_at.size()) - 1] * 1.2 if town_stage > 0 else 0.0)
		m.force_stage(mini(town_stage, PowerMarket.ALL_OF_IT), sim.time_h)
		if town_stage > PULL:
			m.switched_h = sim.time_h - 24.0
	if m.pleas.has(plea):
		sim._emit(m.ask(plea, sim.time_h))
	elif plea != &"":
		push_warning("--plea %s: unbekannt" % plea)


# --- Anzeige ---------------------------------------------------------------------------

## Stand für Apps und Welt; Geld je Spielstunde mit ECON_SCALE, Preise in €/kWh.
static func public(sim: GameSim) -> Dictionary:
	var m := sim.power_market
	var now := sim.time_h
	var hours: Array = []
	var tariff := sim.events.factor(&"power_price")
	for f in sim.valley.forecast(sim.clock.day, 24):
		var supplied := clampf(m.sold_kw / float(f.town_kw), 0.0, 1.0) if float(f.town_kw) > 0.0 else 0.0
		hours.append(m.price_at(PowerGrid.price_at(f.hour) * tariff * float(f.factor), supplied))
	var up := m.line.next()
	var plea := {}
	if not m.plea.is_empty():
		var p: Dictionary = m.pleas[StringName(m.plea.id)]
		plea = {"id": m.plea.id, "left_h": maxf(float(m.plea.until) - now, 0.0)}
		for key: String in ["title", "icon", "text", "yes_label", "no_label", "lasts_h", "training", "price", "cash"]:
			plea[key] = p.get(key)
	var contract := m.contract.duplicate()
	if not contract.is_empty():
		contract.served = 1.0 - float(contract.missing) / maxf(float(contract.kw) * float(contract.win_h), 0.001)
		contract.max_strikes = PowerMarket.MAX_STRIKES
	return {
		"active": m.sold_kwh > 0.0 or not sim.sources.sources.is_empty(),
		"surplus_kw": sim.sources.surplus_kw, "sold_kw": m.sold_kw, "contract_kw": m.contract_kw, "wasted_kw": m.wasted_kw,
		"price": m.spot_price, "income_h": m.income_h * GameSim.ECON_SCALE, "prices": hours, "town_kw": m.town_kw,
		"share": m.share, "stage": m.stage, "stage_at": m.stage_at.duplicate(), "trust": m.trust, "sold_kwh": m.sold_kwh,
		"line": {"kw": m.line.kw(), "next": up, "pending": m.line.is_pending(), "progress": m.line.progress(now),
			"left_h": maxf(m.line.ready_h - now, 0.0), "wait": m.wait_factor(), "problem": m.line_problem()},
		"contract": contract, "contract_price": m.contract_price(),
		"offers": m.contract_sizes.map(func(kw: float) -> Dictionary: return {"kw": kw, "problem": m.contract_problem(kw, now)}),
		"plea": plea, "promise": {"id": m.promise.id, "left_h": maxf(float(m.promise.until) - now, 0.0),
			"training": m.promise.training, "price": m.promise.price} if not m.promise.is_empty() else {},
		"powered_h": m.powered_h, "switched_h": m.switched_h, "can_switch": m.can_switch(),
	}
