extends RefCounted
## Nachrichten: Posteingang links, Verlauf als Sprechblasen rechts, beim Investor die Angebotskarte.


static func data(os: Control, snap: Dictionary) -> Dictionary:
	var st: Dictionary = snap.stats
	var threads: Array = Game.feed.thread_list(st) if Game.feed else []
	var sel: String = os.get_state("msg_sel", "")
	if sel == "" and not threads.is_empty():
		sel = threads[0].name
	var msgs: Array = []
	var role := ""
	if Game.feed and Game.feed.threads.has(sel):
		var th: Dictionary = Game.feed.threads[sel]
		role = th.role
		for m: Dictionary in th.messages:
			msgs.append({"text": m.text, "mine": m.mine, "time_text": Fmt.stamp(float(m.t), st)})
	var offer: Dictionary = st.get("offer", {})
	var offer_view := {}
	if not offer.is_empty() and String(offer.investor) == sel:
		var sd := AppViews.seed_round(snap)
		offer_view = sd.offer.duplicate()
		offer_view.equity_pct = Fmt.percent(float(offer.equity))
		offer_view.valuation_text = Fmt.money_short(float(offer.amount) / maxf(float(offer.equity), 0.001))
		offer_view.met = sd.met
		offer_view.total = sd.total
		offer_view.can_sign = Net.is_host() or not Net.is_online()
	return {"threads": threads, "sel": sel, "role": role, "messages": msgs, "offer": offer_view,
		"seed_done": bool(st.get("seed_done", false))}


static func build(os: Control, d: Dictionary) -> Control:
	var root := UiKit.hbox(18)
	var left := OsUi.column(320, 10)
	var right := OsUi.column(0, 14)
	root.add_child(left)
	root.add_child(right)
	left.add_child(UiKit.caps(Fmt.t("Inbox")))
	if d.threads.is_empty():
		left.add_child(OsUi.empty("app-mail", Fmt.t("No messages. Suspicious.")))
	for t: Dictionary in d.threads:
		left.add_child(_thread_row(os, t, t.name == d.sel))
	if d.sel != "":
		right.add_child(_conversation(d))
		if not d.offer.is_empty():
			right.add_child(_offer(os, d.offer))
	return root


static func _thread_row(os: Control, t: Dictionary, selected: bool) -> Control:
	var c := UiKit.card(UiKit.PAPER, 14, 2, 10)
	var h := UiKit.hbox(10)
	var tile := UiKit.icon_tile("seed-offer" if t.role == "investor" else ("package" if t.role == "supplier" else "app-mail"),
		UiKit.MINT_BG if t.role == "investor" else UiKit.SKY_BG, 38, 12)
	h.add_child(tile)
	var v := UiKit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := UiKit.hbox(6)
	var n := UiKit.label(t.name, 15, UiKit.INK, &"bold")
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.clip_text = true
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(n)
	top.add_child(UiKit.mono(t.time_text, 12, UiKit.SOFT))
	v.add_child(top)
	var p := UiKit.para(t.preview, 13)
	p.clip_text = true
	p.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	p.custom_minimum_size.x = 180
	v.add_child(p)
	h.add_child(v)
	if int(t.unread) > 0:
		var b := UiKit.badge(int(t.unread))
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)
	c.add_child(h)
	return OsUi.clickable(c, func() -> void:
		Game.feed.open_thread(t.name)
		os.set_state("msg_sel", t.name), selected)


static func _conversation(d: Dictionary) -> Control:
	var s := OsUi.section("app-mail", d.sel, UiKit.tag(String(d.role).capitalize(), &"neutral") if d.role != "" else null)
	for m: Dictionary in d.messages:
		var row := UiKit.hbox(0)
		var bubble := UiKit.card(UiKit.LILAC_BG if m.mine else UiKit.CREAM, 16, 2, 12)
		var v := UiKit.vbox(4)
		var l := UiKit.label(m.text, 15, UiKit.INK)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 360
		v.add_child(l)
		var t := UiKit.mono(m.time_text, 11, UiKit.SOFT)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.add_child(t)
		bubble.add_child(v)
		if m.mine:
			row.add_child(UiKit.hspace())
		row.add_child(bubble)
		OsUi.add(s, row)
	return s


static func _offer(os: Control, o: Dictionary) -> Control:
	var p := UiKit.panel(UiKit.MINT_BG, 18, 6, 18)
	var v := UiKit.vbox(12)
	p.add_child(v)
	v.add_child(UiKit.card_head("seed-offer", Fmt.t("Seed offer"), UiKit.tag(o.from, &"ok")))
	var g := OsUi.grid(3, 10)
	g.add_child(OsUi.figure(Fmt.t("Investment"), o.amount_text, 22, UiKit.PAPER))
	g.add_child(OsUi.figure(Fmt.t("Equity"), o.equity_pct, 22, UiKit.PAPER))
	g.add_child(OsUi.figure(Fmt.t("Valuation"), o.valuation_text, 22, UiKit.PAPER))
	v.add_child(g)
	v.add_child(UiKit.tag(Fmt.t("Criteria met: %d / %d") % [int(o.met), int(o.total)], &"ok", "check"))
	v.add_child(UiKit.caps(Fmt.t("Terms")))
	for c in o.conditions:
		var row := UiKit.hbox(8)
		row.add_child(UiKit.icon("status-info", 18))
		row.add_child(UiKit.para(Fmt.t(String(c)), 14, UiKit.INK))
		v.add_child(row)
	var btns := UiKit.hbox(10)
	if not o.can_sign:
		btns.add_child(UiKit.tag(Fmt.t("Only the host can sign"), &"warn", "lock"))
	btns.add_child(UiKit.hspace())
	var dec := UiKit.button(Fmt.t("Decline"), &"secondary", "close", 42)
	dec.pressed.connect(func() -> void: os.run(AppCommands.decline_offer(), Fmt.t("Offer declined. Bold.")))
	dec.disabled = not o.can_sign
	btns.add_child(dec)
	var acc := UiKit.button(Fmt.t("Accept and sign"), &"ok", "check", 42)
	acc.disabled = not o.can_sign
	acc.pressed.connect(func() -> void: os.run(AppCommands.accept_offer(), Fmt.t("Signed! %s on the way.") % o.amount_text))
	btns.add_child(acc)
	v.add_child(btns)
	return p
