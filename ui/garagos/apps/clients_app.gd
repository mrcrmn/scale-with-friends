extends RefCounted
## Firmenkunden: links offene Anfragen zum Annehmen oder Ablehnen, rechts die Verträge mit
## Verfügbarkeit gegen das SLA. Verträge bekommen Inferenz-Leistung vor allen anderen.


static func data(_os: Control, snap: Dictionary) -> Dictionary:
	return AppViews.clients(snap)


static func build(os: Control, d: Dictionary) -> Control:
	var leads: Array = d.leads.map(func(l: Dictionary) -> Control: return _lead(os, l))
	if leads.is_empty():
		leads = [OsUi.empty("app-clients", d.hint if d.hint != "" else Fmt.t("No open requests. New ones arrive every few hours."))]
	var contracts: Array = d.contracts.map(_contract)
	if contracts.is_empty():
		contracts = [UiKit.para(Fmt.t("No contracts yet."), 14)]
	return UiKit.hbox(18, [
		OsUi.column(0, 18, [UiKit.card_head("app-mail", Fmt.t("Requests"))] + leads),
		OsUi.column(400, 18, [
			OsUi.grid(2, 10, [OsUi.figure(Fmt.t("Paying companies"), d.count_text, 22),
				OsUi.figure(Fmt.t("Contract revenue"), d.mrr_text, 18)]),
			_capacity(d),
			OsUi.section("service-level", Fmt.t("Contracts"),
				UiKit.pill("%d" % d.contracts.size(), &"lilac", "", 13, true), contracts)])])


## Wie viel der Inferenz-Leistung die Verträge belegen
static func _capacity(d: Dictionary) -> Control:
	return OsUi.section("compute", Fmt.t("Reserved compute"), UiKit.mono(d.reserved_text + " CE", 14), [
		UiKit.bar(float(d.reserved_fraction), UiKit.ALARM if d.tight else UiKit.SKY, 10),
		UiKit.para(Fmt.t("Contracts need more than your inference share. Buy GPUs or move the slider in Compute."), 13, UiKit.ALARM)
			if d.tight else
		UiKit.para(Fmt.t("Contracts are served first from the inference share. Too little left and their uptime drops."), 13)])


static func _lead(os: Control, l: Dictionary) -> Control:
	var price := UiKit.mono(l.price_text, 17)
	price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var why := UiKit.hspace()
	if not l.fits:
		why = UiKit.expand(UiKit.para(l.why, 13))
		why.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var accept := UiKit.button(Fmt.t("Sign contract"), &"ok", "check", 38,
		func() -> void: os.run(AppCommands.accept_lead(int(l.id)), Fmt.t("Signed with %s") % l.company))
	if l.fits and not os.has_mark(&"sign_client"):
		os.mark(&"sign_client", accept)
	return OsUi.sheet([
		UiKit.hbox(12, [UiKit.icon_tile("app-clients", UiKit.SKY_BG, 44),
			UiKit.expand(UiKit.vbox(0, [UiKit.title(l.company, 18), UiKit.caps(l.expires_text)])), price]),
		UiKit.flow(6, [UiKit.tag(l.ce_text, &"info", "compute"), UiKit.tag(l.sla_text, &"lilac", "service-level"),
			UiKit.tag(l.quality_text, &"ok" if l.fits else &"warn", "model-released")]),
		UiKit.hbox(10, [why,
			UiKit.button(Fmt.t("Decline"), &"secondary", "close", 38,
				func() -> void: os.run(AppCommands.decline_lead(int(l.id)), Fmt.t("Request declined"))),
			UiKit.gate(accept, l.fits)])])


static func _contract(k: Dictionary) -> Control:
	var tone := UiKit.level_tone(k.level)
	var name := UiKit.label(k.company, 15, UiKit.INK, &"bold")
	name.clip_text = true
	return UiKit.vbox(6, [
		UiKit.hbox(8, [UiKit.expand(name), UiKit.mono(k.price_text, 13)]),
		UiKit.hbox(8, [UiKit.row_bar(float(k.service), UiKit.level_color(k.level), 8), UiKit.mono(k.service_text, 12, UiKit.SOFT)]),
		UiKit.flow(6, [UiKit.tag(k.ce_text, &"cream", "compute"), UiKit.tag(k.sla_text, &"lilac"), UiKit.tag(k.uptime_text, tone),
			UiKit.tag(k.strikes_text, tone, "status-warn") if int(k.strikes) > 0 else null]),
		UiKit.rule()])
