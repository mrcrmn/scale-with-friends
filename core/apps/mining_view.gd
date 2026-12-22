class_name MiningView
extends RefCounted
## Mining-Karte der Compute-App: Kurs, Ertrag, Stromkosten und der eine sinnvolle nächste Handgriff.
## Bewusst nur ein Vorschlag zum Anklicken und keine Automatik: Das Abwägen bleibt beim Spieler.

## Ab diesem Anteil an der Gesamtleistung lohnt ein Hinweis auf Leerlauf
const MIN_IDLE := 0.05
## Reserve über dem aktuellen Bedarf, damit neue Nutzer nicht gleich warten (Anteil am Bedarf)
const RESERVE := 0.15
const SHORT := 0.97
const KEYS: Array[StringName] = [&"inference", &"training", &"research", &"mining"]

const NONE := &""
const MINE_IDLE := &"mine_idle"    ## ungenutzte Leistung aufs Mining legen
const GIVE_BACK := &"give_back"    ## Nutzer warten: Leistung zurück an die Inferenz
const STOP := &"stop"              ## Strom kostet mehr, als die Coins bringen


## {price_text, trend, trend_text, history, income_text, power_text, net_text, net, mining, note, level, action, action_text, alloc}
static func build(snap: Dictionary) -> Dictionary:
	var st: Dictionary = snap.get("stats", {})
	var coin: Dictionary = st.get("coin", {})
	var alloc := _alloc(snap)
	var mining_ce := float(st.get("ce_mining", 0.0))
	var income := float(coin.get("income_h", 0.0))
	var power := mining_ce * float(coin.get("power_ce", 0.0))
	var trend := float(coin.get("trend", 0.0))
	var d := {
		"price_text": "€%.2f" % float(coin.get("price", 0.0)), "trend": trend,
		"trend_text": ("+" if trend >= 0.0 else "-") + Fmt.percent(absf(trend)),
		"history": coin.get("history", []), "mining": mining_ce > 0.0,
		"income_text": _hourly(income), "power_text": _hourly(-power), "net": income - power, "net_text": _hourly(income - power),
		"note": "", "level": AppViews.OK, "action": NONE, "action_text": "", "alloc": alloc,
	}
	d.merge(_advice(st, coin, alloc), true)
	return d


static func _advice(st: Dictionary, coin: Dictionary, alloc: Dictionary) -> Dictionary:
	var ce := float(st.get("ce", 0.0))
	if ce <= 0.0:
		return {"note": _t("No GPUs, no coins.")}
	var share := float(alloc[&"mining"])
	var demand := float(st.get("demand_ce", 0.0))
	var used := float(st.get("ce_inference", 0.0))
	if share > 0.0 and bool(st.get("released", false)) and demand > 0.0 and used / demand < SHORT:
		var back := minf(share, (demand * (1.0 + RESERVE) - used) / ce)
		return {"level": AppViews.ALERT, "action": GIVE_BACK, "alloc": _move(alloc, back, &"mining", [&"inference"]),
			"action_text": _t("Give %s CE to inference") % _ce(back * ce),
			"note": _t("Your users need this compute. A served user pays more than a coin.")}
	var pays := float(coin.get("earn_ce", 0.0)) > float(coin.get("power_ce", 0.0))
	if not pays:
		if share <= 0.0:
			return {"note": _t("Power costs more than the coins bring in right now. Wait for a better price.")}
		return {"level": AppViews.WARN, "action": STOP, "action_text": _t("Stop mining"),
			"alloc": _move(alloc, share, &"mining", [&"inference"]),
			"note": _t("Power costs more than the coins bring in right now. Let the cards rest.")}
	var idle := (float(st.get("ce_idle", 0.0)) - used * RESERVE) / ce
	if idle >= MIN_IDLE:
		var next := alloc.duplicate()
		var from := float(alloc[&"inference"]) + float(alloc[&"training"])
		# Ohne Training arbeitet dessen Anteil für die Inferenz: beide geben im Verhältnis ab.
		for key: StringName in [&"inference", &"training"]:
			next[key] = float(alloc[key]) * (1.0 - minf(idle / maxf(from, 0.001), 1.0))
		next[&"mining"] = share + minf(idle, from)
		return {"action": MINE_IDLE, "alloc": next, "action_text": _t("Mine with %s idle CE") % _ce(idle * ce),
			"note": _t("%s CE have nothing to do right now.") % _ce(idle * ce)}
	if share > 0.0:
		return {"note": _t("Mining runs the cards at full load: more heat, more power. Keep an eye on your users.")}
	return {"note": _t("All your compute is busy. Mining pays off when cards sit idle.")}


## Verschiebt einen Anteil; mehrere Empfänger teilen ihn sich gleichmäßig.
static func _move(alloc: Dictionary, amount: float, from: StringName, to: Array[StringName]) -> Dictionary:
	var next := alloc.duplicate()
	next[from] = maxf(float(alloc[from]) - amount, 0.0)
	for key in to:
		next[key] = float(alloc[key]) + amount / to.size()
	return next


static func _alloc(snap: Dictionary) -> Dictionary:
	var given: Dictionary = snap.get("alloc", {})
	var out := {}
	for key in KEYS:
		out[key] = float(given.get(key, 0.0))
	return out


static func _ce(v: float) -> String:
	return Fmt.count(v) if v >= 10.0 else "%.1f" % v


static func _hourly(v: float) -> String:
	return Fmt.money_signed(v) + _t("/h")


static func _t(key: String) -> String:
	return Fmt.t(key)
