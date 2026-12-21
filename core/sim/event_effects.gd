class_name EventEffects
extends RefCounted
## Was die Zufalls- und Story-Ereignisse in der Firma anrichten. WorldEvents lost sie aus,
## dauerhafte Faktoren (Strompreis, Nachfrage …) fragt die GameSim dort ab; hier stehen die
## einmaligen Folgen beim Beginn und am Ende.


## Setzt ein begonnenes oder beendetes Ereignis um und meldet es weiter.
static func apply(sim: GameSim, e: Dictionary) -> void:
	var fx: Dictionary = e.get("effects", {})
	sim.shop.reprice(sim.events.factor(&"gpu_price"))
	if e.type == &"event_ended":
		sim._emit(e)
		if fx.has(&"grant"):
			_investor_result(sim, float(fx[&"grant"]))
		return
	if fx.has(&"gpu_stock"):
		sim.shop.limit_gpus(sim.events.factor(&"gpu_stock"))
	sim._emit(e)
	if fx.has(&"blackout"):
		_blackout(sim)
	if fx.has(&"credits_days") or fx.has(&"churn"):
		var credits := sim.ledger.revenue_per_day(sim.time_h) * float(fx.get(&"credits_days", 0.0))
		if credits > 0.0:
			sim.ledger.book(-credits, &"gutschrift", "Customer credits", sim.time_h)
		var lost := sim.market.lose(float(fx.get(&"churn", 0.0)))
		sim._emit({"type": &"press_fallout", "credits": credits, "users": lost})
	if fx.has(&"recruit"):
		var c := sim.conference_candidate()
		if not c.is_empty():
			sim._unlocked[StringName(c.id)] = true
			sim._emit({"type": &"candidate_available", "candidate": c, "conference": true})
	if fx.has(&"poach"):
		_poach(sim)


## Netzausfall: Hauptsicherung fällt überall, wo keine USV steht.
static func _blackout(sim: GameSim) -> void:
	var before := sim.pool.total_ce()
	var hit: Array = []
	for s: Dictionary in sim.sites.rented():
		if bool(s.get("backup_power", false)):
			continue
		var g: PowerGrid = s.grid
		if g.main_tripped:
			continue
		g.main_tripped = true
		g.evaluate(sim._demand_by_circuit(s.id), 0.0)
		sim.pool.update_power(g, s.id)
		for d: Dictionary in sim._devices_at(s.id):
			d.powered = false
		hit.append(s.name)
		sim._emit({"type": &"breaker_tripped", "circuit": -1, "site": s.id, "site_name": s.name, "blackout": true})
	if sim.pool.total_ce() < before - 0.0001:
		sim._rollback(&"power")
	sim._emit({"type": &"blackout", "sites": hit, "saved": sim.sites.rented().size() - hit.size()})


## Investoren-Besuch vorbei: Scheck, wenn alles rund lief.
static func _investor_result(sim: GameSim, amount: float) -> void:
	var hot := false
	var dark := false
	for s: Dictionary in sim.sites.rented():
		hot = hot or (s.cooling as Cooling).critical
		dark = dark or (s.grid as PowerGrid).main_tripped
	var ok := sim.market.service >= 0.9 and not hot and not dark and sim.pool.working_gpus() > 0
	if ok:
		sim.ledger.book(amount, &"finanzierung", "Investor grant", sim.time_h)
	sim._emit({"type": &"investor_result", "ok": ok, "amount": amount if ok else 0.0,
		"why": &"hot" if hot else (&"dark" if dark else (&"slow" if sim.market.service < 0.9 else &""))})


## Konkurrenz wirbt ab: am ehesten die Unzufriedenen.
static func _poach(sim: GameSim) -> void:
	if sim.staff.size() == 0:
		return
	var m: Dictionary = sim.staff.members[0]
	for x: Dictionary in sim.staff.members:
		if float(x.motivation) < float(m.motivation):
			m = x
	var chance := clampf((1.0 - float(m.motivation)) * 1.5, 0.05, 0.9)
	var rival := ""
	if not sim.rivals.rivals.is_empty():
		rival = String(sim.rivals.rivals[sim.rng.randi() % sim.rivals.rivals.size()].display_name)
	if sim.rng.randf() < chance:
		sim.staff.fire(StringName(m.id))
		sim._gone[StringName(m.id)] = true
		sim._emit({"type": &"staff_poached", "id": m.id, "name": m.name, "rival": rival})
	else:
		m.motivation = minf(1.0, float(m.motivation) + 0.05)
		sim._emit({"type": &"poach_failed", "id": m.id, "name": m.name, "rival": rival})
