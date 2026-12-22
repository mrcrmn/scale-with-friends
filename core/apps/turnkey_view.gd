class_name TurnkeyView
extends RefCounted
## Texte und Zahlen zu den schlüsselfertigen Racks (Compute-App, Shop, Schilder an den Racks).
## Der Zustand kommt aus TurnkeyFloor, hier wird nur formuliert.


static func _t(text: String) -> String:
	return Fmt.t(text)


## Öffentlicher Stand der Stellplätze für den Snapshot.
static func public(sim: GameSim) -> Dictionary:
	var f := sim.floor_racks
	var spots: Array = []
	for i in TurnkeyFloor.SPOTS:
		var s := f.at(i)
		if s.is_empty():
			continue
		var spec: Dictionary = sim.hardware.get(s.item, {})
		var uid := TurnkeyFloor.uid_of(i)
		spots.append({"spot": i, "item": s.item, "name": s.name, "state": s.state,
			"ce": f.compute(i, sim.pool), "ce_max": float(spec.get("ce", 0.0)), "trays": int(spec.get("trays", 0)),
			"dead": f.dead_trays(i, sim.pool), "service_cost": f.service_cost(i, sim.pool), "trade_in": f.trade_in_value(i),
			"powered": bool((sim.pool.servers.get(uid, {}) as Dictionary).get("powered", false))})
	return {"open": sim.sites.is_rented(TurnkeyFloor.SITE), "total": TurnkeyFloor.SPOTS, "spots": spots,
		"free": f.free_spots(sim.orders.pending(TurnkeyFloor.KIND))}


## Die Gruppe in der Compute-App; rows leer, solange nichts in der Halle steht.
static func build(snap: Dictionary) -> Dictionary:
	var d: Dictionary = snap.get("turnkey", {})
	var rows: Array = []
	var ce := 0.0
	for s: Dictionary in d.get("spots", []):
		rows.append(row(s))
		ce += float(s.ce)
	var offered: bool = (snap.get("catalog", []) as Array).any(func(c: Dictionary) -> bool: return StringName(c.kind) == TurnkeyFloor.KIND)
	var free := int(d.get("free", 0))
	return {"show": bool(d.get("open", false)) and (offered or not rows.is_empty()), "rows": rows, "free": free,
		"can_buy": offered and free > 0,
		"ce_text": _t("%s CE") % Fmt.count(ce),
		"free_text": _t("%d of %d floor spots free") % [free, int(d.get("total", TurnkeyFloor.SPOTS))],
		"empty_text": _t("The hall floor is empty. One turnkey rack beats a whole shelf of single cards.")}


static func row(s: Dictionary) -> Dictionary:
	var dead := int(s.get("dead", 0))
	var trays := maxi(int(s.get("trays", 1)), 1)
	var state := _t("Running")
	var level := AppViews.OK
	var hint := ""
	match StringName(s.get("state", &"")):
		TurnkeyFloor.CRATE:
			state = _t("In its crate")
			level = AppViews.WARN
			hint = _t("Unpack it in the hall.")
		TurnkeyFloor.OPEN:
			state = _t("Switched off")
			level = AppViews.WARN
			hint = _t("Power it up in the hall.")
		_:
			if not bool(s.get("powered", false)):
				state = _t("No power")
				level = AppViews.ALERT
				hint = _t("Reset the breakers in the hall.")
			elif dead > 0:
				state = _t("%d of %d trays dead") % [dead, trays]
				level = AppViews.ALERT
				hint = _t("Swap them at the rack for %s.") % Fmt.money(float(s.get("service_cost", 0.0)))
	return {"spot": int(s.spot), "name": String(s.name), "spot_text": _t("Spot %d") % (int(s.spot) + 1),
		"state_text": state, "level": level, "hint": hint,
		"ce_text": _t("%s of %s CE") % [Fmt.count(float(s.get("ce", 0.0))), Fmt.count(float(s.get("ce_max", 0.0)))],
		"ratio": clampf(float(s.get("ce", 0.0)) / maxf(float(s.get("ce_max", 1.0)), 0.001), 0.0, 1.0)}


## Anzahl laufender Racks als Zusatz hinter der GPU-Zahl; leer ohne Racks.
static func count_text(snap: Dictionary) -> String:
	var n := 0
	for s: Dictionary in (snap.get("turnkey", {}) as Dictionary).get("spots", []):
		n += 1 if s.state == TurnkeyFloor.ON else 0
	return "" if n == 0 else (_t("1 turnkey rack") if n == 1 else _t("%d turnkey racks") % n)


## Etiketten der Shop-Karte.
static func specs(spec: Dictionary) -> PackedStringArray:
	var ce := float(spec.get("ce", 0.0))
	return PackedStringArray([_t("%s CE") % Fmt.count(ce), _t("%s max") % Fmt.watts(float(spec.get("max_kw", 0.0))),
		_t("%d hot-swap trays") % int(spec.get("trays", 0)), _t("Turnkey"),
		_t("Liquid cooled") if float(spec.get("heat_share", 1.0)) < 0.6 else _t("Air cooled")])


## Hinweis unter dem Fadenkreuz am Stellplatz.
static func prompt(sim: GameSim, spot: int) -> String:
	var s := sim.floor_racks.at(spot)
	if s.is_empty():
		return ""
	match StringName(s.state):
		TurnkeyFloor.CRATE:
			return _t("E: Unpack the %s") % s.name
		TurnkeyFloor.OPEN:
			return _t("E: Power up the %s") % s.name
	var dead := sim.floor_racks.dead_trays(spot, sim.pool)
	if dead > 0:
		return (_t("E: Swap 1 dead tray · %s") % Fmt.money(sim.floor_racks.service_cost(spot, sim.pool))) if dead == 1 \
			else _t("E: Swap %d dead trays · %s") % [dead, Fmt.money(sim.floor_racks.service_cost(spot, sim.pool))]
	var ce := 0.0
	for g: Dictionary in sim.floor_racks.trays(spot, sim.pool):
		ce += sim.pool.gpu_ce(g, 1.0)
	return "%s · %s" % [s.name, _t("%s CE") % Fmt.count(ce) if ce > 0.0 else _t("No power")]
