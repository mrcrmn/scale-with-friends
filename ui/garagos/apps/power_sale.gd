extends RefCounted
## Karte „Sell power“ der App Power: was gerade an die Stadt geht, Preis über den Tag, Leitung, Liefervertrag und
## die Bitten des Bürgermeisters. Zahlen und Texte rechnet TownPowerView.

const DayChart := preload("res://ui/kit/day_chart.gd")


static func data(_os: Control, snap: Dictionary) -> Dictionary:
	return TownPowerView.card(snap)


static func build(os: Control, d: Dictionary) -> Control:
	if not bool(d.active):
		return OsUi.section("money", Fmt.t("Sell power"), null, [
			UiKit.para(Fmt.t("Make more power than you use and the town will buy the rest. The mayor has already cleaned the socket."), 15)])
	return OsUi.section("money", Fmt.t("Sell power"), UiKit.tag(d.stage_text, &"ok", "users"), [
		OsUi.grid(3, 10, [
			OsUi.figure(Fmt.t("To the town"), d.sold_text), OsUi.figure(Fmt.t("Price now"), d.price_text),
			OsUi.figure(Fmt.t("Income"), d.income_text, 20, UiKit.MINT_BG)]),
		UiKit.callout("status-info", "", d.hint, &"warn") if String(d.hint) != "" else null,
		UiKit.callout("clock", "", d.promise, &"lilac") if String(d.promise) != "" else null,
		UiKit.hbox(18, [
			UiKit.expand(UiKit.vbox(8, [UiKit.caps(Fmt.t("What the town pays today")), _day(d)])),
			UiKit.expand(UiKit.vbox(8, [
				UiKit.spread([UiKit.caps(Fmt.t("The town runs on you"))], [UiKit.mono(d.share_text, 15)]),
				UiKit.bar(d.share, UiKit.BUTTER, 16, d.marks),
				UiKit.spread([UiKit.caps(Fmt.t("Trust"))], [UiKit.label(d.trust_text, 14, UiKit.INK, &"bold")]),
				UiKit.bar(d.trust, UiKit.traffic(d.trust, 0.6, 0.3), 12),
				UiKit.para(d.trust_hint, 13)]))]),
		UiKit.rule(),
		UiKit.hbox(18, [_line(os, d.line), _contract(os, d)])])


## Was nicht warten kann, steht ganz oben in der App: der Bürgermeister am Telefon oder am Rathaus.
static func banner(os: Control, d: Dictionary) -> Control:
	if not bool(d.active):
		return null
	if not (d.plea as Dictionary).is_empty():
		return _plea(os, d.plea)
	return _party() if d.party else null


static func _day(d: Dictionary) -> Control:
	var c := DayChart.new()
	c.line = d.prices
	c.line_color = UiKit.MINT
	c.high = maxf(float((d.prices as Array).max()), 0.05) * 1.15
	c.now = d.minute
	c.custom_minimum_size.y = 110
	return c


static func _party() -> Control:
	return UiKit.callout("crown", Fmt.t("The mayor is waiting for you"),
		Fmt.t("The whole valley runs on your power. There is a stage on the town hall square, and a very large switch."), &"warn")


static func _plea(os: Control, p: Dictionary) -> Control:
	var tags := UiKit.flow(6, (p.tags as Array).map(func(t: Array) -> Control: return UiKit.tag(t[0], t[1], t[2])))
	return OsUi.sheet([
		UiKit.card_head(p.icon, p.title, UiKit.tag(p.left_text, &"warn", "clock")),
		UiKit.para(p.text, 15, UiKit.INK),
		UiKit.caps(Fmt.t("If you say yes")) if not (p.tags as Array).is_empty() else null,
		tags if not (p.tags as Array).is_empty() else null,
		answers(p, func(c: Dictionary) -> void: os.run(c), 44)], 12, 18, UiKit.LILAC_BG)


## Die beiden Knöpfe zur Bitte; das Telefon benutzt sie auch.
static func answers(p: Dictionary, send: Callable, height := 44) -> Control:
	var yes := UiKit.button(p.yes, &"ok", "check", height, func() -> void: send.call(AppCommands.town_power(PowerSales.ANSWER, 1.0)))
	var no := UiKit.button(p.no, &"secondary", "close", height, func() -> void: send.call(AppCommands.town_power(PowerSales.ANSWER, 0.0)))
	return UiKit.flow(10, [yes, no])


static func _line(os: Control, l: Dictionary) -> Control:
	var part: Control
	if l.pending:
		part = UiKit.vbox(6, [UiKit.bar(l.progress, UiKit.SKY, 12), UiKit.caps(l.pending_text)])
	elif String(l.order_text) == "":
		part = UiKit.tag(l.why, &"ok", "check")
	else:
		part = UiKit.vbox(6, [UiKit.gate(UiKit.button(l.order_text, &"secondary", "power", 40,
			func() -> void: os.run(AppCommands.town_power(PowerSales.LINE), Fmt.t("Ordered. Somebody is looking for a shovel."))),
			l.can_order and l.affordable, l.why), UiKit.caps(l.wait_text)])
	return UiKit.expand(UiKit.vbox(8, [
		UiKit.spread([UiKit.caps(Fmt.t("Cable to the town"))], [UiKit.mono(l.text, 15)]), part]))


static func _contract(os: Control, d: Dictionary) -> Control:
	var c: Dictionary = d.contract
	if c.is_empty():
		var picks: Array = (d.offers as Array).map(func(o: Dictionary) -> Control:
			var b := UiKit.button(o.text, &"butter" if o.risky and o.open else &"secondary", "service-level", 40, func() -> void:
				os.run(AppCommands.town_power(PowerSales.CONTRACT, o.kw), Fmt.t("Signed. The town is counting on you.")))
			if o.risky and o.open:
				b.tooltip_text = Fmt.t("More than you have left over right now")
			return UiKit.gate(b, o.open, o.why) if not o.open else b)
		return UiKit.expand(UiKit.vbox(8, [
			UiKit.caps(Fmt.t("Supply contract")),
			UiKit.para(Fmt.t("A fixed price above the daily one. In return the power has to flow day and night."), 13),
			UiKit.flow(8, picks)]))
	return UiKit.expand(UiKit.vbox(8, [
		UiKit.spread([UiKit.caps(Fmt.t("Supply contract"))], [UiKit.mono(c.price_text, 15)]),
		UiKit.spread([UiKit.label(c.title, 15, UiKit.INK, &"bold")], [UiKit.tag(c.strikes_text, UiKit.level_tone(c.level))]),
		UiKit.hbox(8, [UiKit.row_bar(c.served, UiKit.level_color(c.level)), UiKit.mono(c.served_text, 13)]),
		UiKit.tag(c.short_text, &"alarm", "status-warn") if c.short else UiKit.caps(c.next_text),
		UiKit.button(Fmt.t("Cancel contract"), &"secondary", "close", 34,
			func() -> void: os.run(AppCommands.town_power(PowerSales.CANCEL), Fmt.t("Cancelled. The mayor sighed audibly.")))]))
