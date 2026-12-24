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


static func _stats(snap: Dictionary) -> Dictionary:
	return snap.get("stats", {})


## Kleine Werte mit einer Nachkommastelle, größere mit Tausendertrenner
static func _num(v: float) -> String:
	return "%.1f" % v if v < 10.0 and not is_zero_approx(v) else Fmt.count(v)


## Zahl ohne überflüssige Nachkommastelle: 4 → „4“, 2.5 → „2.5“.
static func _short(v: float) -> String:
	return str(roundi(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v


static func _monthly(v: float) -> String:
	return Fmt.money(v) + _t("/month")


static func _daily(v: float) -> String:
	return Fmt.money(v) + _t("/day")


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


# --- Shop ----------------------------------------------------------------------

## wish: Standort, an den geliefert werden soll (ShipTo); jede Ware nennt ihr wirkliches Ziel in „to“.
## ShipTo.SHOP heißt selbst abholen. Was der Händler nicht (mehr) hat, kommt trotzdem per Bote: dafür
## stehen Preis und Ziel der Lieferung in „list_price“ und „drop“, „left“ ist der Bestand am Tresen.
static func shop(snap: Dictionary, wish := &"") -> Array:
	var avail := float(_stats(snap).get("available", 0.0))
	var out: Array = []
	for c: Dictionary in snap.get("catalog", []):
		var p := float(c.price)
		var stock := int(c.stock)
		var only: bool = c.kind == SelfPickup.KIND
		var counter: Dictionary = c.get("counter", {})
		if only and counter.is_empty():
			counter = {"price": p, "stock": stock}
		var here := not counter.is_empty() and int(counter.stock) != 0
		var pickup := only or (wish == ShipTo.SHOP and here)
		var list := p
		if pickup:
			p = float(counter.price)
			stock = int(counter.stock)
		var hours := float(c.hours)
		var stock_text := _t("In stock")
		var stock_level := OK
		if stock == 0 and pickup:
			stock_text = _t("Sold out · back tomorrow")
			stock_level = WARN
		elif stock == 0:
			stock_text = _t("Out of stock · +%s") % Fmt.duration(OrderBook.BACKORDER_H)
			stock_level = WARN
		elif stock > 0:
			stock_text = _t("%d left") % stock
			stock_level = WARN if stock <= 1 else OK
		var max_qty := mini(MAX_QTY, int(floor(avail / p)) if p > 0.0 else MAX_QTY)
		if pickup and stock >= 0:
			max_qty = mini(max_qty, stock)
		var turnkey: bool = StringName(c.kind) == TurnkeyFloor.KIND
		var to := ShipTo.target(c, StringName((c.get("spec", {}) as Dictionary).get("kind", &"")), snap.get("sites", []),
			&"" if wish == ShipTo.SHOP else wish)
		if to == &"":
			to = TurnkeyFloor.HALL if turnkey else ShipTo.GARAGE
		var delivery_text := _t("Pick up at %s · ready now") % SelfPickup.SHOP if pickup \
			else (_t("Heavy freight %s · %s") if turnkey else _t("Delivery %s · %s")) % [ShipText.way(to), Fmt.duration(hours)]
		if turnkey:
			max_qty = mini(max_qty, TurnkeyView.free_for(snap, StringName(c.get("site", TurnkeyFloor.HALL))))
		out.append({
			"id": c.id, "name": c.name, "shop": c.shop, "desc": c.get("desc", ""),
			"price": p, "price_text": Fmt.money(p),
			"pickup": pickup, "turnkey": turnkey,
			"full_text": _t("No free floor spot %s") % TurnkeyView.where(StringName(c.get("site", TurnkeyFloor.HALL))) if turnkey else "",
			"delivery_text": delivery_text, "to": ShipTo.SHOP if pickup else to, "drop": to, "only_pickup": only,
			"list_price": list, "left": int(counter.stock) if here else 0,
			"saves": list - float(counter.price) if here else 0.0,
			"stock_text": stock_text, "stock_level": stock_level,
			"specs": specs(c.get("spec", {})), "grade": grade(c), "enterprise": bool(c.get("enterprise", false)),
			"affordable": avail >= p, "max_qty": maxi(max_qty, 0),
		})
	return out


## Käuferkreis einer Grafikkarte als Etikett der Shop-Karte; andere Waren haben keines.
static func grade(offer: Dictionary) -> String:
	if StringName((offer.get("spec", {}) as Dictionary).get("kind", &"")) != &"gpu":
		return ""
	return _t("Enterprise") if bool(offer.get("enterprise", false)) else _t("Consumer")


## Kurze Leistungsdaten für die Shop-Karte.
static func specs(spec: Dictionary) -> PackedStringArray:
	var s := PackedStringArray()
	match spec.get("kind", &""):
		&"gpu":
			s.append(_t("%d CE") % roundi(float(spec.get("ce", 0.0))))
			s.append(_t("%s max") % Fmt.watts(float(spec.get("max_kw", 0.0))))
			# Neben dem Verbrauch der eigentliche Unterschied zwischen gebraucht, Consumer und Enterprise
			s.append(_t("%s %% fail/day") % String.num(float(spec.get("failure_rate", 0.0)) * 100.0, 2).trim_suffix(".0"))
		&"server":
			s.append(_t("%d GPU slots") % int(spec.get("gpu_slots", 0)))
			s.append(_t("%s idle") % Fmt.watts(float(spec.get("idle_kw", 0.0))))
			if spec.has("units"):
				s.append(_t("%d U · %d kg") % [int(spec.units), roundi(float(spec.get("weight_kg", 0.0)))])
			var wear := ComputePool.wear_of(spec)
			if wear > 1.5:
				s.append(_t("Eats GPUs"))
			elif wear < 0.8:
				s.append(_t("Gentle on GPUs"))
		&"fan":
			s.append(_t("Best with the door open"))
			if float(spec.airflow) > 1.0:
				s.append(_t("%d× the breeze") % roundi(float(spec.airflow)))
			s.append(Fmt.watts(float(spec.power_kw)))
		&"ac":
			s.append(_t("%s cooling") % Fmt.watts(float(spec.cool_kw)))
			s.append(_t("%s max") % Fmt.watts(float(spec.power_kw)))
			if bool(spec.inverter):
				s.append(_t("Inverter"))
		&"tool":
			s.append(_t(["Tool", "Pro tool", "Industrial tool"][clampi(int(spec.get("tier", 0)), 0, 2)]))
		&"boost":
			s.append(_t("%d puffs of %d s") % [int(spec.get("puffs", 0)), roundi(float(spec.get("seconds", 0.0)))])
			s.append(_t("%d× speed") % roundi(float(spec.get("speed", 1.0))))
			s.append(_t("%d× strength") % roundi(float(spec.get("strength", 1.0))))
		TurnkeyFloor.KIND:
			return TurnkeyView.specs(spec)
		&"rack":
			s.append(_t("42 U"))
			s.append(_t("Flat pack"))
	return s


## Gesamtpreis einer Bestellung an dieses Ziel (ShipTo) und ob das Geld reicht.
static func quote(snap: Dictionary, item_id: StringName, qty: int, to := &"") -> Dictionary:
	for c: Dictionary in snap.get("catalog", []):
		if c.id == item_id:
			var counter: Dictionary = c.get("counter", {})
			var total := float(counter.price if to == ShipTo.SHOP and not counter.is_empty() else c.price) * qty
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
	var pickup: bool = o.kind == SelfPickup.KIND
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
			if left <= OrderBook.ARRIVING_H and not pickup and StringName(o.kind) != TurnkeyFloor.KIND:
				status_text = _t("Arriving now")
			if o.delay_told:
				status_text = _t("Delayed") + " · " + status_text
				level = WARN
		OrderBook.ANGEKOMMEN:
			status_text = _t("Waiting at %s") % o.get("shop", "") if pickup else _upper(ShipText.door(_site_of(o)))
			if StringName(o.kind) == TurnkeyFloor.KIND:
				status_text = _t("The crew waits %s. Clear a floor spot") % TurnkeyView.where(StringName(o.get("site", TurnkeyFloor.HALL)))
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
		"delayed": bool(o.delay_told), "to_text": "" if pickup else ShipText.short(_site_of(o)),
		"at_text": ShipText.door(_site_of(o)), "door_text": _upper(ShipText.door(_site_of(o))),
		"status_text": status_text, "level": level, "progress": progress,
		"placed_text": Fmt.stamp(float(o.placed_h), st),
		"total_text": Fmt.money(float(o.total)) if float(o.total) > 0.0 else _t("Free"),
		"actions": actions,
		"sort": float(o.eta_h) if o.status == OrderBook.UNTERWEGS else -1.0,
	}


## Ziel einer Bestellung; ältere Spielstände haben bei der Garage und bei KI-Racks keines.
static func _site_of(o: Dictionary) -> StringName:
	var site := StringName(o.get("site", &""))
	return site if site != &"" else (TurnkeyFloor.HALL if StringName(o.kind) == TurnkeyFloor.KIND else ShipTo.GARAGE)


static func _upper(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


# --- Compute ---------------------------------------------------------------------

static func compute(snap: Dictionary) -> Dictionary:
	var st := _stats(snap)
	var alloc: Dictionary = snap.get("alloc", {})
	var ce := float(st.get("ce", 0.0))
	var nominal := float(st.get("ce_nominal", 0.0))
	var throttle := float(st.get("throttle", 1.0))
	var rows: Array = []
	for key: StringName in MiningView.KEYS:
		rows.append({"key": key, "label": _t(String(key).capitalize()), "share": float(alloc.get(key, 0.0)),
			"ce_text": _t("%s CE") % _num(ce * float(alloc.get(key, 0.0)))})   # zugeteilt, wie beim Schieben des Reglers
	var note := ""
	var level := OK
	var racks := TurnkeyView.count_text(snap)
	if int(st.get("gpus", 0)) == 0 and racks == "":
		note = _t("No GPUs running. Install a server and GPUs in the rack.")
		level = WARN
	elif throttle < 0.99:
		note = _t("Overheating: GPUs throttled to %s") % Fmt.percent(throttle)
		level = ALERT
	return {
		"ce": ce, "ce_text": _t("%s CE") % _num(ce),
		"nominal_text": _t("of %s CE") % _num(nominal),
		"gpus_text": (_t("%d GPUs") % int(st.get("gpus", 0)) if int(st.get("gpus", 0)) != 1 else _t("1 GPU")) + (" · " + racks if racks != "" else ""),
		"rows": rows, "note": note, "level": level,
		"training": training(snap), "mining": MiningView.build(snap),
	}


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
	var hours := RenewablesView.training_hours(st)
	if run.is_empty():
		return {"active": false, "models": models, "save_modes": modes, "hours": hours, "empty_text": _t("No training yet. Pick a model to start.")}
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
	var saved := clampf(float(run.get("saved_fraction", 0.0)), 0.0, 1.0)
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
	elif hours.waiting and frac < 1.0:
		eta_text = _t("Paused until %s") % RenewablesView.opens_at(st)
	return {
		"active": true, "name": _model_title(snap, String(run.name)), "running": running, "fraction": frac,
		"percent_text": Fmt.percent(frac),
		"eta_text": eta_text,
		"checkpoints": run.get("checkpoints", []),
		"best_text": _t("Best checkpoint Q%d") % roundi(best) if best > 0.0 else "",
		"can_release": can_release, "release_hint": hint,
		"saved_fraction": saved, "saved_text": _t("Saved at %s") % Fmt.percent(saved),
		"save_modes": modes, "hours": hours,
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


# --- Standorte ------------------------------------------------------------------------

## Stimmung der Nachbarschaft je Fußabdruck-Stufe
const NEIGHBOR_TEXT := ["Quiet street", "A note on the door", "Signs in the gardens", "Protest outside"]


## Standorte für die Immobilien-App: gemietet, zu haben oder noch gesperrt.
static func sites(snap: Dictionary) -> Dictionary:
	var rows: Array = []
	var avail := float(_stats(snap).get("available", 0.0))
	var rented := 0
	for s: Dictionary in snap.get("sites", []):
		var is_rented := bool(s.get("rented", false))
		var open := bool(s.get("available", false))
		rented += 1 if is_rented else 0
		var building := bool(s.get("building", false))
		var build_h := float(s.get("build_h", 0.0))
		var state := &"rented" if is_rented else (&"building" if building else (&"available" if open else &"locked"))
		var deposit := float(s.get("deposit", 0.0))
		var rent := float(s.get("rent_month", 0.0))
		var temp := float(s.get("temp", 20.0))
		var level := OK
		if bool(s.get("critical", false)) or bool(s.get("main_tripped", false)):
			level = ALERT
		elif int(s.get("tripped", 0)) > 0 or float(s.get("throttle", 1.0)) < 1.0:
			level = WARN
		var stage := clampi(int(s.get("neighbors", 0)), 0, NEIGHBOR_TEXT.size() - 1)
		var acceptance := clampf(float(s.get("acceptance", 1.0)), 0.0, 1.0)
		var cost := float(s.get("party_cost", 0.0))
		var wait := float(s.get("party_in_h", 0.0))
		var status := ""
		match state:
			&"rented":
				status = _t("Yours")
			&"building":
				status = _t("Under construction")
			&"available":
				status = _t("For rent") if build_h <= 0.0 else _t("Ready to build")
			_:
				status = _t(SiteRoster.lock_text(StringName(s.get("missing", s.get("unlock", &"")))))
		rows.append({
			"id": s.get("id", &""), "name": _t(String(s.get("name", ""))), "tier": int(s.get("tier", 1)),
			"state": state, "status_text": status, "level": level,
			"rent_text": _monthly(rent) if rent > 0.0 else _t("No rent"),
			"deposit_text": Fmt.money(deposit) if deposit > 0.0 else "", "deposit_name": _t("Deposit") if build_h <= 0.0 else _t("Construction"),
			"build_text": Fmt.duration(build_h) if build_h > 0.0 else "", "progress": float(s.get("progress", 0.0)),
			"progress_text": _t("Opens in %s") % Fmt.duration(float(s.get("ready_in_h", 0.0))),
			"hookup": hookup(s, avail) if is_rented else {},
			"power_text": (_t("%s grid · %d circuits × %s") % [Fmt.kw(float(s.get("site_kw", 0.0))),
				int(s.get("circuits", 0)), Fmt.kw(float(s.get("circuit_kw", 0.0)))]) if int(s.get("racks", 0)) > 0
				else _t("%s grid · %d feeds × %s") % [Fmt.kw(float(s.get("site_kw", 0.0))), int(s.get("feeds", 0)), Fmt.kw(float(s.get("feed_kw", 0.0)))],
			"racks_text": _t("%d rack rows") % int(s.get("feeds", 0)) if int(s.get("racks", 0)) == 0
				else (_t("%d racks") % int(s.get("racks", 0)) if int(s.get("racks", 0)) != 1 else _t("1 rack")),
			"load_text": _t("%s of %s") % [Fmt.kw(float(s.get("power_kw", 0.0))), Fmt.kw(float(s.get("site_kw", 0.0)))],
			"load": float(s.get("power_kw", 0.0)) / maxf(float(s.get("site_kw", 1.0)), 0.001),
			"temp_text": Fmt.temp(temp),
			"gpus_text": ((_t("%d GPUs in 1 server") % int(s.get("gpus", 0))) if int(s.get("servers", 0)) == 1
				else _t("%d GPUs in %d servers") % [int(s.get("gpus", 0)), int(s.get("servers", 0))])
				+ (" + " + _t("%d turnkey") % int(s.turnkey) if int(s.get("turnkey", 0)) > 0 else ""),
			"door_text": _t("Door open") if bool(s.get("door_open", false)) else _t("Door closed"),
			"affordable": avail >= deposit,
			"can_rent": state == &"available",
			"neighbors": stage, "mood_text": _t(NEIGHBOR_TEXT[stage]), "mood_level": [OK, OK, WARN, ALERT][stage],
			"acceptance": acceptance, "acceptance_text": Fmt.percent(acceptance),
			"party_text": _t("Sponsor the street party · %s") % Fmt.money(cost),
			"party_affordable": avail >= cost, "can_party": is_rented and wait <= 0.0,
			"party_hint": _t("Next party in %s") % Fmt.duration(wait) if wait > 0.0 else "",
		})
	return {"rows": rows, "rented": rented,
		"pool_text": _t("All rented sites share one compute pool over fiber."),
		"move_text": _t("Load servers into the car, drive them over and rack them in. E on a rack with free hands takes a server out.")}


## Netzanschluss eines Standorts, der sich ausbauen lässt; leer bei festem Hausanschluss.
static func hookup(s: Dictionary, available: float) -> Dictionary:
	var h: Dictionary = s.get("hookup", {})
	if h.is_empty():
		return {}
	var kw := float(h.get("kw", 0.0))
	var planned := float(h.get("planned_kw", 0.0))
	var next_kw := float(h.get("next_kw", 0.0))
	var cost := float(h.get("cost", 0.0))
	var pending := bool(h.get("pending", false))
	return {
		"text": _t("%s of %s in use at full load") % [Fmt.kw(planned), Fmt.kw(kw)],
		"ratio": clampf(planned / maxf(kw, 0.001), 0.0, 1.0),
		"pending": pending, "progress": float(h.get("progress", 0.0)),
		"pending_text": _t("The crew is digging. %s in %s") % [Fmt.kw(next_kw), Fmt.duration(float(h.get("ready_in_h", 0.0)))] if pending else "",
		"can_order": not pending and next_kw > 0.0, "affordable": available >= cost,
		"order_text": _t("Upgrade to %s · %s") % [Fmt.kw(next_kw), Fmt.money(cost)] if next_kw > 0.0 else _t("Biggest connection in the valley"),
		"wait_text": _t("Takes %s") % Fmt.duration(float(h.get("hours", 0.0))) if next_kw > 0.0 and not pending else "",
	}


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
		if float(st.get("ce_mining", 0.0)) > 0.0:
			note = _t("Only %s of requests served. Users are leaving while your GPUs mine coins.") % Fmt.percent(service)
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
		"premium_text": _t("Customers accept %s above market") % Fmt.percent(float(snap.get("bench", {}).get("premium", 0.0)))
			if float(snap.get("bench", {}).get("premium", 0.0)) > 0.0 else "",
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
		"salary_text": _monthly(float(m.get("salary", 0.0))),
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
## (Text und Farbton)
const CATEGORIES := {
	&"abo": ["Subscriptions", &"ok"], &"api": ["API", &"ok"], &"strom": ["Power", &"warn"], &"gehalt": ["Salary", &"lilac"],
	&"zinsen": ["Interest", &"alarm"], &"einkauf": ["Hardware", &"info"], &"finanzierung": ["Funding", &"ok"],
	&"start": ["Savings", &"neutral"], &"miete": ["Rent", &"warn"], &"kaution": ["Deposit", &"info"],
	&"gutschrift": ["Credits", &"alarm"], &"gemeinde": ["Community", &"lilac"], &"firmen": ["Enterprise", &"ok"],
	&"bau": ["Construction", &"info"], &"van": ["Van", &"neutral"],
	&"stromverkauf": ["Power sales", &"ok"], &"stadtstrafe": ["Penalty", &"alarm"],
	&"casino": ["Casino", &"lilac"], &"bar": ["Bar", &"lilac"], &"mining": ["Mining", &"ok"],
	&"cafe": ["Café", &"lilac"], &"gefallen": ["Favors", &"ok"], &"fund": ["Finds", &"ok"],
}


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
		var cat: Array = CATEGORIES.get(StringName(e.get("category", &"")), ["Other", &"neutral"])
		entries.append({"text": e.text, "time_text": Fmt.stamp(float(e.t), st),
			"category_text": _t(cat[0]), "category_tone": cat[1],
			"amount_text": Fmt.money_signed(float(e.amount)), "positive": float(e.amount) >= 0.0})
	var burn := float(st.get("burn_day", 0.0))
	return {
		"cash": cash, "cash_text": Fmt.money(cash),
		"available_text": _t("%s available incl. credit") % Fmt.money(float(st.get("available", 0.0))),
		"credit_text": _t("Credit used: %s of %s") % [Fmt.money(float(st.get("credit_used", 0.0))),
			Fmt.money(float(snap.get("credit_limit", 0.0)))],
		"credit_used": float(st.get("credit_used", 0.0)),
		"revenue_text": _daily(float(st.get("revenue_day", 0.0))),
		"opex_text": _daily(float(st.get("opex_day", 0.0))),
		"burn_text": _daily(burn) if burn > 0.0 else _t("Profitable"),
		"runway_text": Fmt.days(runway), "level": level,
		"equity_text": _t("You own %s") % Fmt.percent(float(st.get("equity", 1.0))),
		"entries": entries,
	}


# --- Seed-Runde -----------------------------------------------------------------------

## Laufende Finanzierungsrunde (leer = alle geschafft): [Titel, Name, Kurzform]
const ROUND_TEXT := {
	&"seed": ["Road to the seed round", "Seed round", "Seed"],
	&"series_a": ["Road to Series A", "Series A", "Series A"],
	&"": ["Series A closed", "Funded", "Funded"],
}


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
	if not offer_view.is_empty():
		var titles := {&"series_a": "Series A offer", &"bridge": "Bridge money offer"}
		offer_view.title = _t(titles.get(StringName(offer.get("round", &"seed")), "Seed offer"))
	var fallback := &"" if bool(st.get("series_a_done", false)) else (&"series_a" if bool(st.get("seed_done", false)) else &"seed")
	var round_id := StringName(st.get("round", fallback))
	var text: Array = ROUND_TEXT[round_id]
	return {
		"rows": rows, "met": met, "total": rows.size(), "done": round_id == &"", "round": round_id,
		"title": _t(text[0]), "label": _t(text[1]), "short": _t(text[2]),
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
			"price_text": _monthly(float(l.price)),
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
			"price_text": _monthly(float(k.price)),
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
		"mrr_text": _monthly(float(st.get("client_mrr", 0.0))),
		"reserved_text": "%s / %s" % [_num(reserved), _num(inference)],
		"reserved_fraction": clampf(reserved / maxf(inference, 0.001), 0.0, 1.0) if reserved > 0.0 else 0.0,
		"tight": reserved > inference + 0.01,
		"signed": int(c.get("signed", 0)), "lost": int(c.get("lost", 0)),
	}


static func _sla(v: float) -> String:
	return "%s%%" % String.num(v * 100.0, 0 if is_equal_approx(v * 100.0, roundf(v * 100.0)) else 1)


# --- Telefon: Status ----------------------------------------------------------------------

## Ist in der Garage irgendeine Sicherung draußen?
static func any_tripped(snap: Dictionary) -> bool:
	return bool(snap.get("main_tripped", false)) \
		or snap.get("circuits", []).any(func(c: Dictionary) -> bool: return bool(c.get("tripped", false)))


static func status(snap: Dictionary) -> Dictionary:
	var st := _stats(snap)
	var temp := float(st.get("temp", 20.0))
	var temp_level := OK
	if bool(st.get("critical", false)) or temp >= HOT_C:
		temp_level = ALERT
	elif temp >= WARM_C:
		temp_level = WARN
	var circuits: Array = []
	for c: Dictionary in snap.get("circuits", []):
		var ratio := float(c.load_kw) / maxf(float(c.limit_kw), 0.01)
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
		"breaker_note": _t("A breaker tripped. Reset it at the fuse box.") if any_tripped(snap) else "",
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
		var label := String(d.get("name", ""))
		devices.append({"label": _t(label if label != "" else DEVICE_TEXT.get(StringName(d.kind), String(d.kind).capitalize())),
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
