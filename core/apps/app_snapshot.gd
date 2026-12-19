class_name AppSnapshot
extends RefCounted
## Alles, was Laptop und Telefon anzeigen, als reines Dictionary.
## Der Host baut es aus der GameSim; später geht es per RPC an die Gäste (Etappe 6).
## Nur Grundtypen, damit es sich verschicken und speichern lässt.

const MAX_ORDERS := 20
const MAX_ENTRIES := 30


static func build(sim: GameSim) -> Dictionary:
	var catalog: Array = []
	for o: Dictionary in sim.shop_offers():
		var c := {
			"id": o.id, "name": o.get("name", ""), "shop": o.get("shop", ""), "price": float(o.get("price", 0.0)),
			"kind": o.get("kind", &"paket"), "hours": float(o.get("hours", 0.0)), "stock": int(o.get("stock", -1)),
			"desc": o.get("desc", ""), "spec": (sim.hardware.get(o.id, {}) as Dictionary).duplicate(),
		}
		catalog.append(c)
	var orders: Array = []
	for i in range(sim.orders.orders.size() - 1, -1, -1):
		orders.append((sim.orders.orders[i] as Dictionary).duplicate())
		if orders.size() >= MAX_ORDERS:
			break
	# Nächste trainierbare Version je Generation; Qualität mit den Boni beim Veröffentlichen
	var models: Array = []
	var bonus := sim.release_bonus()
	for v: Dictionary in sim.version_options():
		models.append({"id": v.model, "name": v.name, "label": v.label, "family": v.family,
			"major": int(v.major), "minor": int(v.minor), "budget_ce_h": float(v.budget_ce_h),
			"max_quality": float(v.target_quality) + bonus, "base_quality": float(v.base_quality) + bonus if int(v.minor) > 0 else 0.0,
			"available": bool(v.available), "lock": v.lock, "missing": v.missing.duplicate(),
			"site_tier": int(v.site_tier), "desc": v.desc})
	var training := {}
	if sim.training != null:
		var t := sim.training
		training = t.public_dict()
		training.can_release = t.can_release() and not t.is_evaluating()
		training.best_quality = t.best_quality() + sim.release_bonus()
		training.saved_fraction = t.saved_fraction()
		training.save_every = t.save_every()
		training.overhead = t.overhead()
		training.evaluating = t.is_evaluating()
		training.eval_fraction = t.eval_fraction()
		training.can_evaluate = t.reached > 0 and not t.evaluated and not t.is_evaluating()
		training.eval_eta_h = t.eval_eta_hours(sim.ce_training * sim.staff.training_multiplier())
		var cps: Array = []
		for i in TrainingRun.CHECKPOINTS.size():
			cps.append({"percent": roundi(TrainingRun.CHECKPOINTS[i] * 100.0), "reached": i < sim.training.reached,
				"quality": sim.training.checkpoint_quality(i) + sim.release_bonus()})
		training.checkpoints = cps
	var circuits: Array = []
	for i in sim.grid.circuits.size():
		var c: Dictionary = sim.grid.circuits[i]
		circuits.append({"index": i, "load_kw": float(c.load_kw), "limit_kw": sim.grid.circuit_kw, "tripped": bool(c.tripped)})
	var entries: Array = []
	for i in range(sim.ledger.entries.size() - 1, -1, -1):
		entries.append((sim.ledger.entries[i] as Dictionary).duplicate())
		if entries.size() >= MAX_ENTRIES:
			break
	var candidates: Array = []
	for c: Dictionary in sim.available_candidates():
		candidates.append(c.duplicate())
	var team: Array = []
	for m: Dictionary in sim.staff.members:
		team.append(m.duplicate())
	# Rack: Server mit ihren GPUs, nach uid sortiert
	var servers: Array = []
	var suids: Array = sim.pool.servers.keys()
	suids.sort()
	for uid: int in suids:
		var sv: Dictionary = sim.pool.servers[uid]
		var gpus: Array = []
		var guids: Array = sim.pool.gpus.keys()
		guids.sort()
		for g: int in guids:
			var gd: Dictionary = sim.pool.gpus[g]
			if gd.server == uid:
				gpus.append({"uid": g, "ce": float(gd.ce), "quality": float(gd.quality),
					"damaged": bool(gd.damaged), "failed": bool(gd.failed)})
		servers.append({"uid": uid, "circuit": int(sv.circuit), "powered": bool(sv.powered),
			"slots": int(sv.get("slots", 4)), "gpus": gpus})
	var devices: Array = []
	for dev: Dictionary in sim.devices.values():
		devices.append({"uid": int(dev.uid), "kind": dev.kind, "circuit": int(dev.circuit), "powered": bool(dev.powered)})
	return {
		"stats": sim.stats(),
		"brand": sim.brand.to_dict(),
		"rivals": sim.rivals_public(),
		"catalog": catalog,
		"setup": sim.setup.duplicate(),
		"orders": orders,
		"models": models,
		"training": training,
		"save_mode": sim.save_mode,
		"alloc": sim.pool.alloc.duplicate(),
		"circuits": circuits,
		"main_tripped": sim.grid.main_tripped,
		"site_kw": sim.grid.site_kw,
		"entries": entries,
		"credit_limit": sim.ledger.credit_limit,
		"team": team,
		"candidates": candidates,
		"criteria": sim.round_criteria(),
		"servers": servers,
		"devices": devices,
		"tech": tech(sim),
		"sites": sim.sites_public().duplicate(true),
		"clients": {"leads": sim.clients.leads.duplicate(true), "contracts": sim.clients.contracts.duplicate(true),
			"signed": sim.clients.signed, "lost": sim.clients.lost, "enabled": sim.clients.enabled},
	}


## Tech Tree: Knoten in Datenreihenfolge mit Zustand und Fortschritt.
static func tech(sim: GameSim) -> Dictionary:
	var nodes: Array = []
	for id: StringName in sim.tech.order:
		var n: Dictionary = sim.tech.nodes[id]
		nodes.append({"id": id, "name": n.name, "desc": n.desc, "branch": n.branch, "tier": int(n.tier),
			"cost": float(n.cost), "effects": (n.effects as Dictionary).duplicate(),
			"state": sim.tech.state(id), "fraction": sim.tech.fraction(id)})
	return {"nodes": nodes, "active": sim.tech.active}
