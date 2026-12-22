extends RefCounted
## Compute: Kennzahlen, Aufteilung Inferenz/Training/Forschung/Mining, Blobcoin-Kurs, Rack mit GPU-Kacheln, Strom und Kühlung.

const Sparkline := preload("res://ui/kit/sparkline.gd")
const COLORS := [UiKit.SKY, UiKit.LILAC, UiKit.BUTTER, UiKit.CORAL]


static func data(_os: Control, snap: Dictionary) -> Dictionary:
	var st: Dictionary = snap.stats
	return {
		"compute": AppViews.compute(snap), "status": AppViews.status(snap), "rack": AppViews.rack(snap),
		"turnkey": TurnkeyFloor.BAYS.keys().map(func(site: StringName) -> Dictionary: return TurnkeyView.build(snap, site)),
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
			OsUi.column(0, 18, [_allocation(os, c), _mining(os, c.mining)] + d.turnkey.map(_turnkey.bind(os)) + [_rack(os, d.rack)]),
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
		OsUi.add(s, os.mark(StringName("%s_share" % r.key), UiKit.hbox(12, [dot, name, UiKit.expand(sl), val])))
	for i in sliders.size():
		sliders[i].value_changed.connect(func(v: float) -> void: _rebalance(i, v, sliders, values, bar, float(c.ce)))
		OsUi.hold_while_dragging(os, sliders[i], func() -> void:
			os.run(AppCommands.set_allocation(sliders[0].value / 100.0, sliders[1].value / 100.0,
				sliders[2].value / 100.0, sliders[3].value / 100.0)))
	OsUi.add(s, UiKit.para(Fmt.t("Inference serves your users. Training improves the next model. Research unlocks new ones. Mining turns spare compute into cash."), 13))
	return s


static func _share_text(percent: float, ce_text: String) -> String:
	return "%d%%  ·  %s" % [roundi(percent), ce_text]


static func _segments(shares: Array) -> Array:
	var segs: Array = []
	for i in shares.size():
		segs.append([float(shares[i]), COLORS[i]])
	return segs


## Hält die Summe bei 100 %: die anderen Regler geben im Verhältnis nach.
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


# --- Mining ----------------------------------------------------------------------------

static func _mining(os: Control, m: Dictionary) -> Control:
	var up := float(m.trend) >= 0.0
	var s := OsUi.section("money", Fmt.t("Blobcoin mining"),
		UiKit.pill(m.price_text, &"neutral", "", 13, true))
	var line := Sparkline.new()
	line.values = m.history
	line.color = UiKit.MINT if up else UiKit.CORAL
	OsUi.add(s, UiKit.hbox(14, [UiKit.expand(line), _figure(Fmt.t("Last 24 h"), m.trend_text), _figure(Fmt.t("Coins"), m.income_text),
		_figure(Fmt.t("Power"), m.power_text), _figure(Fmt.t("Left over"), m.net_text)]))
	var button: Button = null
	if m.action != MiningView.NONE:
		var a: Dictionary = m.alloc
		button = UiKit.button(m.action_text, &"primary" if m.action == MiningView.GIVE_BACK else &"secondary", "", 40, func() -> void:
			os.run(AppCommands.set_allocation(a[&"inference"], a[&"training"], a[&"research"], a[&"mining"])))
	OsUi.add(s, UiKit.hbox(12, [UiKit.expand(UiKit.para(m.note, 14, UiKit.INK if m.level != AppViews.OK else UiKit.SOFT)), button]))
	return s


static func _figure(caption: String, value: String) -> Control:
	return UiKit.vbox(2, [UiKit.caps(caption), UiKit.mono(value, 16)])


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


## Komplett-Racks eines Standorts: je Rack eine Zeile mit Leistung, Zustand und nächstem Handgriff.
## Im Rechenzentrum ein Lageplan, dazu nur die Zeilen, bei denen etwas zu tun ist.
static func _turnkey(r: Dictionary, os: Control) -> Control:
	if not r.show:
		return null
	var s := OsUi.section("turnkey-rack", r.title, UiKit.pill(r.ce_text, &"info", "", 13, true))
	if not r.plan.is_empty():
		OsUi.add(s, OsUi.grid(12, 6, r.plan.map(_bay)))
	for it: Dictionary in r.rows:
		OsUi.add(s, UiKit.vbox(5, [
			UiKit.spread([UiKit.icon("turnkey-rack", 22), UiKit.label(it.name, 16, UiKit.INK, &"bold"), UiKit.tag(it.spot_text)],
				[UiKit.mono(it.ce_text, 13), UiKit.tag(it.state_text, UiKit.level_tone(it.level))], 10),
			UiKit.bar(float(it.ratio), UiKit.level_color(it.level), 10),
			UiKit.para(it.hint, 13) if it.hint != "" else null]))
	if r.used == 0:
		OsUi.add(s, UiKit.para(r.empty_text, 14))
	OsUi.add(s, UiKit.spread([UiKit.label(r.free_text, 14, UiKit.SOFT)],
		[UiKit.gate(UiKit.button(Fmt.t("Buy a turnkey rack"), &"secondary", "app-shop", 40, _go_shopping.bind(os, &"turnkey")),
			r.can_buy, r.full_text)]))
	return s


## Ein Stellplatz im Lageplan: Farbe nach Zustand, leere Plätze blass.
static func _bay(b: Dictionary) -> Control:
	var tile := UiKit.card(UiKit.TONES[UiKit.level_tone(b.level)][0] if b.used else UiKit.CREAM, 8, 2, 4)
	tile.tooltip_text = b.tip
	return UiKit.expand(UiKit.put(tile, UiKit.mono(str(b.nr), 13, UiKit.INK if b.used else UiKit.SOFT)))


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
