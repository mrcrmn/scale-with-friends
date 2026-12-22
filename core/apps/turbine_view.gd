class_name TurbineView
extends RefCounted
## Texte und Zahlen der Gasturbinen-Karte im Laptop, aus dem Snapshot der Simulation (ohne Nodes).


static func build(snap: Dictionary) -> Dictionary:
	var fleet: Array = (snap.get("sources", []) as Array).filter(func(s: Dictionary) -> bool: return s.get("kind", &"") == TurbineFleet.KIND)
	var money := float((snap.get("stats", {}) as Dictionary).get("available", snap.get("available", 0.0)))
	var why := _problem(snap, fleet.size())
	return {
		"show": why != "locked", "rows": fleet.map(_row), "count_text": "%d / %d" % [fleet.size(), TurbineFleet.MAX],
		"problem": "" if why == "locked" else why,
		"rent_text": Fmt.t("Rent for %s a day") % Fmt.money(TurbineFleet.RENT_DAY), "can_rent": money >= TurbineFleet.RENT_DAY,
		"buy_text": Fmt.t("Buy for %s") % Fmt.money(TurbineFleet.BUY), "can_buy": money >= TurbineFleet.BUY,
		"fuel_text": Fmt.t("A full tank costs %s and lasts one day at full power.") % Fmt.money(TurbineFleet.tank_price()),
		"noise_text": _noise(fleet),
	}


## Warum es gerade keine weitere gibt; "locked" = das Rechenzentrum ist noch kein Thema
static func _problem(snap: Dictionary, have: int) -> String:
	for s: Dictionary in snap.get("sites", []):
		if s.get("id", &"") == TurbineFleet.SITE and (bool(s.get("rented", false)) or bool(s.get("building", false))):
			return Fmt.t("The county allows four turbines, not five") if have >= TurbineFleet.MAX else ""
	return "locked"


static func _row(s: Dictionary) -> Dictionary:
	var fuel := clampf(float(s.get("fuel", 0.0)), 0.0, 1.0)
	var state := StringName(s.get("state", TurbineSource.PARKED))
	var plugged := int(s.get("socket", -1)) >= 0
	var at_yard := (s.get("at", []) as Array).is_empty()
	var text := Fmt.t("Parked, not plugged in")
	var level := &"warn"
	var hint := Fmt.t("Tow it to a pad at the data center, unhitch it and plug in its cable.")
	if bool(s.get("towed", false)):
		text = Fmt.t("On the hook")
		level = &"info"
	elif at_yard:
		text = Fmt.t("Waiting for pickup")
		level = &"info"
		hint = Fmt.t("It stands at Megawatt Mike's on Mill Road. Back the van up to the hitch.")
	elif plugged:
		match state:
			TurbineSource.DRY:
				text = Fmt.t("Tank empty")
				level = &"alert"
				hint = Fmt.t("The nozzle hangs at the fuel station next to the pads.")
			TurbineSource.RUNNING:
				text = Fmt.t("Running")
				level = &"warn" if fuel < TurbineSource.LOW else &"ok"
				hint = Fmt.t("Fuel for about %s") % Fmt.duration(float(s.get("hours_left", 0.0)))
			_:
				text = Fmt.t("Switched off")
				hint = Fmt.t("Plugged in and ready to start.")
	var days := int(float(s.get("run_h", 0.0)) / 24.0) + 1
	return {
		"id": s.get("id", &""), "name": Fmt.t(String(s.get("title", ""))), "state_text": text, "level": level, "hint": hint,
		"output_text": Fmt.kw(float(s.get("output_kw", 0.0))), "load": clampf(float(s.get("load", 0.0)), 0.0, 1.0),
		"fuel": fuel, "fuel_text": "%d %%" % roundi(fuel * 100.0),
		"plugged": plugged, "enabled": bool(s.get("enabled", true)), "can_switch": plugged and fuel > 0.0,
		"can_return": not plugged and not bool(s.get("towed", false)),
		"return_text": Fmt.t("Sell for %s") % Fmt.money(TurbineFleet.BUY * TurbineFleet.SELL_SHARE) if bool(s.get("owned", false)) else Fmt.t("Give it back"),
		"cost_text": Fmt.t("Yours") if bool(s.get("owned", false)) else Fmt.t("%s a day") % Fmt.money(TurbineFleet.RENT_DAY),
		"days_text": Fmt.t("Temporary, day %d") % days if float(s.get("run_h", 0.0)) > 0.0 else "",
	}


static func _noise(fleet: Array) -> String:
	var n := fleet.filter(func(s: Dictionary) -> bool: return s.get("state", &"") == TurbineSource.RUNNING).size()
	if n == 0:
		return Fmt.t("Loud when they run. Neighbors complain, and complaints slow down your permits.")
	return Fmt.t("One turbine is running. The neighbors can hear it.") if n == 1 else Fmt.t("%d turbines are running. The neighbors stopped using their garden.") % n
