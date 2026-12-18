extends RefCounted
## Compute: Kennzahlen, Aufteilung Inferenz/Training/Forschung, Rack mit GPU-Kacheln, Strom und Kühlung.

const KEYS := [&"inference", &"training", &"research"]
const COLORS := [UiKit.SKY, UiKit.LILAC, UiKit.BUTTER]


static func data(os: Control, snap: Dictionary) -> Dictionary:
	var st: Dictionary = snap.stats
	return {
		"compute": AppViews.compute(snap), "status": AppViews.status(snap), "rack": AppViews.rack(snap),
		"cost_text": Fmt.money(float(st.get("power_kw", 0.0)) * float(st.get("price_kwh", 0.0))) + Fmt.t("/h"),
	}


static func build(os: Control, d: Dictionary) -> Control:
	var root := UiKit.vbox(18)
	var c: Dictionary = d.compute
	var s: Dictionary = d.status
	var stats := OsUi.grid(5)
	stats.add_child(UiKit.stat("compute", UiKit.SKY_BG, Fmt.t("Compute"), c.ce_text, UiKit.caps(c.nominal_text), 22))
	stats.add_child(UiKit.stat("temperature", UiKit.TONES[UiKit.level_tone(s.temp_level)][0], Fmt.t("Garage"), s.temp_text, UiKit.caps(s.outside_text), 22))
	stats.add_child(UiKit.stat("power", UiKit.BUTTER_BG, Fmt.t("Power"), s.power_text, UiKit.caps(s.pue_text), 22))
	stats.add_child(UiKit.stat("power-price", UiKit.CORAL_BG, Fmt.t("Price"), s.price_text, UiKit.caps(Fmt.t("Spot market")), 22))
	stats.add_child(UiKit.stat("money", UiKit.MINT_BG, Fmt.t("Burning"), d.cost_text, UiKit.caps(c.gpus_text), 22))
	root.add_child(stats)
	if c.note != "":
		root.add_child(UiKit.callout(UiKit.level_icon(c.level), "", c.note, UiKit.level_tone(c.level)))
	var h := UiKit.hbox(18)
	var left := OsUi.column(0, 18)
	var right := OsUi.column(400, 18)
	h.add_child(left)
	h.add_child(right)
	root.add_child(h)
	left.add_child(_allocation(os, c))
	left.add_child(_rack(os, d.rack))
	right.add_child(_power(os, s, d.rack))
	return root


# --- Aufteilung ------------------------------------------------------------------

static func _allocation(os: Control, c: Dictionary) -> Control:
	var s := OsUi.section("compute", Fmt.t("Allocation"), UiKit.pill(c.ce_text, &"info", "", 13, true))
	var bar := UiKit.bar(1.0, UiKit.SKY, 22)
	var shares: Array = []
	for r: Dictionary in c.rows:
		shares.append(float(r.share))
	bar.segments = _segments(shares)
	OsUi.add(s, bar)
	var sliders: Array[HSlider] = []
	var values: Array[Label] = []
	for i in c.rows.size():
		var r: Dictionary = c.rows[i]
		var row := UiKit.hbox(12)
		var dot := ColorRect.new()
		dot.color = COLORS[i]
		dot.custom_minimum_size = Vector2(14, 14)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(dot)
		var name := UiKit.label(r.label, 16, UiKit.INK, &"bold")
		name.custom_minimum_size.x = 110
		row.add_child(name)
		var sl := UiKit.slider(float(r.share) * 100.0, 0.0, 100.0, 1.0, COLORS[i])
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(sl)
		var val := UiKit.mono("%d%%  ·  %s" % [roundi(float(r.share) * 100.0), r.ce_text], 14)
		val.custom_minimum_size.x = 140
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(val)
		sliders.append(sl)
		values.append(val)
		OsUi.add(s, row)
	var ce := float(c.ce)
	for i in sliders.size():
		var sl := sliders[i]
		sl.value_changed.connect(func(v: float) -> void: _rebalance(i, v, sliders, values, bar, ce))
		sl.drag_started.connect(func() -> void: os.hold += 1)
		sl.drag_ended.connect(func(_changed: bool) -> void:
			os.hold = maxi(os.hold - 1, 0)
			Sfx.play("ui_toggle", null, -8.0)
			os.run(AppCommands.set_allocation(sliders[0].value / 100.0, sliders[1].value / 100.0, sliders[2].value / 100.0)))
	OsUi.add(s, UiKit.para(Fmt.t("Inference serves your users. Training improves the next model. Research unlocks new ones."), 13))
	return s


static func _segments(shares: Array) -> Array:
	var segs: Array = []
	for i in shares.size():
		segs.append([float(shares[i]), COLORS[i]])
	return segs


## Hält die Summe bei 100 %: die anderen beiden Regler geben im Verhältnis nach.
static func _rebalance(idx: int, v: float, sliders: Array[HSlider], values: Array[Label], bar: UiKit.Bar, ce: float) -> void:
	var rest := 100.0 - v
	var others: Array[int] = []
	var other_sum := 0.0
	for j in sliders.size():
		if j != idx:
			others.append(j)
			other_sum += sliders[j].value
	for j in others:
		var nv := rest / others.size() if other_sum <= 0.001 else sliders[j].value / other_sum * rest
		sliders[j].set_value_no_signal(roundf(nv))
	var shares: Array = []
	for j in sliders.size():
		var sh := sliders[j].value / 100.0
		shares.append(sh)
		values[j].text = "%d%%  ·  %s" % [roundi(sliders[j].value), Fmt.t("%s CE") % Fmt.count(ce * sh) if ce * sh >= 10.0 else Fmt.t("%s CE") % ("%.1f" % (ce * sh))]
	bar.segments = _segments(shares)
	bar.queue_redraw()


# --- Rack ------------------------------------------------------------------------------

static func _rack(os: Control, r: Dictionary) -> Control:
	var s := OsUi.section("server", Fmt.t("Rack"))
	if r.servers.is_empty():
		var b := UiKit.button(Fmt.t("Buy a server"), &"primary", "app-shop", 40)
		b.pressed.connect(func() -> void:
			os.state["shop_filter"] = &"server"
			os.open(&"shop"))
		OsUi.add(s, OsUi.empty("server", r.empty_text, b))
		return s
	if int(r.failed) > 0:
		OsUi.add(s, UiKit.callout("gpu-failed", "", r.failed_text, &"alarm"))
	for sv: Dictionary in r.servers:
		var head := UiKit.hbox(10)
		head.add_child(UiKit.icon("server", 22))
		head.add_child(UiKit.label(sv.label, 16, UiKit.INK, &"bold"))
		head.add_child(UiKit.tag(sv.circuit_text, &"neutral", "power"))
		head.add_child(UiKit.hspace())
		head.add_child(UiKit.tag(sv.state_text, UiKit.level_tone(sv.level)))
		OsUi.add(s, head)
		var tiles := OsUi.grid(4, 10)
		for g: Dictionary in sv.gpus:
			var tone := UiKit.level_tone(g.level)
			var c := UiKit.card(UiKit.TONES[tone][0], 14, 2, 10)
			var v := UiKit.vbox(4)
			var top := UiKit.hbox(6)
			top.add_child(UiKit.icon("gpu-failed" if g.level == AppViews.ALERT else "gpu", 26))
			top.add_child(UiKit.hspace())
			top.add_child(UiKit.mono(g.title, 14))
			v.add_child(top)
			v.add_child(UiKit.para(g.text, 13, UiKit.INK))
			c.add_child(v)
			c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tiles.add_child(c)
		for i in int(sv.free):
			var d := UiKit.dashed(10)
			d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var b := UiKit.button(Fmt.t("Buy GPU"), &"ghost", "gpu", 36)
			b.pressed.connect(func() -> void:
				os.state["shop_filter"] = &"gpu"
				os.open(&"shop"))
			d.add_child(b)
			tiles.add_child(d)
		OsUi.add(s, tiles)
	return s


# --- Strom und Kühlung ----------------------------------------------------------------

static func _power(os: Control, s: Dictionary, r: Dictionary) -> Control:
	var p := OsUi.section("breaker-box", Fmt.t("Power and cooling"))
	if s.throttle_text != "":
		OsUi.add(p, UiKit.callout("overheat", "", s.throttle_text, &"alarm"))
	for c: Dictionary in s.circuits:
		var row := UiKit.vbox(4)
		var top := UiKit.hbox(8)
		top.add_child(UiKit.label(c.label, 15, UiKit.INK, &"bold"))
		top.add_child(UiKit.hspace())
		if c.tripped:
			top.add_child(UiKit.tag(Fmt.t("Breaker tripped"), &"alarm", "breaker-tripped"))
		top.add_child(UiKit.mono(c.load_text, 13))
		row.add_child(top)
		var fill := UiKit.ALARM if c.level == AppViews.ALERT else (UiKit.BUTTER if c.level == AppViews.WARN else UiKit.MINT)
		row.add_child(UiKit.bar(minf(float(c.ratio), 1.0), fill, 12))
		OsUi.add(p, row)
	if s.breaker_note != "":
		OsUi.add(p, UiKit.callout("breaker-tripped", "", s.breaker_note, &"alarm"))
	for c in UiKit.event_callouts(s.events):
		OsUi.add(p, c)
	OsUi.add(p, UiKit.rule())
	OsUi.add(p, UiKit.caps(Fmt.t("Cooling")))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	for dv: Dictionary in r.devices:
		flow.add_child(UiKit.tag("%s · %s" % [dv.label, dv.state_text], &"ok" if dv.on else &"neutral",
			"air-conditioner" if dv.kind == &"ac" else "fan"))
	flow.add_child(UiKit.tag(s.door_text, &"info" if r.door_open else &"neutral", "temperature"))
	OsUi.add(p, flow)
	if r.devices.is_empty():
		OsUi.add(p, UiKit.para(Fmt.t("No fans yet. A cheap fan buys you a few degrees."), 13))
	return p
