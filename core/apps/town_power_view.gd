class_name TownPowerView
extends RefCounted
## Texte und Zahlen der Karte „Sell power“ aus dem Snapshot (Abschnitt "town_power" aus PowerSales.public).

const STAGES := ["Nobody noticed yet", "A few streets", "A quarter of the town", "Half the valley", "The whole valley"]


static func _t(key: String) -> String:
	return Fmt.t(key)


static func _price(v: float) -> String:
	return _t("%s/kWh") % Fmt.price(v)


## Leer, solange es keine eigenen Quellen gibt (dann zeigt die Karte nur, wie es losgeht).
static func card(snap: Dictionary) -> Dictionary:
	var s: Dictionary = snap.get("town_power", {})
	var st: Dictionary = snap.get("stats", {})
	if s.is_empty() or not bool(s.get("active", false)):
		return {"active": false}
	var stage := clampi(int(s.stage), 0, STAGES.size() - 1)
	var share := float(s.share)
	var out := {
		"active": true,
		"sold_text": Fmt.kw(float(s.sold_kw)), "price_text": _price(float(s.price)),
		"income_text": AppViews._daily(float(s.income_h) * 24.0),
		"share": clampf(share, 0.0, 1.0), "share_text": Fmt.percent(share), "stage_text": _t(STAGES[stage]), "marks": s.stage_at,
		"trust": float(s.trust), "trust_text": trust_text(float(s.trust)),
		"trust_hint": _t("A town that trusts you pays a little more and digs faster."),
		"prices": s.prices, "minute": snappedf(float(st.get("hour", 0.0)), 0.25),
		"hint": _hint(s), "line": _line(s.line, float(st.get("available", 0.0))),
		"contract": _contract(s), "offers": _offers(s), "plea": plea(s), "promise": _promise(s),
		"party": bool(s.can_switch),
	}
	return out


static func trust_text(v: float) -> String:
	if v < 0.25:
		return _t("Suspicious")
	if v < 0.45:
		return _t("Careful")
	if v < 0.65:
		return _t("Friendly")
	return _t("Proud of you") if v < 0.85 else _t("Named a pigeon after you")


## Warum gerade Strom liegen bleibt oder nichts fließt
static func _hint(s: Dictionary) -> String:
	if float(s.surplus_kw) < 0.05:
		return _t("You use everything you make. Only what is left over can be sold.")
	if float(s.wasted_kw) < 1.0:
		return ""
	if float(s.sold_kw) < float(s.line.kw) - 1.0:
		return _t("%s go to waste: the town does not need more right now.") % Fmt.kw(float(s.wasted_kw))
	return _t("%s go to waste: the cable to the town is too thin.") % Fmt.kw(float(s.wasted_kw))


static func _line(l: Dictionary, available: float) -> Dictionary:
	var up: Dictionary = l.next
	var out := {"text": _t("Up to %s") % Fmt.kw(float(l.kw)), "pending": bool(l.pending), "progress": float(l.progress),
		"can_order": String(l.problem) == "", "affordable": true, "order_text": "", "wait_text": "", "pending_text": "", "why": ""}
	if up.is_empty():
		out.why = _t("Thickest cable in the valley")
		return out
	out.order_text = _t("Upgrade to %s · %s") % [Fmt.kw(float(up.kw)), Fmt.money(float(up.cost))]
	out.affordable = available >= float(up.cost)
	out.why = _t("Not enough money")
	out.wait_text = _t("Takes %s") % Fmt.duration(float(up.hours) * float(l.wait))
	if out.pending:
		out.pending_text = _t("%s in %s") % [Fmt.kw(float(up.kw)), Fmt.duration(float(l.left_h))]
	return out


static func _contract(s: Dictionary) -> Dictionary:
	var c: Dictionary = s.contract
	if c.is_empty():
		return {}
	var short := float(s.contract_kw) < float(c.kw) - 0.5
	return {
		"title": _t("%s around the clock") % Fmt.kw(float(c.kw)), "price_text": _price(float(c.price)),
		"served": clampf(float(c.served), 0.0, 1.0), "served_text": Fmt.percent(float(c.served)),
		"next_text": _t("Billed in %s") % Fmt.duration(maxf(PowerMarket.WINDOW_H - float(c.win_h), 0.0)),
		"short": short, "short_text": _t("%s missing right now") % Fmt.kw(maxf(float(c.kw) - float(s.contract_kw), 0.0)) if short else "",
		"strikes_text": _t("Strike %d of %d") % [int(c.strikes), int(c.max_strikes)] if int(c.strikes) > 0 else _t("Spotless"),
		"level": AppViews.ALERT if int(c.strikes) > 1 else (AppViews.WARN if short or int(c.strikes) > 0 else AppViews.OK),
	}


static func _offers(s: Dictionary) -> Array:
	if not (s.contract as Dictionary).is_empty():
		return []
	return (s.offers as Array).map(func(o: Dictionary) -> Dictionary:
		return {"kw": float(o.kw), "text": Fmt.kw(float(o.kw)), "open": String(o.problem) == "", "why": _t(String(o.problem)),
			# Mehr zusagen, als gerade übrig ist, darf man – es wird nur teuer
			"risky": float(o.kw) > float(s.surplus_kw)})


## Offene Bitte des Bürgermeisters mit den Folgen als Schilder [Text, Ton, Icon]
static func plea(s: Dictionary) -> Dictionary:
	var p: Dictionary = s.get("plea", {})
	if p.is_empty():
		return {}
	var tags: Array = []
	var hours := float(p.lasts_h)
	if float(p.training) < 1.0:
		tags.append([_t("Training at %s for %s") % [Fmt.percent(float(p.training)), Fmt.duration(hours)], &"warn", "app-models"])
	if not is_equal_approx(float(p.price), 1.0):
		tags.append([_t("Power price %+d%% for %s") % [roundi((float(p.price) - 1.0) * 100.0), Fmt.duration(hours)],
			&"ok" if float(p.price) > 1.0 else &"warn", "power-price"])
	if not is_zero_approx(float(p.cash)):
		tags.append([Fmt.money_signed(float(p.cash)), &"ok" if float(p.cash) > 0.0 else &"warn", "money"])
	return {"id": p.id, "title": _t(String(p.title)), "icon": p.icon, "text": _t(String(p.text)), "yes": _t(String(p.yes_label)),
		"no": _t(String(p.no_label)), "tags": tags, "left_text": Fmt.duration(float(p.left_h))}


static func _promise(s: Dictionary) -> String:
	var p: Dictionary = s.promise
	if p.is_empty():
		return ""
	if float(p.training) < 1.0:
		return _t("You promised to help: training runs at %s for another %s.") % [Fmt.percent(float(p.training)), Fmt.duration(float(p.left_h))]
	return _t("You promised the town a friendly price for another %s.") % Fmt.duration(float(p.left_h))
