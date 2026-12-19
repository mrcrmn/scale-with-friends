extends RefCounted
## Firmenkunden: links offene Anfragen zum Annehmen oder Ablehnen, rechts die Verträge mit
## Verfügbarkeit gegen das SLA. Verträge bekommen Inferenz-Leistung vor allen anderen.


static func data(_os: Control, snap: Dictionary) -> Dictionary:
	return AppViews.clients(snap)


static func build(os: Control, d: Dictionary) -> Control:
	var root := UiKit.hbox(18)
	var left := OsUi.column(0, 18)
	var right := OsUi.column(400, 18)
	root.add_child(left)
	root.add_child(right)

	var head := UiKit.hbox(10)
	head.add_child(UiKit.icon("app-mail", 24))
	head.add_child(UiKit.title(Fmt.t("Requests"), 20))
	left.add_child(head)
	if d.leads.is_empty():
		left.add_child(OsUi.empty("app-clients", d.hint if d.hint != "" else Fmt.t("No open requests. New ones arrive every few hours.")))
	for l: Dictionary in d.leads:
		left.add_child(_lead(os, l))

	var g := OsUi.grid(2, 10)
	g.add_child(OsUi.figure(Fmt.t("Paying companies"), d.count_text, 22))
	g.add_child(OsUi.figure(Fmt.t("Contract revenue"), d.mrr_text, 18))
	right.add_child(g)
	var cap := OsUi.section("compute", Fmt.t("Reserved compute"), UiKit.mono(d.reserved_text + " CE", 14))
	var bar := UiKit.bar(float(d.reserved_fraction), UiKit.ALARM if d.tight else UiKit.SKY, 10)
	OsUi.add(cap, bar)
	OsUi.add(cap, UiKit.para(Fmt.t("Contracts are served first from the inference share. Too little left and their uptime drops.")
		if not d.tight else Fmt.t("Contracts need more than your inference share. Buy GPUs or move the slider in Compute."),
		13, UiKit.ALARM if d.tight else UiKit.SOFT))
	right.add_child(cap)
	var s := OsUi.section("service-level", Fmt.t("Contracts"),
		UiKit.pill("%d" % d.contracts.size(), &"lilac", "", 13, true))
	if d.contracts.is_empty():
		OsUi.add(s, UiKit.para(Fmt.t("No contracts yet."), 14, UiKit.SOFT))
	for k: Dictionary in d.contracts:
		OsUi.add(s, _contract(k))
	right.add_child(s)
	return root


static func _lead(os: Control, l: Dictionary) -> Control:
	var p := UiKit.panel(UiKit.PAPER, 18, 6, 16)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UiKit.vbox(10)
	p.add_child(v)
	var top := UiKit.hbox(12)
	top.add_child(UiKit.icon_tile("app-clients", UiKit.SKY_BG, 44))
	var names := UiKit.vbox(0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_child(UiKit.title(l.company, 18))
	names.add_child(UiKit.caps(l.expires_text))
	top.add_child(names)
	var price := UiKit.mono(l.price_text, 17)
	price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(price)
	v.add_child(top)
	var tags := HFlowContainer.new()
	tags.add_theme_constant_override("h_separation", 6)
	tags.add_theme_constant_override("v_separation", 6)
	tags.add_child(UiKit.tag(l.ce_text, &"info", "compute"))
	tags.add_child(UiKit.tag(l.sla_text, &"lilac", "service-level"))
	tags.add_child(UiKit.tag(l.quality_text, &"ok" if l.fits else &"warn", "model-released"))
	v.add_child(tags)
	var btns := UiKit.hbox(10)
	if not l.fits:
		var why := UiKit.para(l.why, 13, UiKit.SOFT)
		why.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		why.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btns.add_child(why)
	else:
		btns.add_child(UiKit.hspace())
	var dec := UiKit.button(Fmt.t("Decline"), &"secondary", "close", 38)
	dec.pressed.connect(func() -> void: os.run(AppCommands.decline_lead(int(l.id)), Fmt.t("Request declined")))
	btns.add_child(dec)
	var acc := UiKit.button(Fmt.t("Sign contract"), &"ok", "check", 38)
	acc.disabled = not l.fits
	acc.pressed.connect(func() -> void: os.run(AppCommands.accept_lead(int(l.id)), Fmt.t("Signed with %s") % l.company))
	btns.add_child(acc)
	v.add_child(btns)
	return p


static func _contract(k: Dictionary) -> Control:
	var v := UiKit.vbox(6)
	var top := UiKit.hbox(8)
	var name := UiKit.label(k.company, 15, UiKit.INK, &"bold")
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.clip_text = true
	top.add_child(name)
	top.add_child(UiKit.mono(k.price_text, 13))
	v.add_child(top)
	var row := UiKit.hbox(8)
	var bar := UiKit.bar(float(k.service), UiKit.MINT if k.level == AppViews.OK else (UiKit.BUTTER if k.level == AppViews.WARN else UiKit.ALARM), 8)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	row.add_child(UiKit.mono(k.service_text, 12, UiKit.SOFT))
	v.add_child(row)
	var tags := HFlowContainer.new()
	tags.add_theme_constant_override("h_separation", 6)
	tags.add_theme_constant_override("v_separation", 6)
	tags.add_child(UiKit.tag(k.ce_text, &"cream", "compute"))
	tags.add_child(UiKit.tag(k.sla_text, &"lilac"))
	tags.add_child(UiKit.tag(k.uptime_text, UiKit.level_tone(k.level)))
	if int(k.strikes) > 0:
		tags.add_child(UiKit.tag(k.strikes_text, UiKit.level_tone(k.level), "status-warn"))
	v.add_child(tags)
	v.add_child(UiKit.rule())
	return v
