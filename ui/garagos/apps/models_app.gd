extends RefCounted
## Models & Pricing: Training mit Checkpoints und Release, Markt, Preise mit Live-Marge.


static func data(os: Control, snap: Dictionary) -> Dictionary:
	return {"training": AppViews.training(snap), "pricing": AppViews.pricing(snap), "market": AppViews.market(snap)}


static func build(os: Control, d: Dictionary) -> Control:
	var root := UiKit.hbox(18)
	var left := OsUi.column(0, 18)
	var right := OsUi.column(420, 18)
	root.add_child(left)
	root.add_child(right)
	left.add_child(_training(os, d.training))
	left.add_child(_market(d.market))
	right.add_child(_pricing(os, d.pricing, d.market))
	return root


# --- Training -------------------------------------------------------------------

static func _training(os: Control, t: Dictionary) -> Control:
	var s := OsUi.section("app-models", Fmt.t("Training"),
		UiKit.tag(Fmt.t("Running") if t.get("running", false) else Fmt.t("Idle"), &"info" if t.get("running", false) else &"neutral"))
	if t.active:
		OsUi.add(s, UiKit.title(t.name, 22))
		var nums := OsUi.grid(4, 10)
		var next := ""
		var best := 0.0
		for cp: Dictionary in t.checkpoints:
			if cp.reached:
				best = maxf(best, float(cp.quality))
			elif next == "":
				next = "%d%% · Q%d" % [int(cp.percent), roundi(float(cp.quality))]
		nums.add_child(OsUi.figure(Fmt.t("Progress"), t.percent_text))
		nums.add_child(OsUi.figure(Fmt.t("ETA"), t.eta_text, 16))
		nums.add_child(OsUi.figure(Fmt.t("Quality"), "Q%d" % roundi(best) if best > 0.0 else "—"))
		nums.add_child(OsUi.figure(Fmt.t("Next checkpoint"), next if next != "" else Fmt.t("All done"), 16))
		OsUi.add(s, nums)
		OsUi.add(s, UiKit.bar(float(t.fraction), UiKit.LILAC, 20, [0.25, 0.5, 0.75, 1.0]))
		var saved := UiKit.hbox(8)
		saved.add_child(UiKit.icon("save", 18))
		saved.add_child(UiKit.label(t.saved_text, 13, UiKit.SOFT, &"bold"))
		saved.add_child(UiKit.hspace())
		saved.add_child(_save_modes(os, t.save_modes))
		OsUi.add(s, saved)
		var cps := UiKit.hbox(8)
		for cp: Dictionary in t.checkpoints:
			cps.add_child(UiKit.tag("%d%% · Q%d" % [int(cp.percent), roundi(float(cp.quality))],
				&"ok" if cp.reached else &"neutral", "checkpoint" if cp.reached else ""))
		OsUi.add(s, cps)
		OsUi.add(s, _evaluation(os, t))
		if t.can_release:
			var b := UiKit.button(Fmt.t("Release"), &"ok", "model-released")
			b.tooltip_text = t.release_warning
			b.pressed.connect(func() -> void:
				os.run(AppCommands.release_model(), Fmt.t("Model released. Users incoming.")))
			OsUi.add(s, UiKit.callout("model-released", Fmt.t("Ready to ship"), t.best_text, &"ok", b))
		elif t.release_hint != "":
			OsUi.add(s, UiKit.callout("checkpoint", "", t.release_hint, &"neutral"))
	else:
		OsUi.add(s, UiKit.para(t.empty_text, 15))
		var modes := UiKit.hbox(8)
		modes.add_child(UiKit.caps(Fmt.t("Checkpoints")))
		modes.add_child(UiKit.hspace())
		modes.add_child(_save_modes(os, t.save_modes))
		OsUi.add(s, modes)
	OsUi.add(s, UiKit.caps(Fmt.t("Models")))
	for m: Dictionary in t.models:
		var c := UiKit.card(UiKit.CREAM, 14, 2, 10)
		var h := UiKit.hbox(12)
		h.add_child(UiKit.icon_tile("app-models", UiKit.LILAC_BG, 36, 10))
		var v := UiKit.vbox(0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(UiKit.label(m.name, 16, UiKit.INK, &"bold"))
		v.add_child(UiKit.para("%s · %s" % [m.max_quality_text, m.cost_text], 13))
		if not m.available:
			v.add_child(UiKit.label(m.lock_text, 13, UiKit.SOFT, &"bold"))
		h.add_child(v)
		var b := UiKit.button(Fmt.t("Improve") if int(m.minor) > 0 else Fmt.t("Train"), &"lilac",
			"continue" if m.available else "lock", 36)
		b.disabled = not m.can_start
		b.tooltip_text = m.tooltip
		b.pressed.connect(func() -> void: os.run(AppCommands.start_training(m.id), Fmt.t("Training started: %s") % m.name))
		h.add_child(b)
		c.add_child(h)
		OsUi.add(s, c)
	return s


## Umschalter für den Sicherungsmodus (oft, normal, selten)
static func _save_modes(os: Control, modes: Array) -> Control:
	var h := UiKit.hbox(4)
	for m: Dictionary in modes:
		var b := UiKit.button(m.name, &"lilac" if m.active else &"secondary", "", 32)
		b.tooltip_text = m.tooltip
		var id: StringName = m.id
		b.pressed.connect(func() -> void: os.run(AppCommands.set_save_mode(id)))
		h.add_child(b)
	return h


## Evaluation: Status, Fortschritt und Knopf
static func _evaluation(os: Control, t: Dictionary) -> Control:
	if t.eval_text == "":
		return Control.new()
	var tone := &"ok" if t.evaluated else (&"info" if t.evaluating else &"warn")
	var action: Control = null
	if t.can_evaluate:
		var b := UiKit.button(Fmt.t("Evaluate"), &"butter", "check", 36)
		b.tooltip_text = Fmt.t("Short compute run that finds flaws before release")
		b.pressed.connect(func() -> void: os.run(AppCommands.evaluate_model(), Fmt.t("Evaluation started")))
		action = b
	var icon := "status-ok" if t.evaluated else ("compute" if t.evaluating else "status-warn")
	var c := UiKit.callout(icon, Fmt.t("Evaluation"), t.eval_text, tone, action)
	if not t.evaluating:
		return c
	var v := UiKit.vbox(6)
	v.add_child(c)
	v.add_child(UiKit.bar(float(t.eval_fraction), UiKit.SKY, 10))
	return v


# --- Markt ---------------------------------------------------------------------------

const MARKET_W := [34, 0, 64, 80, 80, 64]

static func _market(m: Dictionary) -> Control:
	var s := OsUi.section("app-news", Fmt.t("Market"), UiKit.tag(Fmt.t("Your share %s") % m.share_text, &"lilac"))
	OsUi.add(s, OsUi.row([UiKit.caps("#"), UiKit.caps(Fmt.t("Provider")), OsUi.right(UiKit.caps(Fmt.t("Score"))),
		OsUi.right(UiKit.caps(Fmt.t("Sub"))), OsUi.right(UiKit.caps(Fmt.t("API /M"))),
		OsUi.right(UiKit.caps(Fmt.t("Share")))], MARKET_W))
	for r: Dictionary in m.rows:
		var who := UiKit.vbox(0, [UiKit.label(r.name, 15, UiKit.INK, &"bold" if r.mine else &"body"),
			UiKit.label(r.model, 12, UiKit.SOFT)])
		OsUi.add(s, OsUi.row([UiKit.mono(r.rank_text, 14), who, OsUi.right(UiKit.mono(r.quality_text, 14)),
			OsUi.right(UiKit.mono(r.sub_text, 14)), OsUi.right(UiKit.mono(r.api_text, 14)),
			OsUi.right(UiKit.mono(r.share_text, 14))], MARKET_W, UiKit.LILAC_BG if r.mine else Color(0, 0, 0, 0)))
	OsUi.add(s, UiKit.caps(m.bench_text))
	for text: String in m.pending:
		OsUi.add(s, UiKit.para(text, 13))
	return s


# --- Preise --------------------------------------------------------------------------

static func _pricing(os: Control, p: Dictionary, m: Dictionary) -> Control:
	var s := OsUi.section("money", Fmt.t("Pricing"), UiKit.tag(p.model_text, &"lilac" if p.released else &"neutral"))
	var margin_tag := UiKit.pill(p.margin_text, UiKit.level_tone(p.margin_level), "", 15, true)
	var head := UiKit.hbox(8)
	head.add_child(UiKit.caps(Fmt.t("Live margin")))
	head.add_child(UiKit.hspace())
	head.add_child(margin_tag)
	OsUi.add(s, head)
	var sub := _price_slider(os, Fmt.t("Subscription"), p.sub_text, m.sub_ref_text, float(p.sub_price), 40.0, 0.5,
		func(v: float) -> String: return Fmt.price(v) + Fmt.t("/month"))
	var api := _price_slider(os, Fmt.t("API"), p.api_text, m.api_ref_text, float(p.api_price), 10.0, 0.1,
		func(v: float) -> String: return Fmt.price(v) + Fmt.t("/M tokens"))
	OsUi.add(s, sub)
	OsUi.add(s, api)
	var sub_sl: HSlider = sub.get_meta(&"slider")
	var api_sl: HSlider = api.get_meta(&"slider")
	for sl: HSlider in [sub_sl, api_sl]:
		sl.drag_ended.connect(func(_c: bool) -> void:
			os.hold = maxi(os.hold - 1, 0)
			Sfx.play("ui_toggle", null, -8.0)
			os.run(AppCommands.set_prices(sub_sl.value, api_sl.value)))
	var free := UiKit.hbox(10)
	var fv := UiKit.vbox(0)
	fv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fv.add_child(UiKit.label(Fmt.t("Free tier"), 16, UiKit.INK, &"bold"))
	fv.add_child(UiKit.para(Fmt.t("More users, more load, fewer paying."), 13))
	free.add_child(fv)
	var tg := UiKit.toggle(p.free_tier)
	tg.toggled.connect(func(on: bool) -> void: os.run(AppCommands.set_free_tier(on)))
	free.add_child(tg)
	OsUi.add(s, free)
	OsUi.add(s, UiKit.rule())
	var g := OsUi.grid(2, 10)
	g.add_child(OsUi.figure(Fmt.t("Users"), p.users_text))
	g.add_child(OsUi.figure(Fmt.t("Subscribers"), p.subscribers_text))
	g.add_child(OsUi.figure(Fmt.t("Developers"), p.devs_text))
	g.add_child(OsUi.figure(Fmt.t("MRR"), p.mrr_text))
	OsUi.add(s, g)
	var svc := UiKit.hbox(8)
	svc.add_child(UiKit.icon("service-level", 20))
	svc.add_child(UiKit.label(Fmt.t("Service level"), 15, UiKit.INK, &"bold"))
	svc.add_child(UiKit.hspace())
	svc.add_child(UiKit.mono(p.service_text, 15))
	OsUi.add(s, svc)
	var fill := UiKit.MINT if p.service >= 0.95 else (UiKit.BUTTER if p.service >= 0.7 else UiKit.ALARM)
	OsUi.add(s, UiKit.bar(float(p.service), fill, 12))
	OsUi.add(s, UiKit.para(p.load_text, 13))
	if p.note != "":
		OsUi.add(s, UiKit.callout(UiKit.level_icon(p.level), "", p.note, UiKit.level_tone(p.level)))
	return s


## Preisregler mit Wertanzeige und Marktreferenz. Der Slider liegt in meta „slider“.
static func _price_slider(os: Control, caption: String, text: String, ref: String, value: float, max_v: float,
		step: float, fmt: Callable) -> Control:
	var v := UiKit.vbox(4)
	var top := UiKit.hbox(8)
	top.add_child(UiKit.label(caption, 16, UiKit.INK, &"bold"))
	top.add_child(UiKit.hspace())
	var val := UiKit.mono(text, 16)
	top.add_child(val)
	v.add_child(top)
	var sl := UiKit.slider(value, 0.0, max_v, step, UiKit.LILAC)
	sl.value_changed.connect(func(x: float) -> void: val.text = fmt.call(x))
	sl.drag_started.connect(func() -> void: os.hold += 1)
	v.add_child(sl)
	v.add_child(UiKit.caps(ref))
	v.set_meta(&"slider", sl)
	return v
