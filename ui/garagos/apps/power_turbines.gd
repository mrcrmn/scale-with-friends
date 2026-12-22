extends RefCounted
## Karte „Gas turbines“: mieten, kaufen, schalten, zurückgeben. Steckt wie jede Zusatzkarte der App
## „Power“ in einer eigenen Datei mit data() und build(); ohne diese App hängt sie an „Property“.


static func data(_os: Control, snap: Dictionary) -> Dictionary:
	return TurbineView.build(snap)


static func build(os: Control, d: Dictionary) -> Control:
	if not d.show:
		return null
	var parts: Array = [UiKit.para(Fmt.t("500 kW each, right away. Pull them to the data center with the van. Loud, thirsty and only temporary."), 14)]
	for r: Dictionary in d.rows:
		parts.append(_row(os, r))
	parts.append(UiKit.rule())
	if d.problem != "":
		parts.append(UiKit.para(d.problem, 14))
	else:
		var rent := UiKit.button(d.rent_text, &"ok", "car", 44, func() -> void: os.run(AppCommands.turbine(TurbineFleet.RENT), Fmt.t("Rented. Pick it up at Megawatt Mike's.")))
		var buy := UiKit.button(d.buy_text, &"secondary", "", 44, func() -> void: os.run(AppCommands.turbine(TurbineFleet.PURCHASE), Fmt.t("Bought. Pick it up at Megawatt Mike's.")))
		parts.append(UiKit.flow(8, [UiKit.gate(rent, d.can_rent, Fmt.t("Not enough money")), UiKit.gate(buy, d.can_buy, Fmt.t("Not enough money"))]))
	parts.append(UiKit.para(d.fuel_text, 13))
	parts.append(UiKit.para(d.noise_text, 13))
	return OsUi.section("fan", Fmt.t("Gas turbines"), UiKit.mono(d.count_text, 16), parts)


static func _row(os: Control, r: Dictionary) -> Control:
	var on: bool = r.enabled
	var flip := UiKit.button(Fmt.t("Shut down") if on else Fmt.t("Start"), &"secondary" if on else &"ok", "power", 36,
		func() -> void: os.run(AppCommands.turbine(TurbineFleet.OFF if on else TurbineFleet.ON, r.id)))
	var back := UiKit.button(r.return_text, &"secondary", "", 36,
		func() -> void: os.run(AppCommands.turbine(TurbineFleet.GIVE_BACK, r.id), Fmt.t("Megawatt Mike picks it up.")))
	var card := UiKit.card()
	card.add_child(UiKit.vbox(6, [
		UiKit.spread([UiKit.line(r.name), UiKit.tag(r.state_text, UiKit.level_tone(r.level))], [UiKit.mono(r.output_text, 15)]),
		UiKit.hbox(8, [UiKit.caps(Fmt.t("Fuel")), UiKit.row_bar(r.fuel, UiKit.traffic(r.fuel, 0.4, TurbineSource.LOW)), UiKit.mono(r.fuel_text, 13)]),
		UiKit.para(r.hint, 13),
		UiKit.flow(8, [
			flip if r.can_switch else null,
			back if r.can_return else null,
			UiKit.tag(r.cost_text, &"cream"),
			UiKit.tag(r.days_text, &"warn") if r.days_text != "" else null])]))
	return card
