extends RefCounted
## Bank: Kontostand, Runway, Burn, MRR, Buchungen, Kreditrahmen und der Weg zur Seed-Runde.

const MAX_ROWS := 14
const TX_W := [70, 0, 110, 110]


static func data(os: Control, snap: Dictionary) -> Dictionary:
	var b := AppViews.bank(snap)
	b.entries = (b.entries as Array).slice(0, MAX_ROWS)
	return {"bank": b, "seed": AppViews.seed_round(snap), "mrr_text": AppViews.pricing(snap).mrr_text,
		"credit_limit": float(snap.get("credit_limit", 0.0))}


static func build(os: Control, d: Dictionary) -> Control:
	var b: Dictionary = d.bank
	var root := UiKit.vbox(18)
	var stats := OsUi.grid(4)
	stats.add_child(UiKit.stat("money", UiKit.MINT_BG, Fmt.t("Balance"), b.cash_text, UiKit.caps(b.equity_text)))
	stats.add_child(UiKit.stat("runway", UiKit.TONES[UiKit.level_tone(b.level)][0], Fmt.t("Runway"), b.runway_text,
		UiKit.tag(Fmt.t("Healthy") if b.level == AppViews.OK else (Fmt.t("Tight") if b.level == AppViews.WARN else Fmt.t("Critical")), UiKit.level_tone(b.level))))
	stats.add_child(UiKit.stat("power-price", UiKit.CORAL_BG, Fmt.t("Burn"), b.burn_text, UiKit.caps(Fmt.t("Costs %s") % b.opex_text), 20))
	stats.add_child(UiKit.stat("users", UiKit.LILAC_BG, Fmt.t("MRR"), d.mrr_text, UiKit.caps(Fmt.t("Revenue %s") % b.revenue_text), 20))
	root.add_child(stats)
	var h := UiKit.hbox(18)
	var left := OsUi.column(0, 18)
	var right := OsUi.column(400, 18)
	h.add_child(left)
	h.add_child(right)
	root.add_child(h)
	left.add_child(_transactions(b))
	right.add_child(_seed(os, d.seed))
	right.add_child(_credit(b, float(d.credit_limit)))
	return root


static func _transactions(b: Dictionary) -> Control:
	var s := OsUi.section("app-bank", Fmt.t("Transactions"))
	if b.entries.is_empty():
		OsUi.add(s, OsUi.empty("money", Fmt.t("No transactions yet.")))
		return s
	OsUi.add(s, OsUi.row([UiKit.caps(Fmt.t("Time")), UiKit.caps(Fmt.t("Transaction")), UiKit.caps(Fmt.t("Category")),
		OsUi.right(UiKit.caps(Fmt.t("Amount")))], TX_W))
	for i in b.entries.size():
		var e: Dictionary = b.entries[i]
		var cat := UiKit.tag(e.category_text, e.category_tone)
		cat.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var cat_box := UiKit.hbox(0, [cat])
		OsUi.add(s, OsUi.row([UiKit.mono(e.time_text, 13, UiKit.SOFT), UiKit.label(e.text, 15), cat_box,
			OsUi.right(UiKit.mono(e.amount_text, 15, UiKit.GREEN if e.positive else UiKit.RED))], TX_W,
			UiKit.CREAM if i % 2 == 0 else Color(0, 0, 0, 0)))
	return s


static func _credit(b: Dictionary, limit: float) -> Control:
	var s := OsUi.section("lock", Fmt.t("Credit line"))
	OsUi.add(s, UiKit.para(b.credit_text, 14, UiKit.INK))
	var frac := float(b.credit_used) / limit if limit > 0.0 else 0.0
	OsUi.add(s, UiKit.bar(frac, UiKit.ALARM if frac > 0.8 else (UiKit.BUTTER if frac > 0.4 else UiKit.SKY), 12))
	OsUi.add(s, UiKit.para(b.available_text, 13))
	return s


static func _seed(os: Control, sd: Dictionary) -> Control:
	var s := OsUi.section("goal", sd.title, UiKit.pill("%d / %d" % [int(sd.met), int(sd.total)], &"ok" if sd.done else &"lilac", "", 13, true))
	for r: Dictionary in sd.rows:
		var row := UiKit.hbox(10)
		var tile := UiKit.icon_tile("check" if r.done else "goal", UiKit.MINT if r.done else UiKit.CREAM, 28, 999)
		row.add_child(tile)
		var v := UiKit.vbox(3)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var top := UiKit.hbox(6)
		var t := UiKit.label(r.text, 15, UiKit.INK if r.done else UiKit.SOFT, &"bold")
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(t)
		if r.detail != "":
			top.add_child(UiKit.mono(r.detail, 13, UiKit.SOFT))
		v.add_child(top)
		if not r.done and r.detail != "":
			v.add_child(UiKit.bar(float(r.fraction), UiKit.LILAC, 8))
		row.add_child(v)
		OsUi.add(s, row)
	var o: Dictionary = sd.offer
	if not o.is_empty():
		var b := UiKit.button(Fmt.t("Read offer"), &"primary", "app-mail", 36)
		b.pressed.connect(func() -> void: os.open(&"messages"))
		OsUi.add(s, UiKit.callout("seed-offer", Fmt.t("Offer: %s") % o.amount_text, o.from, &"ok", b))
	return s
