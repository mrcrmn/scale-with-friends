extends RefCounted
## GaragOS-Startseite: nächster Schritt, Firmenkarte, letzte Meldungen.


static func data(_os: Control, snap: Dictionary) -> Dictionary:
	var feed: Array = Game.feed.view(snap.stats) if Game.feed else []
	return {
		"next": GoalSteps.next(snap), "home": AppViews.home(snap), "seed": AppViews.seed_round(snap),
		"pricing": AppViews.pricing(snap), "compute": AppViews.compute(snap),
		"feed": feed.slice(0, 6), "events": AppViews.events(snap),
	}


static func build(os: Control, d: Dictionary) -> Control:
	var now: Control = null
	if not d.events.is_empty():
		now = OsUi.section("status-warn", Fmt.t("Right now"), null, UiKit.event_callouts(d.events))
	return UiKit.hbox(18, [
		OsUi.column(0, 18, [_next_card(os, d.next), now, _company(os, d)]),
		OsUi.column(380, 18, [_notifications(os, d.feed)])])


static func _next_card(os: Control, n: Dictionary) -> Control:
	var go: Button = null
	var app: StringName = n.app
	if app != &"" and not n.done:
		var info: Array = os.info(app)
		go = UiKit.button(Fmt.t("Open %s") % Fmt.t(info[GaragOS.TITLE]), &"primary", info[GaragOS.ICON], 44, os.open.bind(app))
		go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return OsUi.sheet([
		UiKit.spread([UiKit.icon("goal", 26),
			UiKit.caps(Fmt.t("Next step · %d of %d") % [int(n.step), int(n.total)], UiKit.INK, 13)], [], 10),
		UiKit.title(n.title, 28),
		UiKit.para(n.body, 16, UiKit.INK),
		UiKit.bar(float(n.step - (0 if n.done else 1)) / maxf(float(n.total), 1.0), UiKit.LILAC),
		go], 10, 20, UiKit.LILAC_BG)


static func _company(os: Control, d: Dictionary) -> Control:
	var h: Dictionary = d.home
	var pr: Dictionary = d.pricing
	return OsUi.section("app-status", Fmt.t("Company"), UiKit.pill(h.day_text + " · " + h.time_text, &"neutral", "clock", 13, true), [
		OsUi.grid(2, 14, [
			_tile(os, "money", UiKit.MINT_BG, Fmt.t("Balance"), h.cash_text, &"bank", UiKit.tag(h.runway_text, UiKit.level_tone(h.bank_level), "runway")),
			_tile(os, "temperature", UiKit.SKY_BG, Fmt.t("Garage"), h.temp_text, &"compute", UiKit.tag(d.compute.ce_text, &"info", "compute")),
			_tile(os, "users", UiKit.LILAC_BG, Fmt.t("Users"), pr.users_text, &"models", UiKit.tag(pr.mrr_text + Fmt.t(" MRR"), &"ok" if pr.mrr > 0 else &"neutral")),
			_tile(os, "seed-offer", UiKit.BUTTER_BG, h.round_text, h.seed_text, &"bank", UiKit.tag(Fmt.t("%d open orders") % int(h.orders), &"neutral", "package"))])])


static func _tile(os: Control, icon_name: String, bg: Color, caption: String, value: String, app: StringName, sub: Control) -> Control:
	return OsUi.clickable(UiKit.stat(icon_name, bg, caption, value, sub), os.open.bind(app))


static func _notifications(os: Control, items: Array) -> Control:
	var s := OsUi.section("status-info", Fmt.t("Notifications"))
	if items.is_empty():
		OsUi.add(s, OsUi.empty("status-ok", Fmt.t("All quiet. Enjoy it while it lasts.")))
	for it: Dictionary in items:
		OsUi.add(s, _note(os, it))
	return s


static func _note(os: Control, it: Dictionary) -> Control:
	var tone: Array = UiKit.TONES[UiKit.level_tone(StringName(it.level))]
	var tile := UiKit.icon_tile(UiKit.level_icon(StringName(it.level)), tone[1], 34, 10)
	tile.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var body := UiKit.para(it.body, 13)
	body.max_lines_visible = 2
	var c := UiKit.card(UiKit.PAPER if it.read else tone[0], 14, 2, 10)
	c.add_child(UiKit.hbox(10, [tile, UiKit.expand(UiKit.vbox(0, [
		UiKit.hbox(6, [UiKit.line(it.title), UiKit.mono(it.time_text, 12, UiKit.SOFT)]), body]))]))
	var app: StringName = os.app_for(StringName(it.app))
	if app == &"":
		return c
	return OsUi.clickable(c, func() -> void:
		Game.feed.mark_read(int(it.id))
		os.open(app))
