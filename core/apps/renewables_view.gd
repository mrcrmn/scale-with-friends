class_name RenewablesView
extends RefCounted
## Zahlen und Texte der Karten „Solar field“, „Wind turbines“ und „Batteries“ in der App Power und der Wahl,
## wann trainiert wird. Rechnet nur aus dem Snapshot.


static func _t(text: String) -> String:
	return Fmt.t(text)


static func _source(snap: Dictionary, id: StringName) -> Dictionary:
	for s: Dictionary in (snap.get("stats", {}) as Dictionary).get("sources", []):
		if StringName(s.get("id", &"")) == id:
			return s
	return {}


static func build(snap: Dictionary) -> Dictionary:
	var r: Dictionary = snap.get("renewables", {})
	var cash := float((snap.get("stats", {}) as Dictionary).get("available", 0.0))
	var d := {"unlocked": bool(r.get("unlocked", false)), "solar": {}, "wind": {}, "battery": {}, "battery_dc": {}}
	if d.unlocked:
		d.solar = solar(_source(snap, Renewables.SOLAR), float(r.get("sun", 0.0)), cash)
		d.wind = wind(_source(snap, Renewables.WIND), float(r.get("wind", 0.0)), cash)
		d.battery = battery(_source(snap, Renewables.BATTERY), bool(d.solar.owned), cash)
		if bool(r.get("datacenter", false)):
			d.battery_dc = battery(_source(snap, Renewables.BATTERY_DC), true, cash, Renewables.BATTERY_DC)
	return d


static func _days(hours: float) -> String:
	return Fmt.duration(hours)


static func solar(s: Dictionary, sun: float, cash: float) -> Dictionary:
	var data := RenewablesData.current()
	if s.is_empty():
		return {"owned": false, "price_text": _t("Buy for %s") % Fmt.money(data.field_price), "affordable": cash >= data.field_price,
			"about": _t("Two of twelve rows still work, somewhere under the sand. Room for %s in full sun.") % Fmt.kw(data.rows * data.row_kw)}
	var rows := int(s.rows)
	var queue := int(s.queue)
	var out := float(s.output_kw)
	var dust := float(s.dust)
	var d := {"owned": true, "rows": rows, "rows_max": int(s.rows_max), "queue": queue,
		"rows_text": _t("%d of %d rows") % [rows, int(s.rows_max)],
		"output_text": PowerView.of_kw(out, rows * data.row_kw),
		"ratio": clampf(out / maxf(rows * data.row_kw, 1.0), 0.0, 1.0),
		"clean": snappedf(1.0 - dust, 0.01), "clean_text": _t("%s clean") % Fmt.percent(1.0 - dust),
		"dust_text": _t("Dust costs you %s of the power. Wipers hang in the shed by the gate, or wait for a good rain.") % Fmt.percent(dust * data.dust_loss) if dust > 0.3 else "",
		"sun_text": _t("The sun is down.") if sun < 0.01 else _t("Sun right now: %s") % Fmt.percent(sun),
		"can_add": rows + queue < int(s.rows_max), "affordable": cash >= data.row_price,
		"add_text": _t("Add a row · %s") % Fmt.money(data.row_price), "build_text": "", "progress": float(s.progress)}
	if queue > 0:
		d.build_text = (_t("Row %d is going up, %s to go") if queue == 1 else _t("Row %d is going up, %s to go for all") ) % [
			rows + 1, _days((queue - float(s.progress)) * data.row_hours)]
	if not d.can_add:
		d.add_text = _t("The field is full")
	return d


static func wind(s: Dictionary, breeze: float, cash: float) -> Dictionary:
	var data := RenewablesData.current()
	var share := WindSource.curve(breeze, data.wind_from, data.wind_full)
	var leased: Array = s.get("leases", [])
	var waiting: Array = s.get("waiting", [])
	var halted := bool(s.get("halted", false))
	var list: Array = []
	for i in data.turbines:
		var mine: bool = i < leased.size() and bool(leased[i])
		var state := [_t("For lease"), &"neutral"]
		if mine and waiting.has(i):
			state = [_t("Brake is on"), &"warn"]
		elif mine and halted:
			state = [_t("Storm stop"), &"warn"]
		elif mine:
			state = [Fmt.kw(share * data.turbine_kw), &"ok"]
		list.append({"index": i, "name": _t("Turbine %d") % (i + 1), "mine": mine, "state_text": state[0], "tone": state[1]})
	return {"list": list, "affordable": cash >= data.lease_deposit,
		"ratio": clampf(float(s.get("output_kw", 0.0)) / (data.turbines * data.turbine_kw), 0.0, 1.0),
		"output_text": PowerView.of_kw(float(s.get("output_kw", 0.0)), leased.count(true) * data.turbine_kw) if not s.is_empty() else "",
		"terms_text": _t("%s once, then %s a day each, wind or no wind. Up to %s per turbine.") % [Fmt.money(data.lease_deposit), Fmt.money(data.lease_month), Fmt.kw(data.turbine_kw)],
		"wind_text": wind_text(breeze, share),
		"hint": _t("A leased turbine stands still until somebody releases the brake at its foot. After a storm one may be stuck again.") if not waiting.is_empty() else ""}


static func wind_text(breeze: float, share: float) -> String:
	if share < 0.02:
		return _t("Hardly a breeze on the ridge right now.")
	if breeze > 0.7:
		return _t("It is blowing hard up there: %s of full power.") % Fmt.percent(share)
	return _t("Enough wind for %s of full power.") % Fmt.percent(share)


## Karte der Batterien an einem Ort; has_pads = dort gibt es Stellplätze
static func battery(s: Dictionary, has_pads: bool, cash: float, place := Renewables.BATTERY) -> Dictionary:
	var data := RenewablesData.current()
	var at_dc := place == Renewables.BATTERY_DC
	var slots := data.dc_units if at_dc else data.units
	var units := int(s.get("units", 0))
	var queue := int(s.get("queue", 0))
	var out := float(s.get("output_kw", 0.0))
	var state := _t("Waiting for the expensive hours")
	if out < -0.5:
		state = _t("Charging with %s") % Fmt.kw(-out)
	elif out > 0.5:
		state = _t("Supplying %s") % Fmt.kw(out)
	elif float(s.get("level", 0.0)) < 0.01:
		state = _t("Empty")
	return {"place": Renewables.BATTERIES.find(place), "title": _t("Data center batteries") if at_dc else _t("Batteries"),
		"units": units, "queue": queue, "level": float(s.get("level", 0.0)), "units_text": _t("%d of %d containers") % [units, slots],
		"level_text": _t("%s of %s") % [kwh(float(s.get("charge_kwh", 0.0))), kwh(units * data.unit_kwh)], "state_text": state, "charging": out < -0.5,
		"can_add": has_pads and units + queue < slots, "affordable": cash >= data.unit_price,
		"add_text": _t("Add a battery · %s") % Fmt.money(data.unit_price) if units + queue < slots else _t("All pads are taken"),
		"lock_text": "" if has_pads else _t("They go on the concrete pads at the solar field."),
		"about": (_t("Each stores %s and delivers %s. They stand by the fence and carry your racks through the expensive evening.") if at_dc
			else _t("Each stores %s and delivers %s. They fill up when power is left over and take over in the evening.")) % [kwh(data.unit_kwh), Fmt.kw(data.unit_kw)],
		"build_text": _t("A truck is on its way, %s to go") % _days((queue - float(s.get("progress", 0.0))) * data.unit_hours) if queue > 0 else "",
		"grid_charge": bool(s.get("grid_charge", true)),
		"grid_text": _t("Only takes what the substation can spare. Your racks come first.") if at_dc else ""}


static func kwh(v: float) -> String:
	return "%s MWh" % ("%.1f" % (v / 1000.0)) if v >= 1000.0 else "%d kWh" % roundi(v)


# --- Karte und Navi -------------------------------------------------------------------------------

## Zustand der Orte für Places.look: Name, ein kurzer Satz und der Farbton der Marke
static func places(sources: SourceRoster) -> Dictionary:
	var s := Renewables.solar(sources)
	var w := Renewables.wind(sources)
	var out := {&"solar": {"name": _t("Sunk Cost Solar"), "note": _t("For sale"), "tone": &"neutral"},
		&"wind": {"name": _t("Hot Air Ridge"), "note": _t("For lease"), "tone": &"neutral"}}
	if s and s.rows > 0:
		var building := s.queue > 0
		out[&"solar"] = {"name": _t("Solar field"), "tone": &"info" if building else &"ok",
			"note": _t("Under construction") if building else (Fmt.kw(s.output_kw) if s.output_kw > 0.5 else _t("No sun"))}
	if w and w.leased.count(true) > 0:
		if w.halted:
			out[&"wind"].merge({"note": _t("Storm stop"), "tone": &"warn"}, true)
		elif not w.waiting().is_empty():
			out[&"wind"].merge({"note": _t("Brake is on"), "tone": &"warn"}, true)
		else:
			out[&"wind"].merge({"note": Fmt.kw(w.output_kw) if w.output_kw > 0.5 else _t("No wind"), "tone": &"ok"}, true)
	return out


# --- Wann trainieren? ------------------------------------------------------------------------------

const HOURS_TEXT := {&"any": "Any time", &"offpeak": "Not in the evening", &"cheap": "When power is cheap"}


## Drei Knöpfe und ein Satz dazu, was die Wahl bringt
static func training_hours(st: Dictionary) -> Dictionary:
	var h: Dictionary = st.get("training_hours", {})
	var mode := StringName(h.get("mode", TrainingHours.ANY))
	var modes: Array = []
	for id: StringName in TrainingHours.MODES:
		var hours := TrainingHours.share(id) * 24.0
		modes.append({"id": id, "name": _t(HOURS_TEXT[id]), "active": id == mode,
			"tooltip": _t("Trains around the clock") if id == TrainingHours.ANY
				else _t("About %d hours a day, at %s on average") % [roundi(hours), PowerView.per_kwh(TrainingHours.mean_price(id))]})
	var note := ""
	if mode == TrainingHours.CHEAP:
		note = _t("Trains at night, or whenever sun and wind cover the bill. The rest of the day the cards idle and wait.")
	elif mode == TrainingHours.OFFPEAK:
		note = _t("Takes a break while the whole valley is cooking dinner.")
	return {"modes": modes, "note": note, "waiting": mode != TrainingHours.ANY and not bool(h.get("open", true))}


## Nächste Uhrzeit, zu der der Tarif das Training wieder erlaubt
static func opens_at(st: Dictionary) -> String:
	var mode := StringName((st.get("training_hours", {}) as Dictionary).get("mode", TrainingHours.ANY))
	var hour := float(st.get("hour", 0.0))
	for i in 97:
		var at := fposmod(ceilf(hour * 4.0) * 0.25 + i * 0.25, 24.0)
		if TrainingHours.allows(mode, at):
			return Fmt.clock(at)
	return ""
