extends RefCounted
## Models & Pricing: Training mit Checkpoints und Release, Benchmarks, Markt, Preise mit Live-Marge.


static func data(_os: Control, snap: Dictionary) -> Dictionary:
	return {"training": AppViews.training(snap), "pricing": AppViews.pricing(snap), "market": AppViews.market(snap),
		"bench": BenchView.build(snap)}


static func build(os: Control, d: Dictionary) -> Control:
	return UiKit.hbox(18, [
		OsUi.column(0, 18, [_training(os, d.training), _benchmarks(d.bench), _market(d.market)]),
		OsUi.column(420, 18, [_pricing(os, d.pricing, d.market)])])


# --- Training -------------------------------------------------------------------

static func _training(os: Control, t: Dictionary) -> Control:
	var s := OsUi.section("app-models", Fmt.t("Training"),
		UiKit.tag(Fmt.t("Running"), &"info") if t.get("running", false) else UiKit.tag(Fmt.t("Idle")))
	if t.active:
		_active_run(os, s, t)
	else:
		OsUi.add(s, UiKit.para(t.empty_text, 15))
		OsUi.add(s, UiKit.spread([UiKit.caps(Fmt.t("Checkpoints"))], [_save_modes(os, t.save_modes)]))
	OsUi.add(s, _hours(os, t.hours))
	OsUi.add(s, UiKit.caps(Fmt.t("Models")))
	for m: Dictionary in t.models:
		OsUi.add(s, _model(os, m))
	return s


## Laufendes Training: Kennzahlen, Balken, Checkpoints, Evaluation und Release
static func _active_run(os: Control, s: PanelContainer, t: Dictionary) -> void:
	var next := ""
	var best := 0.0
	var tags: Array = []
	for cp: Dictionary in t.checkpoints:
		var text := "%d%% · Q%d" % [int(cp.percent), roundi(float(cp.quality))]
		if cp.reached:
			best = maxf(best, float(cp.quality))
		elif next == "":
			next = text
		tags.append(UiKit.tag(text, &"ok", "checkpoint") if cp.reached else UiKit.tag(text))
	OsUi.add(s, UiKit.title(t.name, 22))
	OsUi.add(s, OsUi.grid(4, 10, [
		OsUi.figure(Fmt.t("Progress"), t.percent_text),
		OsUi.figure(Fmt.t("ETA"), t.eta_text, 16),
		OsUi.figure(Fmt.t("Quality"), "Q%d" % roundi(best) if best > 0.0 else "—"),
		OsUi.figure(Fmt.t("Next checkpoint"), next if next != "" else Fmt.t("All done"), 16)]))
	OsUi.add(s, UiKit.bar(float(t.fraction), UiKit.LILAC, 20, [0.25, 0.5, 0.75, 1.0]))
	OsUi.add(s, UiKit.spread([UiKit.icon("save", 18), UiKit.label(t.saved_text, 13, UiKit.SOFT, &"bold")],
		[_save_modes(os, t.save_modes)]))
	OsUi.add(s, UiKit.hbox(8, tags))
	OsUi.add(s, _evaluation(os, t))
	if t.can_release:
		var b := UiKit.button(Fmt.t("Release"), &"ok", "model-released", 44, func() -> void:
			os.run(AppCommands.release_model(), Fmt.t("Model released. Users incoming.")))
		b.tooltip_text = t.release_warning
		os.mark(&"release", b)
		OsUi.add(s, UiKit.callout("model-released", Fmt.t("Ready to ship"), t.best_text, &"ok", b))
	elif t.release_hint != "":
		OsUi.add(s, UiKit.callout("checkpoint", "", t.release_hint, &"neutral"))


## Zeile einer Modellgeneration mit Knopf zum Trainieren der nächsten Version
static func _model(os: Control, m: Dictionary) -> Control:
	var b := UiKit.button(Fmt.t("Improve") if int(m.minor) > 0 else Fmt.t("Train"), &"lilac",
		"continue" if m.available else "lock", 36,
		func() -> void: os.run(AppCommands.start_training(m.id), Fmt.t("Training started: %s") % m.name))
	b.disabled = not m.can_start
	if m.can_start and not os.has_mark(&"train"):
		os.mark(&"train", b)   # das erste Modell, das sich trainieren lässt
	b.tooltip_text = m.tooltip
	return UiKit.put(UiKit.card(UiKit.CREAM, 14, 2, 10), UiKit.hbox(12, [
		UiKit.icon_tile("app-models", UiKit.LILAC_BG, 36, 10),
		UiKit.expand(UiKit.vbox(0, [
			UiKit.label(m.name, 16, UiKit.INK, &"bold"),
			UiKit.para("%s · %s" % [m.max_quality_text, m.cost_text], 13),
			UiKit.label(m.lock_text, 13, UiKit.SOFT, &"bold") if not m.available else null])),
		b]))


## Wann trainiert wird: immer, nicht am Abend, nur mit billigem Strom
static func _hours(os: Control, h: Dictionary) -> Control:
	var buttons := UiKit.hbox(4)
	for m: Dictionary in h.modes:
		var b := UiKit.button(m.name, &"lilac" if m.active else &"secondary", "", 32,
			func() -> void: os.run(AppCommands.set_training_hours(m.id)))
		b.tooltip_text = m.tooltip
		buttons.add_child(b)
	return UiKit.vbox(4, [UiKit.spread([UiKit.caps(Fmt.t("Train"))], [buttons]), UiKit.para(h.note, 13) if h.note != "" else null])


## Umschalter für den Sicherungsmodus (oft, normal, selten)
static func _save_modes(os: Control, modes: Array) -> Control:
	var h := UiKit.hbox(4)
	for m: Dictionary in modes:
		var b := UiKit.button(m.name, &"lilac" if m.active else &"secondary", "", 32,
			func() -> void: os.run(AppCommands.set_save_mode(m.id)))
		b.tooltip_text = m.tooltip
		h.add_child(b)
	return h


## Evaluation: Status, Fortschritt und Knopf
static func _evaluation(os: Control, t: Dictionary) -> Control:
	if t.eval_text == "":
		return Control.new()
	var action: Button = null
	if t.can_evaluate:
		action = UiKit.button(Fmt.t("Evaluate"), &"butter", "check", 36,
			func() -> void: os.run(AppCommands.evaluate_model(), Fmt.t("Evaluation started")))
		action.tooltip_text = Fmt.t("Short compute run that finds flaws before release")
	var look := ["status-ok", &"ok"] if t.evaluated else (["compute", &"info"] if t.evaluating else ["status-warn", &"warn"])
	var c := UiKit.callout(look[0], Fmt.t("Evaluation"), t.eval_text, look[1], action)
	return UiKit.vbox(6, [c, UiKit.bar(float(t.eval_fraction), UiKit.SKY, 10)]) if t.evaluating else c


# --- Benchmarks ------------------------------------------------------------------------

const BENCH_W := [0, 150, 58, 52]

## Je Benchmark: eigene Punkte, Rang und der stärkste Konkurrent als Marke im Balken
static func _benchmarks(b: Dictionary) -> Control:
	var s := OsUi.section("crown", Fmt.t("Benchmarks"), UiKit.tag(b.leads_text, &"ok" if b.leads > 0 else &"neutral"))
	OsUi.add(s, UiKit.callout("crown" if b.leads > 0 else "status-info", "", b.bonus_text, &"ok" if b.leads > 0 else &"neutral"))
	if b.next_text != "":
		OsUi.add(s, UiKit.para(b.next_text, 13, UiKit.SOFT, &"bold"))
	for r: Dictionary in b.rows:
		# Solange nichts live ist, zeigt der Balken blass das Modell aus dem Training
		var bar := UiKit.row_bar(float(r.score if b.live else r.next) / 100.0,
			(UiKit.BUTTER if r.lead else UiKit.LILAC) if b.live else UiKit.LILAC_BG, 12)
		bar.marks = [float(r.best) / 100.0]
		var score := UiKit.vbox(0, [OsUi.right(UiKit.mono(r.score_text, 14)),
			OsUi.right(UiKit.label(r.next_text, 12, UiKit.GREEN if r.next_lead else UiKit.SOFT, &"bold")) if r.next_text != "" else null])
		var line := OsUi.row([
			UiKit.vbox(0, [UiKit.label(r.name, 15, UiKit.INK, &"bold"), UiKit.para(r.desc, 12)]),
			UiKit.vbox(2, [bar, UiKit.label(r.best_text, 12, UiKit.SOFT)]), score,
			UiKit.vbox(0, [UiKit.hbox(3, [UiKit.icon("crown", 16) if r.lead else null, UiKit.mono(r.rank_text, 14)])])],
			BENCH_W, UiKit.BUTTER_BG if r.lead else Color(0, 0, 0, 0))
		line.tooltip_text = r.tooltip
		OsUi.add(s, line)
	return s


# --- Markt ---------------------------------------------------------------------------

const MARKET_W := [34, 0, 64, 80, 80, 64]

static func _market(m: Dictionary) -> Control:
	var s := OsUi.section("app-news", Fmt.t("Market"), UiKit.tag(Fmt.t("Your share %s") % m.share_text, &"lilac"))
	OsUi.add(s, OsUi.row([UiKit.caps("#"), UiKit.caps(Fmt.t("Provider"))]
		+ _right_cells([Fmt.t("Score"), Fmt.t("Sub"), Fmt.t("API /M"), Fmt.t("Share")], UiKit.caps), MARKET_W))
	for r: Dictionary in m.rows:
		var who := UiKit.vbox(0, [UiKit.label(r.name, 15, UiKit.INK, &"bold" if r.mine else &"body"),
			UiKit.label(r.model, 12, UiKit.SOFT)])
		OsUi.add(s, OsUi.row([UiKit.mono(r.rank_text, 14), who]
			+ _right_cells([r.quality_text, r.sub_text, r.api_text, r.share_text], UiKit.mono.bind(14)),
			MARKET_W, UiKit.LILAC_BG if r.mine else Color(0, 0, 0, 0)))
	OsUi.add(s, UiKit.caps(m.bench_text))
	for text: String in m.pending:
		OsUi.add(s, UiKit.para(text, 13))
	return s


static func _right_cells(texts: Array, make: Callable) -> Array:
	return texts.map(func(text: String) -> Label: return OsUi.right(make.call(text)))


# --- Preise --------------------------------------------------------------------------

static func _pricing(os: Control, p: Dictionary, m: Dictionary) -> Control:
	var sub := UiKit.slider(float(p.sub_price), 0.0, 40.0, 0.5, UiKit.LILAC)
	var api := UiKit.slider(float(p.api_price), 0.0, 10.0, 0.1, UiKit.LILAC)
	for sl: HSlider in [sub, api]:
		OsUi.hold_while_dragging(os, sl, func() -> void: os.run(AppCommands.set_prices(sub.value, api.value)))
	var free_tier := UiKit.toggle(p.free_tier)
	free_tier.toggled.connect(func(on: bool) -> void: os.run(AppCommands.set_free_tier(on)))
	var s := OsUi.section("money", Fmt.t("Pricing"), UiKit.tag(p.model_text, &"lilac" if p.released else &"neutral"), [
		UiKit.spread([UiKit.caps(Fmt.t("Live margin"))], [UiKit.pill(p.margin_text, UiKit.level_tone(p.margin_level), "", 15, true)]),
		_price(Fmt.t("Subscription"), p.sub_text, m.sub_ref_text, sub, Fmt.t("/month")),
		_price(Fmt.t("API"), p.api_text, m.api_ref_text, api, Fmt.t("/M tokens")),
		UiKit.hbox(10, [
			UiKit.expand(UiKit.vbox(0, [UiKit.label(Fmt.t("Free tier"), 16, UiKit.INK, &"bold"),
				UiKit.para(Fmt.t("More users, more load, fewer paying."), 13)])),
			free_tier]),
		UiKit.rule(),
		OsUi.grid(2, 10, [
			OsUi.figure(Fmt.t("Users"), p.users_text), OsUi.figure(Fmt.t("Subscribers"), p.subscribers_text),
			OsUi.figure(Fmt.t("Developers"), p.devs_text), OsUi.figure(Fmt.t("MRR"), p.mrr_text)]),
		UiKit.spread([UiKit.icon("service-level", 20), UiKit.label(Fmt.t("Service level"), 15, UiKit.INK, &"bold")],
			[UiKit.mono(p.service_text, 15)]),
		UiKit.bar(float(p.service), UiKit.traffic(p.service, 0.95, 0.7), 12),
		UiKit.para(p.load_text, 13)])
	if p.premium_text != "":
		OsUi.add(s, UiKit.callout("crown", "", p.premium_text, &"ok"))
	if p.note != "":
		OsUi.add(s, UiKit.callout(UiKit.level_icon(p.level), "", p.note, UiKit.level_tone(p.level)))
	return s


## Preisregler mit Wertanzeige, die beim Ziehen mitläuft, und Marktreferenz darunter
static func _price(caption: String, text: String, ref: String, sl: HSlider, unit: String) -> Control:
	var val := UiKit.mono(text, 16)
	sl.value_changed.connect(func(x: float) -> void: val.text = Fmt.price(x) + unit)
	return UiKit.vbox(4, [UiKit.spread([UiKit.label(caption, 16, UiKit.INK, &"bold")], [val]), sl, UiKit.caps(ref)])
