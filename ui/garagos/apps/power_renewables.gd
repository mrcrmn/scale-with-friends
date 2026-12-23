extends RefCounted
## Karten für Sonne, Wind und Batterien in der App „Power“ (PowerApp.CARDS): kaufen, pachten, ausbauen und
## sehen, was sie gerade bringen. Texte und Zahlen rechnet RenewablesView.


static func data(_os: Control, snap: Dictionary) -> Dictionary:
	return RenewablesView.build(snap)


static func build(os: Control, d: Dictionary) -> Control:
	if not d.unlocked:
		return OsUi.section("weather-sun", Fmt.t("Sun and wind"), null, [
			OsUi.empty("lock", Fmt.t("There is a dead solar farm in the desert and five idle turbines on the ridge. After a Series A they will take your calls."))])
	return UiKit.vbox(18, [_solar(os, d.solar), _wind(os, d.wind), _battery(os, d.battery),
		_battery(os, d.battery_dc) if not (d.battery_dc as Dictionary).is_empty() else null])


static func _solar(os: Control, s: Dictionary) -> Control:
	if not s.owned:
		return OsUi.section("weather-sun", Fmt.t("Sunk Cost Solar"), UiKit.tag(Fmt.t("For sale"), &"info"), [
			UiKit.para(s.about, 14),
			UiKit.gate(UiKit.button(s.price_text, &"primary", "check", 44,
				func() -> void: os.run(AppCommands.renewables(Renewables.BUY_FIELD), Fmt.t("It's yours. Bring a wiper."))), s.affordable, Fmt.t("Not enough money"))])
	var add := UiKit.button(s.add_text, &"secondary", "check", 40,
		func() -> void: os.run(AppCommands.renewables(Renewables.ADD_ROWS, 1), Fmt.t("Row ordered. The crew is on its way.")))
	return OsUi.section("weather-sun", Fmt.t("Solar field"), UiKit.mono(s.output_text, 14), [
		UiKit.bar(s.ratio, UiKit.BUTTER, 14),
		UiKit.para(s.sun_text, 14),
		_line(Fmt.t("Built"), float(s.rows) / s.rows_max, UiKit.MINT, s.rows_text),
		_line(Fmt.t("Panels"), s.clean, UiKit.traffic(s.clean, 0.7, 0.4), s.clean_text),
		UiKit.callout("status-warn", "", s.dust_text, &"warn") if s.dust_text != "" else null,
		_line(s.build_text, s.progress, UiKit.SKY, "") if s.build_text != "" else null,
		UiKit.gate(add, s.can_add and s.affordable, Fmt.t("Not enough money") if s.can_add else s.add_text)])


static func _wind(os: Control, w: Dictionary) -> Control:
	var rows: Array = (w.list as Array).map(func(t: Dictionary) -> Control: return _turbine(os, t, w.affordable))
	return OsUi.section("weather-wind", Fmt.t("Hot Air Ridge"), UiKit.mono(w.output_text, 14) if w.output_text != "" else null, [
		UiKit.para(w.wind_text, 14)] + rows + [
		UiKit.callout("status-warn", "", w.hint, &"warn") if w.hint != "" else null,
		UiKit.para(w.terms_text, 13)])


static func _turbine(os: Control, t: Dictionary, affordable: bool) -> Control:
	var i: int = t.index
	var b: Button
	if t.mine:
		b = UiKit.button(Fmt.t("End lease"), &"ghost", "", 32,
			func() -> void: os.run(AppCommands.renewables(Renewables.END_LEASE, i), Fmt.t("Lease ended. The deposit stays on the ridge.")))
	else:
		b = UiKit.gate(UiKit.button(Fmt.t("Lease"), &"secondary", "", 32,
			func() -> void: os.run(AppCommands.renewables(Renewables.LEASE, i), Fmt.t("Leased. Now drive up and release the brake."))),
			affordable, Fmt.t("Not enough money"))
	return UiKit.spread([UiKit.line(t.name), UiKit.tag(t.state_text, t.tone)], [b])


static func _battery(os: Control, b: Dictionary) -> Control:
	var parts: Array = []
	if b.units > 0:
		var on := UiKit.toggle(b.grid_charge)
		on.toggled.connect(func(yes: bool) -> void: os.run(AppCommands.renewables(Renewables.GRID_CHARGE, int(b.place) * 2 + (1 if yes else 0))))
		parts = [UiKit.bar(b.level, UiKit.traffic(b.level, 0.45, 0.15), 22, [0.25, 0.5, 0.75]),
			UiKit.spread([UiKit.line(b.state_text)], [UiKit.mono(b.level_text, 13)]),
			UiKit.spread([UiKit.line(Fmt.t("Top up with cheap night power"))], [on]),
			UiKit.para(b.grid_text, 13) if b.grid_text != "" else null]
	else:
		parts = [UiKit.para(b.about, 14)]
	var add := UiKit.button(b.add_text, &"secondary", "check", 40,
		func() -> void: os.run(AppCommands.renewables(Renewables.ADD_BATTERY, b.place), Fmt.t("Battery ordered. Look out for the truck.")))
	parts.append(_line(b.build_text, 0.0, UiKit.SKY, "") if b.build_text != "" else null)
	parts.append(UiKit.gate(add, b.can_add and b.affordable, b.lock_text if b.lock_text != "" else (Fmt.t("Not enough money") if b.can_add else b.add_text)))
	parts.append(UiKit.para(b.lock_text, 13) if b.lock_text != "" else null)
	return OsUi.section("battery", b.title, UiKit.mono(b.units_text, 14), parts)


## Beschriftung, Balken, Wert; ohne Wert steht die Beschriftung allein über dem Balken
static func _line(caption: String, value: float, color: Color, text: String) -> Control:
	if text == "":
		return UiKit.vbox(4, [UiKit.para(caption, 14), UiKit.bar(value, color, 10)]) if value > 0.0 else UiKit.para(caption, 14)
	return UiKit.hbox(8, [UiKit.caps(caption), UiKit.row_bar(value, color), UiKit.mono(text, 13)])
