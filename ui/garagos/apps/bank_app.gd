extends RefCounted
## Bank: Kontostand, Runway, Burn, MRR, Buchungen, Kreditrahmen und der Weg zur Seed-Runde.

const MAX_ROWS := 14
const TX_W := [70, 0, 110, 110]


static func data(_os: Control, snap: Dictionary) -> Dictionary:
	var b := AppViews.bank(snap)
	b.entries = (b.entries as Array).slice(0, MAX_ROWS)
	return {"bank": b, "seed": AppViews.seed_round(snap), "mrr_text": AppViews.pricing(snap).mrr_text,
		"credit_limit": float(snap.get("credit_limit", 0.0))}


static func build(os: Control, d: Dictionary) -> Control:
	var b: Dictionary = d.bank
	var tone := UiKit.level_tone(b.level)
	var health := Fmt.t("Healthy") if b.level == AppViews.OK else (Fmt.t("Tight") if b.level == AppViews.WARN else Fmt.t("Critical"))
	return UiKit.vbox(18, [
		OsUi.grid(4, 14, [
			UiKit.stat("money", UiKit.MINT_BG, Fmt.t("Balance"), b.cash_text, UiKit.caps(b.equity_text)),
			UiKit.stat("runway", UiKit.TONES[tone][0], Fmt.t("Runway"), b.runway_text, UiKit.tag(health, tone)),
			UiKit.stat("power-price", UiKit.CORAL_BG, Fmt.t("Burn"), b.burn_text, UiKit.caps(Fmt.t("Costs %s") % b.opex_text), 20),
			UiKit.stat("users", UiKit.LILAC_BG, Fmt.t("MRR"), d.mrr_text, UiKit.caps(Fmt.t("Revenue %s") % b.revenue_text), 20)]),
		UiKit.hbox(18, [
			OsUi.column(0, 18, [_transactions(b)]),
			OsUi.column(400, 18, [_seed(os, d.seed), _credit(b, float(d.credit_limit))])])])


static func _transactions(b: Dictionary) -> Control:
	var s := OsUi.section("app-bank", Fmt.t("Transactions"))
	if b.entries.is_empty():
		OsUi.add(s, OsUi.empty("money", Fmt.t("No transactions yet.")))
		return s
	OsUi.add(s, OsUi.row([UiKit.caps(Fmt.t("Time")), UiKit.caps(Fmt.t("Transaction")), UiKit.caps(Fmt.t("Category")),
		OsUi.right(UiKit.caps(Fmt.t("Amount")))], TX_W))
	for i in b.entries.size():
		var e: Dictionary = b.entries[i]
		OsUi.add(s, OsUi.row([UiKit.mono(e.time_text, 13, UiKit.SOFT), UiKit.label(e.text, 15),
			UiKit.hbox(0, [UiKit.tag(e.category_text, e.category_tone)]),
			OsUi.right(UiKit.mono(e.amount_text, 15, UiKit.GREEN if e.positive else UiKit.RED))], TX_W,
			UiKit.CREAM if i % 2 == 0 else Color(0, 0, 0, 0)))
	return s


static func _credit(b: Dictionary, limit: float) -> Control:
	var used := float(b.credit_used) / limit if limit > 0.0 else 0.0
	return OsUi.section("lock", Fmt.t("Credit line"), null, [
		UiKit.para(b.credit_text, 14, UiKit.INK),
		UiKit.bar(used, UiKit.load_color(used, 0.4, 0.8), 12),
		UiKit.para(b.available_text, 13)])


static func _seed(os: Control, sd: Dictionary) -> Control:
	var s := OsUi.section("goal", sd.title, UiKit.pill("%d / %d" % [int(sd.met), int(sd.total)], &"ok" if sd.done else &"lilac", "", 13, true),
		sd.rows.map(_criterion))
	var o: Dictionary = sd.offer
	if not o.is_empty():
		OsUi.add(s, UiKit.callout("seed-offer", Fmt.t("Offer: %s") % o.amount_text, o.from, &"ok",
			UiKit.button(Fmt.t("Read offer"), &"primary", "app-mail", 36, os.open.bind(&"messages"))))
	return s


## Ein Kriterium der Finanzierungsrunde mit Stand und Balken
static func _criterion(r: Dictionary) -> Control:
	var text := UiKit.label(r.text, 15, UiKit.INK if r.done else UiKit.SOFT, &"bold")
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var has_detail: bool = r.detail != ""
	return UiKit.hbox(10, [
		UiKit.icon_tile("check" if r.done else "goal", UiKit.MINT if r.done else UiKit.CREAM, 28, 999),
		UiKit.expand(UiKit.vbox(3, [
			UiKit.hbox(6, [UiKit.expand(text), UiKit.mono(r.detail, 13, UiKit.SOFT) if has_detail else null]),
			UiKit.bar(float(r.fraction), UiKit.LILAC, 8) if has_detail and not r.done else null]))])
