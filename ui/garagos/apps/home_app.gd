extends RefCounted
## GaragOS-Startseite: nächster Schritt, Firmenkarte, letzte Meldungen.

const LEVEL_TONE := {&"good": &"ok", &"info": &"info", &"warn": &"warn", &"alert": &"alarm"}


static func data(os: Control, snap: Dictionary) -> Dictionary:
	var feed: Array = Game.feed.view(snap.stats) if Game.feed else []
	return {
		"next": AppViews.next_step(snap), "home": AppViews.home(snap), "seed": AppViews.seed_round(snap),
		"pricing": AppViews.pricing(snap), "compute": AppViews.compute(snap),
		"feed": feed.slice(0, 6), "events": AppViews.events(snap),
	}


static func build(os: Control, d: Dictionary) -> Control:
	var root := UiKit.hbox(18)
	var left := OsUi.column(0, 18)
	var right := OsUi.column(380, 18)
	root.add_child(left)
	root.add_child(right)
	left.add_child(_next_card(os, d.next))
	if not (d.events as Array).is_empty():
		var s := OsUi.section("status-warn", Fmt.t("Right now"))
		for c in UiKit.event_callouts(d.events):
			OsUi.add(s, c)
		left.add_child(s)
	left.add_child(_company(os, d))
	right.add_child(_notifications(os, d.feed))
	return root


static func _next_card(os: Control, n: Dictionary) -> Control:
	var p := UiKit.panel(UiKit.LILAC_BG, 18, 6, 20)
	var v := UiKit.vbox(10)
	p.add_child(v)
	var head := UiKit.hbox(10)
	head.add_child(UiKit.icon("goal", 26))
	head.add_child(UiKit.caps(Fmt.t("Next step · %d of %d") % [int(n.step), int(n.total)], UiKit.INK, 13))
	head.add_child(UiKit.hspace())
	v.add_child(head)
	v.add_child(UiKit.title(n.title, 28))
	var body := UiKit.para(n.body, 16, UiKit.INK)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(body)
	var bar := UiKit.bar(float(n.step - (0 if n.done else 1)) / maxf(float(n.total), 1.0), UiKit.LILAC, 14)
	v.add_child(bar)
	var app: StringName = n.app
	if app != &"" and not n.done:
		var info: Array = os.call("_info", app)
		var b := UiKit.button(Fmt.t("Open %s") % Fmt.t(info[2]), &"primary", info[1])
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.pressed.connect(func() -> void: os.open(app))
		v.add_child(b)
	return p


static func _company(os: Control, d: Dictionary) -> Control:
	var h: Dictionary = d.home
	var s := OsUi.section("app-status", Fmt.t("Company"), UiKit.pill(h.day_text + " · " + h.time_text, &"neutral", "clock", 13, true))
	var g := OsUi.grid(2)
	g.add_child(_tile(os, "money", UiKit.MINT_BG, Fmt.t("Balance"), h.cash_text, &"bank", UiKit.tag(h.runway_text, UiKit.level_tone(h.bank_level), "runway")))
	g.add_child(_tile(os, "temperature", UiKit.SKY_BG, Fmt.t("Garage"), h.temp_text, &"compute", UiKit.tag(d.compute.ce_text, &"info", "compute")))
	var pr: Dictionary = d.pricing
	g.add_child(_tile(os, "users", UiKit.LILAC_BG, Fmt.t("Users"), pr.users_text, &"models", UiKit.tag(pr.mrr_text + Fmt.t(" MRR"), &"ok" if pr.mrr > 0 else &"neutral")))
	g.add_child(_tile(os, "seed-offer", UiKit.BUTTER_BG, h.round_text, h.seed_text, &"bank", UiKit.tag(Fmt.t("%d open orders") % int(h.orders), &"neutral", "package")))
	OsUi.add(s, g)
	return s


static func _tile(os: Control, icon_name: String, bg: Color, caption: String, value: String, app: StringName, sub: Control) -> Control:
	var st := UiKit.stat(icon_name, bg, caption, value, sub, 24)
	return OsUi.clickable(st, func() -> void: os.open(app))


static func _notifications(os: Control, items: Array) -> Control:
	var s := OsUi.section("status-info", Fmt.t("Notifications"))
	if items.is_empty():
		OsUi.add(s, OsUi.empty("status-ok", Fmt.t("All quiet. Enjoy it while it lasts.")))
		return s
	for it: Dictionary in items:
		var tone: StringName = LEVEL_TONE.get(StringName(it.level), &"info")
		var c := UiKit.card(UiKit.PAPER if it.read else UiKit.TONES[tone][0], 14, 2, 10)
		var h := UiKit.hbox(10)
		var tile := UiKit.icon_tile(UiKit.level_icon(StringName(it.level)), UiKit.TONES[tone][1], 34, 10)
		tile.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		h.add_child(tile)
		var v := UiKit.vbox(0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var top := UiKit.hbox(6)
		var t := UiKit.label(it.title, 15, UiKit.INK, &"bold")
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.clip_text = true
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		top.add_child(t)
		top.add_child(UiKit.mono(it.time_text, 12, UiKit.SOFT))
		v.add_child(top)
		var b := UiKit.para(it.body, 13)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.max_lines_visible = 2
		v.add_child(b)
		h.add_child(v)
		c.add_child(h)
		var app := _feed_app(StringName(it.app))
		OsUi.add(s, OsUi.clickable(c, func() -> void:
			Game.feed.mark_read(int(it.id))
			os.open(app)) if app != &"" else c)
	return s


## Feed-App → GaragOS-App
static func _feed_app(app: StringName) -> StringName:
	match app:
		PhoneFeed.BANK:
			return &"bank"
		PhoneFeed.DELIVERIES:
			return &"deliveries"
		PhoneFeed.COMPUTE, PhoneFeed.STATUS:
			return &"compute"
		PhoneFeed.PRICING, PhoneFeed.NEWS:
			return &"models"
		PhoneFeed.TEAM:
			return &"team"
		PhoneFeed.RESEARCH:
			return &"research"
		PhoneFeed.MESSAGES:
			return &"messages"
		PhoneFeed.CLIENTS:
			return &"clients"
		PhoneFeed.SITES:
			return &"sites"
	return &""
