class_name AppViews
extends RefCounted
## Anzeige-Daten der Apps (Laptop und Telefon) aus einem AppSnapshot.
## Liefert fertige, englische Texte plus Rohwerte für Balken und Farben.
## Die UI baut daraus nur noch Nodes; Logik und Formulierungen liegen hier und sind testbar.

## Stufen für Farben und Symbole
const OK := &"ok"
const WARN := &"warn"
const ALERT := &"alert"

## Ab hier wird die Garage warm bzw. kritisch (°C), passend zu Cooling
const WARM_C := 30.0
const HOT_C := 35.0
## Runway darunter (Tage) gilt als knapp bzw. kritisch
const RUNWAY_WARN := 10.0
const RUNWAY_ALERT := 3.0
## Höchstmenge pro Bestellung im Shop
const MAX_QTY := 4

const ROLE_TEXT := {&"researcher": "AI researcher", &"sales": "Sales", &"engineer": "Engineer", &"ops": "Operations"}
const TRAIT_TEXT := {&"ambitious": "Ambitious", &"night_owl": "Night owl", &"perfectionist": "Perfectionist"}


static func _t(key: String) -> String:
	return Fmt.t(key)


## Firmenauftritt aus dem Snapshot (leer = Standard)
static func _brand(snap: Dictionary) -> Dictionary:
	return snap.get("brand", {})


## Modellname mit Familie davor, etwa „Blob v1 Base“
static func _model_title(snap: Dictionary, version_name: String) -> String:
	var fam := String(_brand(snap).get("family", Brand.DEFAULT_FAMILY))
	return "%s %s" % [fam, version_name] if version_name != "" else fam


# --- Firmenauftritt (Brand-App) ---------------------------------------------------------

## Aktueller Auftritt plus Beispiele, wie er in der Welt auftaucht.
static func brand(snap: Dictionary) -> Dictionary:
	var b := Brand.new()
	b.load_dict(_brand(snap))
	var next := ""
	for m: Dictionary in snap.get("models", []):
		if bool(m.get("available", false)):
			next = String(m.get("name", ""))
			break
	var st := _stats(snap)
	return {
		"company": b.company, "family": b.family, "primary": b.primary, "secondary": b.secondary,
		"initials": b.initials(), "ink": b.ink_on_primary(),
		"colors": Brand.COLORS, "max_name": Brand.MAX_NAME, "max_family": Brand.MAX_FAMILY,
		"next_model": b.model_title(next if next != "" else "v1 Base"),
		"live_model": String(st.get("model", "")) if bool(st.get("released", false)) else "",
	}


static func _stats(snap: Dictionary) -> Dictionary:
	return snap.get("stats", {})


# --- Shop ----------------------------------------------------------------------

static func shop(snap: Dictionary) -> Array:
	var avail := float(_stats(snap).get("available", 0.0))
	var out: Array = []
	for c: Dictionary in snap.get("catalog", []):
		var p := float(c.price)
		var stock := int(c.stock)
		var pickup: bool = c.kind == &"abholung"
		var hours := float(c.hours)
		var stock_text := _t("In stock")
		var stock_level := OK
		if stock == 0:
			stock_text = _t("Out of stock · +%s") % Fmt.duration(OrderBook.BACKORDER_H)
			stock_level = WARN
		elif stock > 0:
			stock_text = _t("%d left") % stock
			stock_level = WARN if stock <= 1 else OK
		var max_qty := mini(MAX_QTY, int(floor(avail / p)) if p > 0.0 else MAX_QTY)
		out.append({
			"id": c.id, "name": c.name, "shop": c.shop, "desc": c.get("desc", ""),
			"price": p, "price_text": Fmt.money(p),
			"pickup": pickup,
			"delivery_text": (_t("Pickup · ready in %s") if pickup else _t("Delivery · %s")) % Fmt.duration(hours),
			"stock_text": stock_text, "stock_level": stock_level,
			"specs": specs(c.get("spec", {})),
			"affordable": avail >= p, "max_qty": maxi(max_qty, 0),
		})
	return out


## Kurze Leistungsdaten für die Shop-Karte.
static func specs(spec: Dictionary) -> PackedStringArray:
	var s := PackedStringArray()
	match spec.get("kind", &""):
		&"gpu":
			s.append(_t("%d CE") % roundi(float(spec.get("ce", 0.0))))
			s.append(_t("%s max") % Fmt.watts(float(spec.get("max_kw", 0.0))))
		&"server":
			s.append(_t("%d GPU slots") % int(spec.get("gpu_slots", 0)))
			s.append(_t("%s idle") % Fmt.watts(float(spec.get("idle_kw", 0.0))))
		&"fan":
			s.append(_t("Best with the door open"))
			s.append(Fmt.watts(Cooling.FAN_POWER_KW))
		&"ac":
			s.append(_t("%s cooling") % Fmt.watts(Cooling.AC_COOL_KW))
			s.append(_t("%s max") % Fmt.watts(Cooling.AC_POWER_KW))
		&"tool":
			s.append(_t("Tool"))
		&"rack":
			s.append(_t("42 U"))
			s.append(_t("Flat pack"))
	return s


## Gesamtpreis einer Bestellung und ob das Geld reicht.
static func quote(snap: Dictionary, item_id: StringName, qty: int) -> Dictionary:
	for c: Dictionary in snap.get("catalog", []):
		if c.id == item_id:
			var total := float(c.price) * qty
			var ok := total <= float(_stats(snap).get("available", 0.0))
			return {"total": total, "total_text": Fmt.money(total), "ok": ok,
				"reason": "" if ok else _t("Not enough money")}
	return {"total": 0.0, "total_text": "", "ok": false, "reason": _t("Not for sale")}


# --- Lieferungen -----------------------------------------------------------------

static func deliveries(snap: Dictionary) -> Dictionary:
	var st := _stats(snap)
	var now := float(st.get("time_h", 0.0))
	var open: Array = []
	var done: Array = []
	for o: Dictionary in snap.get("orders", []):
		var row := order_row(o, now, st)
		if o.status == OrderBook.UNTERWEGS or o.status == OrderBook.ANGEKOMMEN:
			open.append(row)
		else:
			done.append(row)
	open.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.sort) < float(b.sort))
	return {"open": open, "done": done, "empty_text": _t("No deliveries. Order hardware in the shop.")}


static func order_row(o: Dictionary, now: float, st: Dictionary) -> Dictionary:
	var pickup: bool = o.kind == &"abholung"
	var title := "%d× %s" % [int(o.qty), o.name] if int(o.qty) > 1 else String(o.name)
	var status_text := ""
	var level := OK
	var progress := 1.0
	var actions: Array[StringName] = []
	match o.status:
		OrderBook.UNTERWEGS:
			var left := float(o.eta_h) - now
			status_text = (_t("Ready for pickup in %s") if pickup else _t("Arrives in %s")) % Fmt.duration(maxf(left, 0.0))
			var span := maxf(float(o.eta_h) - float(o.placed_h), 0.01)
			progress = clampf((now - float(o.placed_h)) / span, 0.0, 1.0)
			if o.delay_told:
				status_text = _t("Delayed") + " · " + status_text
				level = WARN
		OrderBook.ANGEKOMMEN:
			status_text = _t("Waiting at %s") % o.get("shop", "") if pickup else _t("At the front door")
			level = WARN
		OrderBook.ERHALTEN:
			status_text = _t("Received")
			if o.damaged or o.wrong:
				status_text = _t("Damaged") if o.damaged else _t("Wrong item")
				level = ALERT
				actions.append(&"return")
		OrderBook.RETOURE:
			status_text = _t("Returned · replacement on its way")
	return {
		"id": o.id, "title": title, "shop": o.get("shop", ""), "pickup": pickup,
		"status": o.status, "item_id": o.get("item_id", &""), "damaged": bool(o.damaged), "wrong": bool(o.wrong),
		"delayed": bool(o.delay_told),
		"status_text": status_text, "level": level, "progress": progress,
		"placed_text": Fmt.stamp(float(o.placed_h), st),
		"total_text": Fmt.money(float(o.total)) if float(o.total) > 0.0 else _t("Free"),
		"actions": actions,
		"sort": float(o.eta_h) if o.status == OrderBook.UNTERWEGS else -1.0,
	}


# --- Compute ---------------------------------------------------------------------

static func compute(snap: Dictionary) -> Dictionary:
	var st := _stats(snap)
	var alloc: Dictionary = snap.get("alloc", {})
	var ce := float(st.get("ce", 0.0))
	var nominal := float(st.get("ce_nominal", 0.0))
	var throttle := float(st.get("throttle", 1.0))
	var rows: Array = []
	for key: StringName in [&"inference", &"training", &"research"]:
		rows.append({"key": key, "label": _t(String(key).capitalize()), "share": float(alloc.get(key, 0.0)),
			"ce_text": _t("%s CE") % _num(float(st.get("ce_" + String(key), 0.0)))})
	var note := ""
	var level := OK
	if int(st.get("gpus", 0)) == 0:
		note = _t("No GPUs running. Install a server and GPUs in the rack.")
		level = WARN
	elif throttle < 0.99:
		note = _t("Overheating: GPUs throttled to %s") % Fmt.percent(throttle)
		level = ALERT
	return {
		"ce": ce, "ce_text": _t("%s CE") % _num(ce),
		"nominal_text": _t("of %s CE") % _num(nominal),
		"gpus_text": _t("%d GPUs") % int(st.get("gpus", 0)) if int(st.get("gpus", 0)) != 1 else _t("1 GPU"),
		"rows": rows, "note": note, "level": level,
		"training": training(snap),
	}


static func _num(v: float) -> String:
	return "%.1f" % v if v < 10.0 and not is_zero_approx(v) else Fmt.count(v)


static func training(snap: Dictionary) -> Dictionary:
	var st := _stats(snap)
	var run: Dictionary = snap.get("training", {})
	var models: Array = []
	var running := not run.is_empty() and bool(run.get("running", false))
	for m: Dictionary in snap.get("models", []):
		var available := bool(m.get("available", true))
		var lock := lock_text(m)
		var q := _t("Up to Q%d") % roundi(float(m.max_quality))
		if int(m.get("minor", 0)) > 0:
			q = _t("Q%d → Q%d") % [roundi(float(m.base_quality)), roundi(float(m.max_quality))]
		models.append({"id": m.id, "name": _model_title(snap, String(m.name)), "max_quality_text": q,
			"cost_text": _t("%s CE·h") % Fmt.count(float(m.budget_ce_h)), "can_start": not running and available,
			"available": available, "lock_text": lock, "minor": int(m.get("minor", 0)),
			"tooltip": lock if not available else (_t("A training run is already going") if running else "")})
	var save_mode := StringName(run.get("save_mode", snap.get("save_mode", &"normal")))
	var modes: Array = []
	for id: StringName in SAVE_MODE_TEXT:
		var sm: Dictionary = TrainingRun.SAVE_MODES[id]
		modes.append({"id": id, "name": _t(SAVE_MODE_TEXT[id]), "active": id == save_mode,
			"tooltip": _t("Saves every %d%% · costs %d%% speed") % [roundi(float(sm.every) * 100.0), roundi(float(sm.overhead) * 100.0)]})
	if run.is_empty():
		return {"active": false, "models": models, "save_modes": modes, "empty_text": _t("No training yet. Pick a model to start.")}
	var budget := maxf(float(run.budget_ce_h), 0.01)
	var frac := clampf(float(run.progress) / budget, 0.0, 1.0)
	var eta := float(st.get("training_eta_h", INF))
	var live_q := float(st.get("quality", 0.0)) if bool(st.get("released", false)) else 0.0
	var best := float(run.get("best_quality", 0.0))
	var can_release := bool(run.get("can_release", false)) and best > live_q + 0.01
	var evaluating := bool(run.get("evaluating", false))
	var evaluated := bool(run.get("evaluated", false))
	var hint := ""
	if evaluating:
		hint = _t("Evaluation running")
	elif not bool(run.get("can_release", false)):
		hint = _t("Releasable from the 50% checkpoint")
	elif not can_release:
		hint = _t("The live model is already this good")
	elif bool(st.get("regulation_blocks", false)):
		can_release = false
		hint = _t("New regulation: evaluate the checkpoint or research a safety node before releasing a new generation.")
	var flaw := float(run.get("flaw", 0.0))
	var eval_text := ""
	if evaluating:
		var eval_eta := float(run.get("eval_eta_h", INF))
		eval_text = _t("Testing the best checkpoint · %s") % (_t("no compute") if is_inf(eval_eta) else _t("%s left") % Fmt.duration(eval_eta))
	elif evaluated:
		eval_text = _t("Evaluated · flaws fixed (-%s quality)") % _short(snappedf(flaw, 0.1)) if flaw > 0.0 else _t("Evaluated · no flaws found")
	elif int(run.get("reached", 0)) > 0:
		eval_text = _t("Not evaluated · hidden flaws can cause a scandal")
	var eta_text := _t("Done") if frac >= 1.0 else (_t("Paused · no training compute") if is_inf(eta) else _t("%s left") % Fmt.duration(eta))
	if evaluating and frac < 1.0:
		eta_text = _t("Paused · evaluating")
	return {
		"active": true, "name": _model_title(snap, String(run.name)), "running": running, "fraction": frac,
		"percent_text": Fmt.percent(frac),
		"eta_text": eta_text,
		"checkpoints": run.get("checkpoints", []),
		"best_text": _t("Best checkpoint Q%d") % roundi(best) if best > 0.0 else "",
		"can_release": can_release, "release_hint": hint,
		"saved_fraction": clampf(float(run.get("saved_fraction", 0.0)), 0.0, 1.0),
		"saved_text": _t("Saved at %s") % Fmt.percent(clampf(float(run.get("saved_fraction", 0.0)), 0.0, 1.0)),
		"save_modes": modes,
		"evaluating": evaluating, "evaluated": evaluated,
		"eval_fraction": clampf(float(run.get("eval_fraction", 0.0)), 0.0, 1.0),
		"can_evaluate": bool(run.get("can_evaluate", false)), "eval_text": eval_text,
		"release_warning": _t("Not evaluated. A hidden flaw would cost quality and trust.") if can_release and not evaluated else "",
		"models": models,
	}


## Warum eine Modellversion noch nicht trainierbar ist (leer, wenn sie es ist).
static func lock_text(m: Dictionary) -> String:
	match StringName(m.get("lock", &"")):
		&"previous":
			return _t("Release v%d first") % (int(m.get("major", 1)) - 1)
		&"research":
			return _t("Requires %s") % ", ".join(PackedStringArray(m.get("missing", [])))
		&"site":
			return _t(SITE_TEXT.get(int(m.get("site_tier", 2)), "Needs a bigger site"))
	return ""


const SAVE_MODE_TEXT := {&"often": "Often", &"normal": "Normal", &"rare": "Rare"}
const SITE_TEXT := {2: "Needs a business park hall", 3: "Needs a data center"}
const UNLOCK_TEXT := {&"seed": "Close the seed round first"}


# --- Standorte ------------------------------------------------------------------------

## Standorte für die Immobilien-App: gemietet, zu haben oder noch gesperrt.
## Stimmung der Nachbarschaft je Fußabdruck-Stufe
const NEIGHBOR_TEXT := ["Quiet street", "A note on the door", "Signs in the gardens", "Protest outside"]


static func sites(snap: Dictionary) -> Dictionary:
	var rows: Array = []
	var avail := float(_stats(snap).get("available", 0.0))
	var rented := 0
	for s: Dictionary in snap.get("sites", []):
		var is_rented := bool(s.get("rented", false))
		var open := bool(s.get("available", false))
		rented += 1 if is_rented else 0
		var state := &"rented" if is_rented else (&"available" if open else &"locked")
		var deposit := float(s.get("deposit", 0.0))
		var rent := float(s.get("rent_month", 0.0))
		var temp := float(s.get("temp", 20.0))
		var level := OK
		if bool(s.get("critical", false)) or bool(s.get("main_tripped", false)):
			level = ALERT
		elif int(s.get("tripped", 0)) > 0 or float(s.get("throttle", 1.0)) < 1.0:
			level = WARN
		var status := ""
		match state:
			&"rented":
				status = _t("Yours")
			&"available":
				status = _t("For rent")
			_:
				status = _t(UNLOCK_TEXT.get(StringName(s.get("unlock", &"")), "Not available yet"))
		rows.append({
			"id": s.get("id", &""), "name": _t(String(s.get("name", ""))), "tier": int(s.get("tier", 1)),
			"state": state, "status_text": status, "level": level,
			"rent_text": (Fmt.money(rent) + _t("/month")) if rent > 0.0 else _t("No rent"),
			"deposit_text": Fmt.money(deposit) if deposit > 0.0 else "",
			"power_text": _t("%s grid · %d circuits × %s") % [Fmt.kw(float(s.get("site_kw", 0.0))),
				int(s.get("circuits", 0)), Fmt.kw(float(s.get("circuit_kw", 0.0)))],
			"racks_text": _t("%d racks") % int(s.get("racks", 0)) if int(s.get("racks", 0)) != 1 else _t("1 rack"),
			"load_text": _t("%s of %s") % [Fmt.kw(float(s.get("power_kw", 0.0))), Fmt.kw(float(s.get("site_kw", 0.0)))],
			"load": float(s.get("power_kw", 0.0)) / maxf(float(s.get("site_kw", 1.0)), 0.001),
			"temp_text": Fmt.temp(temp),
			"gpus_text": (_t("%d GPUs in 1 server") % int(s.get("gpus", 0))) if int(s.get("servers", 0)) == 1
				else _t("%d GPUs in %d servers") % [int(s.get("gpus", 0)), int(s.get("servers", 0))],
			"door_text": _t("Door open") if bool(s.get("door_open", false)) else _t("Door closed"),
			"affordable": avail >= deposit,
			"can_rent": state == &"available",
		})
		var stage := clampi(int(s.get("neighbors", 0)), 0, NEIGHBOR_TEXT.size() - 1)
		var cost := float(s.get("party_cost", 0.0))
		var wait := float(s.get("party_in_h", 0.0))
		var row: Dictionary = rows[-1]
		row.neighbors = stage
		row.mood_text = _t(NEIGHBOR_TEXT[stage])
		row.mood_level = [OK, OK, WARN, ALERT][stage]
		row.acceptance = clampf(float(s.get("acceptance", 1.0)), 0.0, 1.0)
		row.acceptance_text = "%d%%" % roundi(float(row.acceptance) * 100.0)
		row.party_text = _t("Sponsor the street party · %s") % Fmt.money(cost)
		row.party_affordable = avail >= cost
		row.can_party = is_rented and wait <= 0.0
		row.party_hint = _t("Next party in %s") % Fmt.duration(wait) if wait > 0.0 else ""
	return {"rows": rows, "rented": rented,
		"pool_text": _t("All rented sites share one compute pool over fiber."),
		"move_text": _t("Load servers into the car, drive them over and rack them in. E on a rack with free hands takes a server out.")}


# --- Forschung ------------------------------------------------------------------------

const BRANCH_TEXT := {&"architecture": "Architecture", &"data": "Data", &"efficiency": "Efficiency",
	&"safety": "Safety", &"infrastructure": "Infrastructure"}


static func research(snap: Dictionary) -> Dictionary:
	var st := _stats(snap)
	var tech: Dictionary = snap.get("tech", {})
	var rate := float(st.get("rp_rate", 0.0))
	var active := {}
	var branches: Array = []
	var by_branch := {}
	for b: StringName in TechTree.BRANCHES:
		var col := {"id": b, "name": _t(BRANCH_TEXT.get(b, String(b).capitalize())), "nodes": []}
		by_branch[b] = col
		branches.append(col)
	var done := 0
	for n: Dictionary in tech.get("nodes", []):
		var state := StringName(n.get("state", &"locked"))
		var frac := float(n.get("fraction", 0.0))
		var cost := float(n.get("cost", 0.0))
		var row := {"id": n.id, "name": n.name, "desc": n.get("desc", ""), "tier": int(n.tier), "state": state,
			"fraction": frac, "cost_text": _t("%s RP") % Fmt.count(cost),
			"effects_text": " · ".join(effect_texts(n.get("effects", {}))),
			"can_pick": state == &"available"}
		if state == &"done":
			done += 1
		if state == &"active":
			var left := cost * (1.0 - frac)
			active = {"id": n.id, "name": n.name, "fraction": frac, "percent_text": Fmt.percent(frac),
				"eta_text": _t("%s left") % Fmt.duration(left / rate) if rate > 0.001 else _t("Paused · no researchers or research compute")}
		var col: Dictionary = by_branch.get(StringName(n.branch), {})
		if not col.is_empty():
			(col.nodes as Array).append(row)
	for col: Dictionary in branches:
		(col.nodes as Array).sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.tier < b.tier)
	var hint := ""
	if rate <= 0.001:
		hint = _t("Hire a researcher or give the research slice some compute.")
	elif active.is_empty():
		hint = _t("Pick a topic. Points pile up until you do.")
	return {
		"bank_text": _t("%s RP banked") % Fmt.count(float(st.get("rp", 0.0))),
		"rate_text": _t("+%s RP/h") % _num(rate),
		"done_text": _t("%d of %d done") % [done, (tech.get("nodes", []) as Array).size()],
		"active": active, "branches": branches, "hint": hint,
	}


## Zahl ohne überflüssige Nachkommastelle: 4 → „4“, 2.5 → „2.5“.
static func _short(v: float) -> String:
	return str(roundi(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v


## Kurztexte für Forschungseffekte, z. B. „+3 quality“ oder „−10% training cost“.
static func effect_texts(effects: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for k in effects:
		var v := float(effects[k])
		var pct := "%s%d%%" % ["+" if v >= 0.0 else "−", roundi(absf(v) * 100.0)]
		match StringName(k):
			&"quality":
				out.append(_t("+%s quality") % _short(v))
			&"budget":
				out.append(_t("%s training cost") % pct)
			&"tokens":
				out.append(_t("%s tokens per CE") % pct)
			&"conversion":
				out.append(_t("%s conversion") % pct)
			&"ce":
				out.append(_t("%s compute") % pct)
			&"heat":
				out.append(_t("%s heat") % pct)
			&"rp":
				out.append(_t("%s research speed") % pct)
			&"safety":
				out.append(_t("+%s safety") % _short(v))
	return out


# --- Modelle & Preise --------------------------------------------------------------

static func pricing(snap: Dictionary) -> Dictionary:
	var st := _stats(snap)
	var released := bool(st.get("released", false))
	var rev := float(st.get("revenue_day", 0.0))
	var opex := float(st.get("opex_day", 0.0))
	var margin := rev - opex
	var service := float(st.get("service", 1.0))
	var demand := float(st.get("demand_ce", 0.0))
	var inf_ce := float(st.get("ce_inference", 0.0))
	var note := ""
	var level := OK
	if not released:
		note = _t("Nothing live yet. Release a model from the Compute app.")
		level = WARN
	elif service < 0.95:
		note = _t("Only %s of requests served. Users are leaving: add inference compute.") % Fmt.percent(service)
		level = ALERT if service < 0.7 else WARN
	return {
		"released": released, "model_text": String(st.get("model", "")) if released else _t("No model live"),
		"quality_text": _t("Quality %d") % roundi(float(st.get("quality", 0.0))),
		"sub_price": float(st.get("sub_price", 0.0)), "sub_text": Fmt.price(float(st.get("sub_price", 0.0))) + _t("/month"),
		"api_price": float(st.get("api_price", 0.0)), "api_text": Fmt.price(float(st.get("api_price", 0.0))) + _t("/M tokens"),
		"free_tier": bool(st.get("free_tier", true)),
		"users_text": Fmt.compact(float(st.get("users", 0.0))),
		"subscribers_text": Fmt.compact(float(st.get("subscribers", 0.0))),
		"devs_text": Fmt.compact(float(st.get("devs", 0.0))),
		"mrr": float(st.get("mrr", 0.0)), "mrr_text": Fmt.money(float(st.get("mrr", 0.0))),
		"service": service, "service_text": Fmt.percent(service),
		"load_text": _t("%s of %s CE needed") % [_num(inf_ce), _num(demand)],
		"margin": margin, "margin_text": Fmt.money_signed(margin) + _t("/day"),
		"margin_level": OK if margin >= 0.0 else ALERT,
		"note": note, "level": level,
	}


# --- Team ----------------------------------------------------------------------------

static func team(snap: Dictionary) -> Dictionary:
	var members: Array = []
	for m: Dictionary in snap.get("team", []):
		members.append(person(m))
	var cands: Array = []
	var avail := float(_stats(snap).get("available", 0.0))
	for c: Dictionary in snap.get("candidates", []):
		var p := person(c)
		p.bio = c.get("bio", "")
		p.affordable = avail >= float(c.get("salary", 0.0))
		cands.append(p)
	return {
		"members": members, "candidates": cands,
		"rp_text": _t("%s research points") % Fmt.count(float(_stats(snap).get("rp", 0.0))),
		"empty_text": _t("Just you so far."),
		"no_candidates_text": _t("Nobody is looking right now. Ship something and people will come."),
	}


static func person(m: Dictionary) -> Dictionary:
	var traits := PackedStringArray()
	for tt in m.get("traits", []):
		traits.append(_t(TRAIT_TEXT.get(StringName(tt), String(tt).capitalize())))
	return {
		"id": m.get("id", &""), "name": m.get("name", ""),
		"role_text": _t(ROLE_TEXT.get(StringName(m.get("role", &"")), String(m.get("role", "")).capitalize())),
		"skill": int(m.get("skill", 1)),
		"salary_text": Fmt.money(float(m.get("salary", 0.0))) + _t("/month"),
		"motivation": float(m.get("motivation", 1.0)),
		"traits": traits,
		"effect_text": _effect(m),
	}


## Was eine Person der Firma bringt (Kandidatenkarte).
static func _effect(m: Dictionary) -> String:
	var skill := float(m.get("skill", 1))
	match StringName(m.get("role", &"")):
		&"researcher":
			var text := _t("+%d%% training speed · +%s model quality · research points") % [
				roundi(Staff.TRAIN_BOOST_PER_SKILL * skill * 100.0), _num(Staff.QUALITY_PER_SKILL * skill)]
			var sp := StringName(m.get("specialty", &""))
			if sp != &"":
				text += "\n" + _t("Specialty: %s (double research)") % _t(BRANCH_TEXT.get(sp, String(sp).capitalize()))
			return text
		&"sales":
			return _t("More and bigger company requests")
		&"engineer":
			return _t("Keeps the hardware alive")
		&"ops":
			return _t("Keeps the lights on")
	return ""


# --- Bank -----------------------------------------------------------------------------

## Buchungskategorien des Ledgers für die Bank-App
const CATEGORY_TEXT := {&"abo": "Subscriptions", &"api": "API", &"strom": "Power", &"gehalt": "Salary",
	&"zinsen": "Interest", &"einkauf": "Hardware", &"finanzierung": "Funding", &"start": "Savings",
	&"miete": "Rent", &"kaution": "Deposit", &"gutschrift": "Credits", &"gemeinde": "Community", &"firmen": "Enterprise"}
const CATEGORY_TONE := {&"abo": &"ok", &"api": &"ok", &"strom": &"warn", &"gehalt": &"lilac",
	&"zinsen": &"alarm", &"einkauf": &"info", &"finanzierung": &"ok", &"miete": &"warn", &"kaution": &"info", &"gutschrift": &"alarm", &"gemeinde": &"lilac", &"firmen": &"ok"}


static func bank(snap: Dictionary) -> Dictionary:
	var st := _stats(snap)
	var runway := float(st.get("runway_days", INF))
	var cash := float(st.get("cash", 0.0))
	var level := OK
	if cash < 0.0 or runway < RUNWAY_ALERT:
		level = ALERT
	elif runway < RUNWAY_WARN:
		level = WARN
	var entries: Array = []
	for e: Dictionary in snap.get("entries", []):
		entries.append({"text": e.text, "time_text": Fmt.stamp(float(e.t), st),
			"category_text": _t(CATEGORY_TEXT.get(StringName(e.get("category", &"")), "Other")),
			"category_tone": CATEGORY_TONE.get(StringName(e.get("category", &"")), &"neutral"),
			"amount_text": Fmt.money_signed(float(e.amount)), "positive": float(e.amount) >= 0.0})
	var burn := float(st.get("burn_day", 0.0))
	return {
		"cash": cash, "cash_text": Fmt.money(cash),
		"available_text": _t("%s available incl. credit") % Fmt.money(float(st.get("available", 0.0))),
		"credit_text": _t("Credit used: %s of %s") % [Fmt.money(float(st.get("credit_used", 0.0))),
			Fmt.money(float(snap.get("credit_limit", 0.0)))],
		"credit_used": float(st.get("credit_used", 0.0)),
		"revenue_text": Fmt.money(float(st.get("revenue_day", 0.0))) + _t("/day"),
		"opex_text": Fmt.money(float(st.get("opex_day", 0.0))) + _t("/day"),
		"burn_text": (Fmt.money(burn) + _t("/day")) if burn > 0.0 else _t("Profitable"),
		"runway_text": Fmt.days(runway), "level": level,
		"equity_text": _t("You own %s") % Fmt.percent(float(st.get("equity", 1.0))),
		"entries": entries,
	}


# --- Seed-Runde -----------------------------------------------------------------------

static func seed_round(snap: Dictionary) -> Dictionary:
	var st := _stats(snap)
	var rows: Array = []
	var met := 0
	for c: Dictionary in snap.get("criteria", []):
		var frac := 1.0 if c.done else 0.0
		var detail := ""
		if c.has("goal"):
			frac = clampf(float(c.value) / maxf(float(c.goal), 1.0), 0.0, 1.0)
			detail = "%s / %s" % [Fmt.compact(float(c.value)), Fmt.compact(float(c.goal))]
		met += 1 if c.done else 0
		rows.append({"id": c.id, "text": _t(c.text), "done": c.done, "fraction": frac, "detail": detail})
	var offer: Dictionary = st.get("offer", {})
	var offer_view := {}
	if not offer.is_empty():
		offer_view = {
			"from": "%s · %s" % [offer.investor, offer.fund],
			"amount_text": Fmt.money_short(float(offer.amount)),
			"equity_text": _t("for %s of the company") % Fmt.percent(float(offer.equity)),
			"conditions": offer.conditions,
		}
	var round_id := StringName(st.get("round", &"" if bool(st.get("series_a_done", false)) else (&"series_a" if bool(st.get("seed_done", false)) else &"seed")))
	var a := round_id == &"series_a"
	if not offer_view.is_empty():
		offer_view.title = _t("Series A offer") if StringName(offer.get("round", &"seed")) == &"series_a" else _t("Seed offer")
	var done := round_id == &""
	var title := _t("Road to the seed round")
	if a:
		title = _t("Road to Series A")
	elif done:
		title = _t("Series A closed")
	return {
		"rows": rows, "met": met, "total": rows.size(), "done": done, "round": round_id,
		"title": title, "label": _t("Funded") if done else (_t("Series A") if a else _t("Seed round")),
		"short": _t("Funded") if done else (_t("Series A") if a else _t("Seed")),
		"offer": offer_view,
	}


# --- Firmenkunden (Clients-App) ---------------------------------------------------------

## Anfragen mit Bedingungen und Verträge mit Verfügbarkeit gegen das SLA.
static func clients(snap: Dictionary) -> Dictionary:
	var st := _stats(snap)
	var c: Dictionary = snap.get("clients", {})
	var q := float(st.get("quality", 0.0))
	var now := float(st.get("time_h", 0.0))
	var leads: Array = []
	for l: Dictionary in c.get("leads", []):
		var fits := q >= float(l.min_q)
		leads.append({
			"id": int(l.id), "company": String(l.company),
			"ce_text": _t("%d CE reserved") % int(l.ce),
			"price_text": Fmt.money(float(l.price)) + _t("/month"),
			"sla_text": _t("%s uptime") % _sla(float(l.sla)),
			"quality_text": _t("Quality %d+") % int(l.min_q),
			"fits": fits, "why": "" if fits else _t("Your live model is not good enough yet"),
			"expires_text": _t("Answer within %s") % Fmt.duration(maxf(float(l.expires) - now, 0.0)),
		})
	var contracts: Array = []
	for k: Dictionary in c.get("contracts", []):
		var strikes := int(k.get("strikes", 0))
		var service := float(k.get("service", 1.0))
		var level := OK
		if strikes >= EnterpriseBook.MAX_STRIKES - 1 or service < float(k.sla) - 0.1:
			level = ALERT
		elif strikes > 0 or service + 0.0001 < float(k.sla):
			level = WARN
		contracts.append({
			"company": String(k.company), "ce_text": "%d CE" % int(k.ce),
			"price_text": Fmt.money(float(k.price)) + _t("/month"),
			"sla_text": _t("SLA %s") % _sla(float(k.sla)),
			"uptime_text": _t("Yesterday %s") % Fmt.percent(float(k.get("uptime", 1.0))),
			"service": service, "service_text": _t("Now %s") % Fmt.percent(service),
			"strikes": strikes, "strikes_text": _t("%d of %d strikes") % [strikes, EnterpriseBook.MAX_STRIKES],
			"level": level,
		})
	var reserved := float(st.get("client_ce", 0.0))
	var inference := float(st.get("ce", 0.0)) * float((snap.get("alloc", {}) as Dictionary).get(&"inference", 1.0))
	var enabled := bool(c.get("enabled", false))
	var hint := ""
	if not enabled:
		hint = _t("Companies start calling once the seed round is closed.")
	elif leads.is_empty() and contracts.is_empty():
		hint = _t("No requests right now. A salesperson brings more of them.")
	return {
		"leads": leads, "contracts": contracts, "enabled": enabled, "hint": hint,
		"count_text": "%d / %d" % [contracts.size(), Funding.A_CLIENTS],
		"mrr_text": Fmt.money(float(st.get("client_mrr", 0.0))) + _t("/month"),
		"reserved_text": "%s / %s" % [_num(reserved), _num(inference)],
		"reserved_fraction": clampf(reserved / maxf(inference, 0.001), 0.0, 1.0) if reserved > 0.0 else 0.0,
		"tight": reserved > inference + 0.01,
		"signed": int(c.get("signed", 0)), "lost": int(c.get("lost", 0)),
	}


static func _sla(v: float) -> String:
	return "%s%%" % String.num(v * 100.0, 0 if is_equal_approx(v * 100.0, roundf(v * 100.0)) else 1)


# --- Telefon: Status ----------------------------------------------------------------------

static func status(snap: Dictionary) -> Dictionary:
	var st := _stats(snap)
	var temp := float(st.get("temp", 20.0))
	var temp_level := OK
	if bool(st.get("critical", false)) or temp >= HOT_C:
		temp_level = ALERT
	elif temp >= WARM_C:
		temp_level = WARN
	var circuits: Array = []
	var any_tripped := bool(snap.get("main_tripped", false))
	for c: Dictionary in snap.get("circuits", []):
		var ratio := float(c.load_kw) / maxf(float(c.limit_kw), 0.01)
		any_tripped = any_tripped or bool(c.tripped)
		circuits.append({
			"label": _t("Circuit %d") % (int(c.index) + 1),
			"load_text": "%s / %s" % [Fmt.kw(float(c.load_kw)), Fmt.kw(float(c.limit_kw))],
			"ratio": ratio, "tripped": bool(c.tripped),
			"level": ALERT if bool(c.tripped) or ratio > 1.0 else (WARN if ratio > 0.85 else OK),
		})
	var throttle := float(st.get("throttle", 1.0))
	return {
		"temp_text": Fmt.temp(temp), "outside_text": _t("Outside %s") % Fmt.temp(float(st.get("outside", 18.0))),
		"temp_level": temp_level,
		"throttle_text": _t("Throttled to %s") % Fmt.percent(throttle) if throttle < 0.99 else "",
		"door_text": _t("Garage door open") if bool(st.get("door_open", false)) else _t("Garage door closed"),
		"power_text": Fmt.kw(float(st.get("power_kw", 0.0))),
		"price_text": _t("%s/kWh") % Fmt.price(float(st.get("price_kwh", 0.0))),
		"pue_text": "PUE %.2f" % float(st.get("pue", 1.0)),
		"circuits": circuits,
		"main_tripped": bool(snap.get("main_tripped", false)),
		"breaker_note": _t("A breaker tripped. Reset it at the fuse box.") if any_tripped else "",
		"gpus_text": _t("%d GPUs running") % int(st.get("gpus", 0)),
		"events": events(snap),
	}


# --- Ereignisse --------------------------------------------------------------------------

## Laufende Ereignisse als Hinweise: {title, body, left_text, tone, icon, app}
static func events(snap: Dictionary) -> Array:
	var out: Array = []
	for e: Dictionary in _stats(snap).get("events", []):
		var fx: Dictionary = e.get("effects", {})
		var tone := &"warn"
		if fx.has(&"demand"):
			tone = &"ok"
		elif fx.has(&"grant") or fx.has(&"recruit"):
			tone = &"info"
		out.append({"title": _t(String(e.get("name", ""))), "body": _t(String(e.get("desc", ""))),
			"left_text": _t("%s left") % Fmt.duration(float(e.get("left_h", 0.0))),
			"tone": tone, "icon": String(e.get("icon", "status-info")), "app": StringName(e.get("app", &""))})
	return out


# --- Telefon: Startseite -------------------------------------------------------------------

## Kurzübersicht für den Sperr- bzw. Startbildschirm des Telefons.
static func home(snap: Dictionary) -> Dictionary:
	var st := _stats(snap)
	var b := bank(snap)
	var s := status(snap)
	var sd := seed_round(snap)
	return {
		"time_text": Fmt.clock(float(st.get("hour", 0.0))),
		"day_text": Fmt.t("Day %d") % int(st.get("day", 1)),
		"cash_text": b.cash_text, "runway_text": b.runway_text, "bank_level": b.level,
		"temp_text": s.temp_text, "temp_level": s.temp_level,
		"orders": int(st.get("open_orders", 0)),
		"seed_text": "%d/%d" % [sd.met, sd.total], "round_text": sd.label, "round_short": sd.short,
	}


# --- Rack und Geräte (Compute-App) ------------------------------------------------------

const DEVICE_TEXT := {&"fan": "Fan", &"ac": "Air conditioner"}

## Server mit GPU-Kacheln und Geräte für das Kühlungs-Panel.
static func rack(snap: Dictionary) -> Dictionary:
	var st := _stats(snap)
	var throttle := float(st.get("throttle", 1.0))
	var rows: Array = []
	var failed := 0
	var i := 0
	for sv: Dictionary in snap.get("servers", []):
		i += 1
		var tiles: Array = []
		for g: Dictionary in sv.get("gpus", []):
			var level := OK
			var text := _t("%d%% fit") % roundi(float(g.quality))
			if bool(g.failed):
				level = ALERT
				text = _t("Failed")
				failed += 1
			elif bool(g.damaged):
				level = WARN
				text = _t("Damaged")
			elif throttle < 0.99 and bool(sv.powered):
				level = WARN
				text = _t("Throttled")
			tiles.append({"uid": g.uid, "title": _t("%d CE") % roundi(float(g.ce)), "text": text, "level": level})
		var state := _t("Running") if bool(sv.powered) else (_t("Unplugged") if int(sv.circuit) < 0 else _t("No power"))
		rows.append({
			"label": _t("Server %d") % i,
			"circuit_text": _t("Circuit %d") % (int(sv.circuit) + 1) if int(sv.circuit) >= 0 else _t("Not plugged in"),
			"state_text": state, "level": OK if bool(sv.powered) else WARN,
			"gpus": tiles, "free": maxi(int(sv.get("slots", 4)) - tiles.size(), 0),
		})
	var devices: Array = []
	for d: Dictionary in snap.get("devices", []):
		devices.append({"label": _t(DEVICE_TEXT.get(StringName(d.kind), String(d.kind).capitalize())),
			"kind": d.kind, "on": bool(d.powered),
			"state_text": _t("On") if bool(d.powered) else (_t("Unplugged") if int(d.circuit) < 0 else _t("No power"))})
	return {
		"servers": rows, "devices": devices, "failed": failed,
		"door_open": bool(st.get("door_open", false)),
		"empty_text": _t("The rack is empty. Buy a server, then slot GPUs into it."),
		"failed_text": _t("%d GPU failed. Pull it from the rack and send it back.") % failed if failed == 1
			else _t("%d GPUs failed. Pull them from the rack and send them back.") % failed,
	}


# --- Markt (Modelle & Preise) -----------------------------------------------------------

## Rangliste nach Benchmark (Parodie-Name) mit Preisen und Marktanteil.
## Die Konkurrenten kommen aus der Simulation (RivalMarket), die Marktwerte verschieben sich mit ihnen.
const BENCH := "VibeBench"

static func market(snap: Dictionary) -> Dictionary:
	var st := _stats(snap)
	var rv: Dictionary = snap.get("rivals", {})
	var rows: Array = []
	for r: Dictionary in rv.get("rivals", []):
		rows.append({"name": String(r.name), "model": String(r.model), "quality": float(r.quality),
			"sub_text": Fmt.price(float(r.sub)), "api_text": Fmt.price(float(r.api)),
			"share": float(r.get("share", 0.0)), "mine": false})
	var released := bool(st.get("released", false))
	var share := float(rv.get("share", 0.0))
	rows.append({"name": String(_brand(snap).get("company", _t("You"))), "model": String(st.get("model", "")) if released else _t("Not released"),
		"quality": float(st.get("quality", 0.0)) if released else -1.0,
		"sub_text": Fmt.price(float(st.get("sub_price", 0.0))), "api_text": Fmt.price(float(st.get("api_price", 0.0))),
		"share": share, "mine": true})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.quality) > float(b.quality))
	var rank := 0
	for r: Dictionary in rows:
		var ranked := float(r.quality) >= 0.0
		if ranked:
			rank += 1
		r.rank_text = "#%d" % rank if ranked else "—"
		r.quality_text = "%d" % roundi(float(r.quality)) if ranked else "—"
		r.share_text = Fmt.percent(float(r.share)) if ranked else "—"
	var pending: Array = []
	for r: Dictionary in rv.get("rivals", []):
		if String(r.get("announced", "")) != "":
			pending.append(_t("%s announced %s. Not shipped yet.") % [r.name, r.announced])
	return {
		"rows": rows, "bench_text": _t("%s score") % BENCH, "pending": pending,
		"share_text": Fmt.percent(share) if released else "—",
		"sub_ref_text": _t("Market %s") % Fmt.price(float(st.get("ref_sub", InferenceMarket.REF_SUB_PRICE))),
		"api_ref_text": _t("Market %s") % Fmt.price(float(st.get("ref_api", InferenceMarket.REF_API_PRICE))),
	}


# --- Zielführung ---------------------------------------------------------------------------

## Angekommene Lieferungen, die noch jemand holen muss, je Ort: [{site, pickup, count, title}].
## site: &"shop" (Abholung beim Händler), &"garage" oder &"hall" (vor der Tür).
static func arrived(snap: Dictionary) -> Array[Dictionary]:
	var by_site := {}
	for o: Dictionary in snap.get("orders", []):
		if o.get("status") != OrderBook.ANGEKOMMEN:
			continue
		var pickup: bool = o.get("kind", &"") == &"abholung"
		var site: StringName = &"shop" if pickup else (&"hall" if StringName(o.get("site", &"")) == &"hall" else &"garage")
		if not by_site.has(site):
			by_site[site] = {"site": site, "pickup": pickup, "count": 0, "title": String(o.get("name", ""))}
		by_site[site].count += maxi(int(o.get("qty", 1)), 1)
	var out: Array[Dictionary] = []
	for site: StringName in [&"shop", &"garage", &"hall"]:
		if by_site.has(site):
			out.append(by_site[site])
	return out


## Der nächste sinnvolle Schritt bis zur Seed-Runde (Laptop-Desktop, Telefon, HUD).
## app: welche Laptop-App dabei hilft (leer = Arbeit in der Garage).
static func next_step(snap: Dictionary) -> Dictionary:
	var st := _stats(snap)
	var servers: Array = snap.get("servers", [])
	var gpu_count := 0
	for sv: Dictionary in servers:
		gpu_count += (sv.get("gpus", []) as Array).size()
	var ordered := {}
	var waiting := false
	for o: Dictionary in snap.get("orders", []):
		if o.status != OrderBook.RETOURE:
			ordered[o.get("item_id", &"")] = true
		if o.status == OrderBook.ANGEKOMMEN:
			waiting = true
	var kinds := {}
	for c: Dictionary in snap.get("catalog", []):
		kinds[c.id] = (c.get("spec", {}) as Dictionary).get("kind", &"")
	var ordered_kind := func(kind: StringName) -> bool:
		for id in ordered:
			if kinds.get(id, &"") == kind:
				return true
		return false
	var run: Dictionary = snap.get("training", {})
	var released := bool(st.get("released", false))
	var hall_gpus := 0
	for site: Dictionary in snap.get("sites", []):
		if int(site.get("tier", 1)) >= 2 and bool(site.get("rented", false)):
			hall_gpus += int(site.get("gpus", 0))
	var tier2 := int(st.get("site_tier", 1)) >= 2
	var users_ok := float(st.get("users", 0.0)) >= Funding.MIN_USERS
	var mrr_ok := float(st.get("mrr", 0.0)) >= Funding.MIN_MRR
	# Erste Einkäufe: Werkzeug und Rack (fertig, sobald bestellt oder schon da; alte Spielstände
	# mit Servern haben beides längst)
	var setup: Dictionary = snap.get("setup", {})
	var tool_offers := 0
	var tools_ordered := 0
	for id in kinds:
		if kinds[id] == &"tool":
			tool_offers += 1
			tools_ordered += 1 if ordered.has(id) else 0
	var has_tools := not servers.is_empty() or int(setup.get("tools", 0)) >= tool_offers \
		or tools_ordered >= tool_offers
	var has_rack: bool = not servers.is_empty() or bool(setup.get("rack", false)) or bool(ordered_kind.call(&"rack"))
	var steps: Array = [
		[has_tools, "Buy your tools",
			"Box cutter, cordless drill and antistatic strap. Open the laptop and visit the shop.", &"shop"],
		[has_rack, "Buy a rack",
			"Servers need somewhere to live. A flat-pack rack will do.", &"shop"],
		[not servers.is_empty() or ordered_kind.call(&"server"), "Buy a server",
			"Every AI empire starts with a used server. Check the shop.", &"shop"],
		[gpu_count > 0 or ordered_kind.call(&"gpu"), "Buy a GPU",
			"A server without GPUs is a very loud space heater.", &"shop"],
		[not servers.is_empty() and gpu_count > 0,
			"Collect your delivery" if waiting else "Install the hardware",
			"Something is waiting for you. Go and get it." if waiting
				else "Build the rack, carry the server in, then slot the GPU in.", &"deliveries" if waiting else &""],
		[not run.is_empty() or released, "Start training",
			"Pick a model in the Models app and give it compute.", &"models"],
		[bool(run.get("can_release", false)) or released, "Reach the 50% checkpoint",
			"Training runs on its own. Keep the garage cool.", &"compute"],
		[released, "Release your model", "Ship it. Perfection is for companies with funding.", &"models"],
		[users_ok and mrr_ok, "Grow to %d users and €%s MRR" % [int(Funding.MIN_USERS), Fmt.count(Funding.MIN_MRR)],
			"Tune prices and keep enough inference compute.", &"models"],
		[int(st.get("team", 0)) >= Funding.MIN_TEAM, "Hire your first person",
			"Investors like to see that someone besides you believes in this.", &"team"],
		[bool(st.get("seed_done", false)), "Close the seed round",
			"Read the offer and sign it." if not (st.get("offer", {}) as Dictionary).is_empty()
				else "Hit every criterion and an investor will call.", &"messages"],
		[tier2, "Rent the business park hall",
			"The garage fuse box has given all it can. Sign for the hall in Property.", &"sites"],
		[hall_gpus > 0, "Move GPUs to the hall",
			"Drive servers over in the car, or have new ones delivered. Rack them in the hall.", &"sites", &"hall"],
		[int(st.get("clients", 0)) >= Funding.A_CLIENTS or bool(st.get("series_a_done", false)), "Sign %d paying companies" % Funding.A_CLIENTS,
			"Companies call with requests. Sign them in Clients and keep enough inference for their SLA.", &"clients"],
		[bool(st.get("series_a_done", false)), "Close Series A",
			"Read the offer and sign it." if StringName((st.get("offer", {}) as Dictionary).get("round", &"")) == &"series_a"
				else "Ten companies, v1, the hall and €%dk MRR. Then the VCs call." % int(Funding.A_MRR / 1000.0), &"messages"],
		[int(st.get("top_major", 0)) >= 2, "Release a v2 model",
			"Research the v2 architecture, then train it on the hall's compute.", &"models"],
	]
	for i in steps.size():
		var s: Array = steps[i]
		if not s[0]:
			return {"step": i + 1, "total": steps.size(), "title": _t(s[1]), "body": _t(s[2]), "app": s[3], "done": false,
				"place": s[4] if s.size() > 4 else &""}
	return {"step": steps.size(), "total": steps.size(), "title": _t("v2 is live"),
		"body": _t("From garage to business park. Time to scale."), "app": &"models", "done": true}
