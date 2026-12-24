class_name AppSnapshot
extends RefCounted
## Alles, was Laptop und Telefon anzeigen, als reines Dictionary.
## Der Host baut es aus der GameSim; später geht es per RPC an die Gäste (Etappe 6).
## Nur Grundtypen, damit es sich verschicken und speichern lässt.

const MAX_ORDERS := 20
const MAX_ENTRIES := 30


static func build(sim: GameSim) -> Dictionary:
	return {
		"stats": sim.stats(),
		"brand": sim.brand.to_dict(),
		"rivals": sim.rivals_public(),
		"bench": sim.bench_public(),
		"catalog": _catalog(sim),
		"setup": sim.setup.duplicate(),
		"orders": _newest(sim.orders.orders, MAX_ORDERS),
		"models": _models(sim),
		"training": _training(sim),
		"save_mode": sim.save_mode,
		"alloc": sim.pool.alloc.duplicate(),
		"circuits": _circuits(sim),
		"main_tripped": sim.grid.main_tripped,
		"site_kw": sim.grid.site_kw,
		"entries": _newest(sim.ledger.entries, MAX_ENTRIES),
		"credit_limit": sim.ledger.credit_limit,
		"team": _copies(sim.staff.members),
		"candidates": _copies(sim.available_candidates()),
		"criteria": sim.round_criteria(),
		"servers": _servers(sim),
		"turnkey": TurnkeyView.public(sim),
		"devices": sim.devices.values().map(func(d: Dictionary) -> Dictionary:
			return {"uid": int(d.uid), "kind": d.kind, "name": sim.device_spec(d.item).get("name", ""), "circuit": int(d.circuit), "powered": bool(d.powered)}),
		"tech": tech(sim),
		"sites": sim.sites_public().duplicate(true),
		"valley": ValleyLink.public(sim),
		"town_power": PowerSales.public(sim),
		"renewables": Renewables.public(sim),
		"plant": PlantDeal.public(sim),
		"clients": {"leads": sim.clients.leads.duplicate(true), "contracts": sim.clients.contracts.duplicate(true),
			"signed": sim.clients.signed, "lost": sim.clients.lost, "enabled": sim.clients.enabled},
	}


static func _copies(list: Array) -> Array:
	return list.map(func(d: Dictionary) -> Dictionary: return d.duplicate())


## Die letzten Einträge einer Liste, neueste zuerst
static func _newest(list: Array, limit: int) -> Array:
	var out := _copies(list.slice(-limit))
	out.reverse()
	return out


static func _catalog(sim: GameSim) -> Array:
	return sim.shop_offers().map(func(o: Dictionary) -> Dictionary: return {
		"id": o.id, "name": o.get("name", ""), "shop": o.get("shop", ""), "price": float(o.get("price", 0.0)),
		"kind": o.get("kind", &"paket"), "hours": float(o.get("hours", 0.0)), "stock": int(o.get("stock", -1)),
		"desc": o.get("desc", ""), "spec": (sim.hardware.get(o.id, {}) as Dictionary).duplicate(),
		"enterprise": bool(o.get("enterprise", false)), "site": StringName(o.get("site", &"")),
		"counter": SelfPickup.terms(sim.counter_offer(o.id)),
	})


## Nächste trainierbare Version je Generation; Qualität mit den Boni beim Veröffentlichen
static func _models(sim: GameSim) -> Array:
	var bonus := sim.release_bonus()
	return sim.version_options().map(func(v: Dictionary) -> Dictionary: return {
		"id": v.model, "name": v.name, "label": v.label, "family": v.family,
		"major": int(v.major), "minor": int(v.minor), "budget_ce_h": float(v.budget_ce_h),
		"max_quality": float(v.target_quality) + bonus, "base_quality": float(v.base_quality) + bonus if int(v.minor) > 0 else 0.0,
		"available": bool(v.available), "lock": v.lock, "missing": v.missing.duplicate(),
		"site_tier": int(v.site_tier), "desc": v.desc})


## Laufendes Training mit allem, was die Compute-App dazu zeigt; leer, wenn keins läuft.
static func _training(sim: GameSim) -> Dictionary:
	var t := sim.training
	if t == null:
		return {}
	var bonus := sim.release_bonus()
	var out := t.public_dict()
	out.can_release = t.can_release() and not t.is_evaluating()
	out.best_quality = t.best_quality() + bonus
	out.saved_fraction = t.saved_fraction()
	out.save_every = t.save_every()
	out.overhead = t.overhead()
	out.evaluating = t.is_evaluating()
	out.eval_fraction = t.eval_fraction()
	out.can_evaluate = t.reached > 0 and not t.evaluated and not t.is_evaluating()
	out.eval_eta_h = t.eval_eta_hours(sim.ce_training * sim.staff.training_multiplier())
	out.checkpoints = range(TrainingRun.CHECKPOINTS.size()).map(func(i: int) -> Dictionary: return {
		"percent": roundi(TrainingRun.CHECKPOINTS[i] * 100.0), "reached": i < t.reached,
		"quality": t.checkpoint_quality(i) + bonus})
	out.result = sim.training_result()
	return out


static func _circuits(sim: GameSim) -> Array:
	return range(sim.grid.sockets()).map(func(i: int) -> Dictionary:
		var c: Dictionary = sim.grid.circuits[i]
		return {"index": i, "load_kw": float(c.load_kw), "limit_kw": sim.grid.circuit_kw, "tripped": bool(c.tripped)})


## Server mit ihren GPUs, beide nach uid sortiert
static func _servers(sim: GameSim) -> Array:
	var gpus_of := {}
	var guids: Array = sim.pool.gpus.keys()
	guids.sort()
	for uid: int in guids:
		var g: Dictionary = sim.pool.gpus[uid]
		gpus_of.get_or_add(g.server, []).append({"uid": uid, "ce": float(g.ce), "quality": float(g.quality),
			"damaged": bool(g.damaged), "failed": bool(g.failed)})
	var suids: Array = sim.pool.servers.keys().filter(func(uid: int) -> bool: return not TurnkeyFloor.owns(uid))
	suids.sort()
	return suids.map(func(uid: int) -> Dictionary:
		var sv: Dictionary = sim.pool.servers[uid]
		return {"uid": uid, "circuit": int(sv.circuit), "powered": bool(sv.powered),
			"slots": int(sv.get("slots", 4)), "gpus": gpus_of.get(uid, [])})


## Tech Tree: Knoten in Datenreihenfolge mit Zustand und Fortschritt.
static func tech(sim: GameSim) -> Dictionary:
	var nodes: Array = []
	for id: StringName in sim.tech.order:
		var n: Dictionary = sim.tech.nodes[id]
		nodes.append({"id": id, "name": n.name, "desc": n.desc, "branch": n.branch, "tier": int(n.tier),
			"cost": float(n.cost), "effects": (n.effects as Dictionary).duplicate(),
			"state": sim.tech.state(id), "fraction": sim.tech.fraction(id)})
	return {"nodes": nodes, "active": sim.tech.active}
