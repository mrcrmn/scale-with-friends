extends RefCounted
## Compute: Kennzahlen, Aufteilung Inferenz/Training/Forschung, Rack mit GPU-Kacheln, Strom und Kühlung.

const COLORS := [UiKit.SKY, UiKit.LILAC, UiKit.BUTTER]


static func data(_os: Control, snap: Dictionary) -> Dictionary:
	var st: Dictionary = snap.stats
	return {
		"compute": AppViews.compute(snap), "status": AppViews.status(snap), "rack": AppViews.rack(snap),
		"cost_text": Fmt.money(float(st.get("power_kw", 0.0)) * float(st.get("price_kwh", 0.0))) + Fmt.t("/h"),
	}


static func build(os: Control, d: Dictionary) -> Control:
	var c: Dictionary = d.compute
	var s: Dictionary = d.status
	return UiKit.vbox(18, [
		OsUi.grid(5, 14, [
			_stat("compute", UiKit.SKY_BG, Fmt.t("Compute"), c.ce_text, c.nominal_text),
			_stat("temperature", UiKit.TONES[UiKit.level_tone(s.temp_level)][0], Fmt.t("Garage"), s.temp_text, s.outside_text),
			_stat("power", UiKit.BUTTER_BG, Fmt.t("Power"), s.power_text, s.pue_text),
			_stat("power-price", UiKit.CORAL_BG, Fmt.t("Price"), s.price_text, Fmt.t("Spot market")),
			_stat("money", UiKit.MINT_BG, Fmt.t("Burning"), d.cost_text, c.gpus_text)]),
		UiKit.callout(UiKit.level_icon(c.level), "", c.note, UiKit.level_tone(c.level)) if c.note != "" else null,
		UiKit.hbox(18, [
			OsUi.column(0, 18, [_allocation(os, c), _rack(os, d.rack)]),
			OsUi.column(400, 18, [_power(s, d.rack)])])])


static func _stat(icon_name: String, bg: Color, caption: String, value: String, sub: String) -> Control:
	return UiKit.stat(icon_name, bg, caption, value, UiKit.caps(sub), 22)


# --- Aufteilung ------------------------------------------------------------------

static func _allocation(os: Control, c: Dictionary) -> Control:
	var bar := UiKit.bar(1.0, UiKit.SKY, 22)
	bar.segments = _segments(c.rows.map(func(r: Dictionary) -> float: return float(r.share)))
	var s := OsUi.section("compute", Fmt.t("Allocation"), UiKit.pill(c.ce_text, &"info", "", 13, true), [bar])
	var sliders: Array[HSlider] = []
	var values: Array[Label] = []
	for i in c.rows.size():
		var r: Dictionary = c.rows[i]
		var dot := ColorRect.new()
		dot.color = COLORS[i]
		dot.custom_minimum_size = Vector2(14, 14)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var name := UiKit.label(r.label, 16, UiKit.INK, &"bold")
		name.custom_minimum_size.x = 110
		var sl := UiKit.slider(float(r.share) * 100.0, 0.0, 100.0, 1.0, COLORS[i])
		var val := OsUi.right(UiKit.mono(_share_text(float(r.share) * 100.0, r.ce_text), 14))
		val.custom_minimum_size.x = 140
		sliders.append(sl)
		values.append(val)
		OsUi.add(s, UiKit.hbox(12, [dot, name, UiKit.expand(sl), val]))
	for i in sliders.size():
		sliders[i].value_changed.connect(func(v: float) -> void: _rebalance(i, v, sliders, values, bar, float(c.ce)))
		OsUi.hold_while_dragging(os, sliders[i], func() -> void:
			os.run(AppCommands.set_allocation(sliders[0].value / 100.0, sliders[1].value / 100.0, sliders[2].value / 100.0)))
	OsUi.add(s, UiKit.para(Fmt.t("Inference serves your users. Training improves the next model. Research unlocks new ones."), 13))
	return s


static func _share_text(percent: float, ce_text: String) -> String:
	return "%d%%  ·  %s" % [roundi(percent), ce_text]


static func _segments(shares: Array) -> Array:
	var segs: Array = []
	for i in shares.size():
		segs.append([float(shares[i]), COLORS[i]])
	return segs


## Hält die Summe bei 100 %: die anderen beiden Regler geben im Verhältnis nach.
static func _rebalance(idx: int, v: float, sliders: Array[HSlider], values: Array[Label], bar: UiKit.Bar, ce: float) -> void:
	var rest := 100.0 - v
	var others := sliders.filter(func(sl: HSlider) -> bool: return sl != sliders[idx])
	var other_sum := 0.0
	for sl: HSlider in others:
		other_sum += sl.value
	for sl: HSlider in others:
		sl.set_value_no_signal(roundf(rest / others.size() if other_sum <= 0.001 else sl.value / other_sum * rest))
	var shares: Array = []
	for j in sliders.size():
		var share := sliders[j].value / 100.0
		shares.append(share)
		values[j].text = _share_text(sliders[j].value, Fmt.t("%s CE") % (Fmt.count(ce * share) if ce * share >= 10.0 else "%.1f" % (ce * share)))
	bar.segments = _segments(shares)
	bar.queue_redraw()


# --- Rack ------------------------------------------------------------------------------

static func _rack(os: Control, r: Dictionary) -> Control:
	var s := OsUi.section("server", Fmt.t("Rack"))
	if r.servers.is_empty():
		OsUi.add(s, OsUi.empty("server", r.empty_text,
			UiKit.button(Fmt.t("Buy a server"), &"primary", "app-shop", 40, _go_shopping.bind(os, &"server"))))
		return s
	if int(r.failed) > 0:
		OsUi.add(s, UiKit.callout("gpu-failed", "", r.failed_text, &"alarm"))
	for sv: Dictionary in r.servers:
		OsUi.add(s, UiKit.spread([UiKit.icon("server", 22), UiKit.label(sv.label, 16, UiKit.INK, &"bold"),
			UiKit.tag(sv.circuit_text, &"neutral", "power")], [UiKit.tag(sv.state_text, UiKit.level_tone(sv.level))], 10))
		var tiles := OsUi.grid(4, 10, sv.gpus.map(_gpu))
		for i in int(sv.free):
			tiles.add_child(UiKit.expand(UiKit.put(UiKit.dashed(10),
				UiKit.button(Fmt.t("Buy GPU"), &"ghost", "gpu", 36, _go_shopping.bind(os, &"gpu")))))
		OsUi.add(s, tiles)
	return s


static func _gpu(g: Dictionary) -> Control:
	return UiKit.expand(UiKit.put(UiKit.card(UiKit.TONES[UiKit.level_tone(g.level)][0], 14, 2, 10), UiKit.vbox(4, [
		UiKit.spread([UiKit.icon("gpu-failed" if g.level == AppViews.ALERT else "gpu", 26)], [UiKit.mono(g.title, 14)], 6),
		UiKit.para(g.text, 13, UiKit.INK)])))


## Öffnet den Shop mit einer Kategorie.
static func _go_shopping(os: Control, filter: StringName) -> void:
	os.state["shop_filter"] = filter
	os.open(&"shop")


# --- Strom und Kühlung ----------------------------------------------------------------

static func _power(s: Dictionary, r: Dictionary) -> Control:
	var p := OsUi.section("breaker-box", Fmt.t("Power and cooling"))
	if s.throttle_text != "":
		OsUi.add(p, UiKit.callout("overheat", "", s.throttle_text, &"alarm"))
	for c: Dictionary in s.circuits:
		OsUi.add(p, UiKit.vbox(4, [
			UiKit.spread([UiKit.label(c.label, 15, UiKit.INK, &"bold")], [
				UiKit.tag(Fmt.t("Breaker tripped"), &"alarm", "breaker-tripped") if c.tripped else null,
				UiKit.mono(c.load_text, 13)]),
			UiKit.bar(minf(float(c.ratio), 1.0), UiKit.level_color(c.level), 12)]))
	if s.breaker_note != "":
		OsUi.add(p, UiKit.callout("breaker-tripped", "", s.breaker_note, &"alarm"))
	for c in UiKit.event_callouts(s.events):
		OsUi.add(p, c)
	OsUi.add(p, UiKit.rule())
	OsUi.add(p, UiKit.caps(Fmt.t("Cooling")))
	var tags: Array = r.devices.map(func(dv: Dictionary) -> Control:
		return UiKit.tag("%s · %s" % [dv.label, dv.state_text], &"ok" if dv.on else &"neutral", OsUi.kind_icon(dv.kind)))
	OsUi.add(p, UiKit.flow(8, tags + [UiKit.tag(s.door_text, &"info" if r.door_open else &"neutral", "temperature")]))
	if r.devices.is_empty():
		OsUi.add(p, UiKit.para(Fmt.t("No fans yet. A cheap fan buys you a few degrees."), 13))
	return p
