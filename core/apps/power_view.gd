class_name PowerView
extends RefCounted
## Zahlen und Texte der App „Power“: Netz des Tals, eigener Verbrauch, Tagesverlauf von Last und Preis,
## Anschluss am Umspannwerk, eigene Stromquellen. Rechnet nur aus dem Snapshot.

const SOURCE_STATE := {&"ruin": ["Out of order", &"alert"], &"building": ["Under construction", &"info"],
	&"idle": ["Standing by", &"info"], &"running": ["Running", &"ok"], &"fault": ["Fault", &"alert"],
	&"charging": ["Charging", &"info"], &"locked": ["Brake is on", &"warn"], &"storm": ["Storm stop", &"warn"]}


static func _t(text: String) -> String:
	return Fmt.t(text)


static func build(snap: Dictionary) -> Dictionary:
	var v: Dictionary = snap.get("valley", {})
	var st: Dictionary = snap.get("stats", {})
	var supply := maxf(float(v.get("supply_kw", 1.0)), 1.0)
	var town := float(v.get("town_kw", 0.0))
	var bought := float(v.get("bought_kw", 0.0))
	var own := float(st.get("own_kw", 0.0))
	var most := maxf(supply, town + bought)      # bei Überlast reicht der Balken über die Grenze hinaus
	return {
		"status": status(v), "hour": float(st.get("hour", 0.0)),
		"town_share": town / most, "you_share": bought / most, "limit_at": supply / most,
		"load_level": _load_level(v),
		"load_text": _t("%s of %s in use") % [Fmt.kw(town + bought), Fmt.kw(supply)],
		"town_text": _t("Town %s") % Fmt.kw(town), "you_text": _t("You %s") % Fmt.kw(bought),
		"free_text": _t("Free %s") % Fmt.kw(maxf(supply - town - bought, 0.0)),
		"evening_text": _t("Around %s the town leaves you %s.") % [Fmt.clock(float(v.get("evening_hour", 19.5))), Fmt.kw(float(v.get("evening_kw", 0.0)))],
		"chart": chart(v), "price": price(v, st),
		"sites": sites(snap), "total_text": Fmt.kw(float(st.get("power_kw", 0.0))),
		"from_text": _t("%s from the grid, %s of your own") % [Fmt.kw(bought), Fmt.kw(own)] if own > 0.05 else _t("All of it from the grid"),
		"cost_text": _t("%s a day at this rate") % Fmt.money(_day_cost(v, bought) + float(st.get("source_cost_h", 0.0)) * 24.0 * GameSim.ECON_SCALE),
		"throttle_text": _t("The substation holds the data center at %s.") % Fmt.percent(float(v.get("cap", 1.0))) if float(v.get("cap", 1.0)) < 0.995 else "",
		"hookups": hookups(snap), "sources": sources(st),
		"policy": StringName(v.get("policy", ValleyGrid.FULL)), "can_choose": bool(v.get("big", false)),
	}


static func _load_level(v: Dictionary) -> StringName:
	match StringName(v.get("state", ValleyGrid.OK)):
		ValleyGrid.OVERLOAD:
			return AppViews.ALERT
		ValleyGrid.TIGHT:
			return AppViews.WARN
	return AppViews.OK


## Kopfzeile: wie es dem Netz geht, in einem Satz
static func status(v: Dictionary) -> Dictionary:
	var level := _load_level(v)
	match level:
		AppViews.ALERT:
			var name := _t(String(v.get("dark_name", "")))
			if name != "":
				return {"level": level, "title": _t("%s is dark") % name,
					"body": _t("Town and data center want more than the substation has. It switched a district off. Yours stayed on, and people noticed.")}
			return {"level": level, "title": _t("The grid is overloaded"), "body": _t("A few more minutes of this and a district goes dark.")}
		AppViews.WARN:
			return {"level": level, "title": _t("The lights are flickering"),
				"body": _t("The valley is running close to its limit. More load now and somebody sits in the dark.")}
	return {"level": level, "title": _t("The valley has power to spare"), "body": _t("Nobody at the substation has heard of you yet. Enjoy it.") if not bool(v.get("big", false))
		else _t("The substation hums along. So do your neighbors.")}


## Tagesverlauf: Last der Stadt, eigener Bezug und Preis je Zeitschritt, dazu die Netzleistung
static func chart(v: Dictionary) -> Dictionary:
	var town: Array[float] = []
	var you: Array[float] = []
	var prices: Array[float] = []
	var bought := snappedf(float(v.get("bought_kw", 0.0)), 5.0)
	for h: Dictionary in v.get("hours", []):
		town.append(float(h.town_kw))
		you.append(bought)
		prices.append(snappedf(float(h.price), 0.005))
	return {"town": town, "you": you, "prices": prices, "limit": float(v.get("supply_kw", 1.0))}


static func price(v: Dictionary, st: Dictionary) -> Dictionary:
	var hours: Array = v.get("hours", [])
	var low := {}
	var high := {}
	for h: Dictionary in hours:
		if low.is_empty() or float(h.price) < float(low.price):
			low = h
		if high.is_empty() or float(h.price) > float(high.price):
			high = h
	var today := float(v.get("day_factor", 1.0)) - 1.0
	var tariff := _t("Household tariff")
	if bool(v.get("big", false)):
		tariff = _t("Large customer, day market")
		if absf(today) >= 0.02:
			tariff += " · " + (_t("%s above usual today") if today > 0.0 else _t("%s below usual today")) % Fmt.percent(absf(today))
	return {"now_text": per_kwh(float(st.get("price_kwh", 0.0))), "tariff_text": tariff,
		"low_text": _t("Cheapest %s at %s") % [per_kwh(float(low.price)), Fmt.clock(float(low.hour))] if not low.is_empty() else "",
		"high_text": _t("Peak %s at %s") % [per_kwh(float(high.price)), Fmt.clock(float(high.hour))] if not high.is_empty() else ""}


## „1.4 of 2.0 MW“: die Einheit nur einmal, wenn beide gleich sind
static func of_kw(kw: float, most: float) -> String:
	var a := Fmt.kw(kw)
	var b := Fmt.kw(most)
	return _t("%s of %s") % [a.get_slice(" ", 0) if a.get_slice(" ", 1) == b.get_slice(" ", 1) else a, b]


static func per_kwh(v: float) -> String:
	return _t("€%s/kWh") % ("%.2f" % v)


## Was der jetzige Bezug über einen ganzen Tag kosten würde
static func _day_cost(v: Dictionary, bought: float) -> float:
	var hours: Array = v.get("hours", [])
	var sum := 0.0
	for h: Dictionary in hours:
		sum += float(h.price)
	return sum / maxf(hours.size(), 1.0) * 24.0 * bought * GameSim.ECON_SCALE


static func sites(snap: Dictionary) -> Array:
	return (snap.get("sites", []) as Array).filter(func(s: Dictionary) -> bool: return bool(s.get("rented", false))).map(
		func(s: Dictionary) -> Dictionary:
			var kw := float(s.get("power_kw", 0.0))
			var most := maxf(float(s.get("site_kw", 1.0)), 0.001)
			return {"id": s.id, "name": _t(String(s.get("name", ""))), "ratio": clampf(kw / most, 0.0, 1.0),
				"text": of_kw(kw, most)})


## Standorte mit ausbaubarem Anschluss; die Wartezeit hängt an der Stimmung der Nachbarn.
static func hookups(snap: Dictionary) -> Array:
	var v: Dictionary = snap.get("valley", {})
	var avail := float((snap.get("stats", {}) as Dictionary).get("available", 0.0))
	var out: Array = []
	for s: Dictionary in snap.get("sites", []):
		if not bool(s.get("rented", false)) or (s.get("hookup", {}) as Dictionary).is_empty():
			continue
		var h := AppViews.hookup(s, avail)
		var liked := float(v.get("popularity", 0.5))
		h.merge({"id": s.id, "name": _t(String(s.get("name", ""))), "popularity": liked,
			"popularity_text": Fmt.percent(liked), "mood_text": wait_mood(float(v.get("wait", 1.0)))})
		out.append(h)
	return out


static func wait_mood(factor: float) -> String:
	if factor < 0.9:
		return _t("The substation likes you. You skip part of the queue.")
	if factor > 1.15:
		return _t("Your paperwork keeps ending up at the bottom of the pile. A street party might help.")
	return _t("You wait like everybody else.")


## Eigene Stromquellen aus stats().sources
static func sources(st: Dictionary) -> Array:
	return (st.get("sources", []) as Array).map(func(s: Dictionary) -> Dictionary:
		var out := float(s.get("output_kw", 0.0))
		var most := float(s.get("capacity_kw", 0.0))
		var look: Array = SOURCE_STATE.get(StringName(s.get("state", &"idle")), [String(s.get("state", "")).capitalize(), &"info"])
		var on := bool(s.get("enabled", true))
		return {"id": s.get("id", &""), "kind": s.get("kind", &""), "name": _t(String(s.get("title", ""))),
			"state_text": _t(look[0]) if on else _t("Switched off"), "level": look[1] if on else AppViews.WARN,
			"ratio": clampf(absf(out) / maxf(most, 0.001), 0.0, 1.0), "charging": out < -0.05,
			"output_text": _t("Charging %s") % Fmt.kw(-out) if out < -0.05 else of_kw(out, most),
			"cost_text": _t("%s a day") % Fmt.money(float(s.cost_h) * 24.0 * GameSim.ECON_SCALE) if float(s.get("cost_h", 0.0)) > 0.0 else ""})
