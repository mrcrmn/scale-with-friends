extends RefCounted
## Nachrichten: Posteingang links, Verlauf als Sprechblasen rechts, beim Investor die Angebotskarte.


static func data(os: Control, snap: Dictionary) -> Dictionary:
	var st: Dictionary = snap.stats
	var threads: Array = Game.feed.thread_list(st) if Game.feed else []
	var sel: String = os.get_state("msg_sel", "")
	if sel == "" and not threads.is_empty():
		sel = threads[0].name
	var talk: Dictionary = Game.feed.conversation(sel, st) if Game.feed else {"role": "", "messages": []}
	var offer: Dictionary = st.get("offer", {})
	for t: Dictionary in threads:
		t.icon = "seed-offer" if String(offer.get("investor", "")) == t.name else ("package" if t.name == PhoneFeed.SUPPLIER else "app-mail")
	var offer_view := {}
	if not offer.is_empty() and String(offer.investor) == sel:
		var sd := AppViews.seed_round(snap)
		offer_view = sd.offer.duplicate()
		offer_view.bridge = StringName(offer.get("round", &"seed")) == &"bridge"
		offer_view.equity_pct = Fmt.percent(float(offer.equity))
		offer_view.valuation_text = Fmt.money_short(float(offer.amount) / maxf(float(offer.equity), 0.001))
		offer_view.met = sd.met
		offer_view.total = sd.total
		offer_view.can_sign = Net.is_host() or not Net.is_online()
	return {"threads": threads, "sel": sel, "role": talk.role, "messages": talk.messages, "offer": offer_view,
		"seed_done": bool(st.get("seed_done", false))}


static func build(os: Control, d: Dictionary) -> Control:
	var inbox: Array = d.threads.map(func(t: Dictionary) -> Control: return _thread_row(os, t, t.name == d.sel))
	if inbox.is_empty():
		inbox = [OsUi.empty("app-mail", Fmt.t("No messages. Suspicious."))]
	return UiKit.hbox(18, [
		OsUi.column(320, 10, [UiKit.caps(Fmt.t("Inbox"))] + inbox),
		OsUi.column(0, 14, [
			_conversation(d) if d.sel != "" else null,
			_offer(os, d.offer) if d.sel != "" and not d.offer.is_empty() else null])])


static func _thread_row(os: Control, t: Dictionary, selected: bool) -> Control:
	var preview := UiKit.para(t.preview, 13)
	preview.clip_text = true
	preview.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	preview.custom_minimum_size.x = 180
	var count: Control = null
	if int(t.unread) > 0:
		count = UiKit.badge(int(t.unread))
		count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var c := UiKit.card(UiKit.PAPER, 14, 2, 10)
	c.add_child(UiKit.hbox(10, [
		UiKit.icon_tile(t.icon, UiKit.MINT_BG if t.icon == "seed-offer" else UiKit.SKY_BG, 38),
		UiKit.expand(UiKit.vbox(0, [
			UiKit.hbox(6, [UiKit.line(t.name), UiKit.mono(t.time_text, 12, UiKit.SOFT)]), preview])),
		count]))
	return os.mark(StringName("thread:%s" % t.name), OsUi.clickable(c, func() -> void:
		Game.feed.open_thread(t.name)
		os.set_state("msg_sel", t.name), selected))


static func _conversation(d: Dictionary) -> Control:
	return OsUi.section("app-mail", d.sel, UiKit.tag(String(d.role).capitalize()) if d.role != "" else null,
		d.messages.map(_bubble))


static func _bubble(m: Dictionary) -> Control:
	var text := UiKit.para(m.text, 15, UiKit.INK)
	text.custom_minimum_size.x = 360
	var bubble := UiKit.put(UiKit.card(UiKit.LILAC_BG if m.mine else UiKit.CREAM, 16),
		UiKit.vbox(4, [text, OsUi.right(UiKit.mono(m.time_text, 11, UiKit.SOFT))]))
	return UiKit.hbox(0, [UiKit.hspace() if m.mine else null, bubble])


static func _offer(os: Control, o: Dictionary) -> Control:
	var terms: Array = []
	for c in o.conditions:
		terms.append(UiKit.hbox(8, [UiKit.icon("status-info", 18), UiKit.expand(UiKit.para(Fmt.t(String(c)), 14, UiKit.INK))]))
	var decline := UiKit.button(Fmt.t("Decline"), &"secondary", "close", 42,
		func() -> void: os.run(AppCommands.decline_offer(), Fmt.t("Offer declined. Bold.")))
	var accept := UiKit.button(Fmt.t("Accept and sign"), &"ok", "check", 42,
		func() -> void: os.run(AppCommands.accept_offer(), Fmt.t("Signed! %s on the way.") % o.amount_text))
	os.mark(&"sign", accept)
	return OsUi.sheet([
		UiKit.card_head("seed-offer", o.title, UiKit.tag(o.from, &"ok")),
		OsUi.grid(3, 10, [
			OsUi.figure(Fmt.t("Investment"), o.amount_text, 22, UiKit.PAPER),
			OsUi.figure(Fmt.t("Equity"), o.equity_pct, 22, UiKit.PAPER),
			OsUi.figure(Fmt.t("Valuation"), o.valuation_text, 22, UiKit.PAPER)]),
		# Überbrückungsgeld hängt an keinen Kriterien
		UiKit.tag(Fmt.t("Criteria met: %d / %d") % [int(o.met), int(o.total)], &"ok", "check") if not o.bridge else null,
		UiKit.caps(Fmt.t("Terms"))] + terms + [
		UiKit.spread([UiKit.tag(Fmt.t("Only the host can sign"), &"warn", "lock") if not o.can_sign else null],
			[UiKit.gate(decline, o.can_sign), UiKit.gate(accept, o.can_sign)], 10)], 12, 18, UiKit.MINT_BG)
