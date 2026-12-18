extends RefCounted
## Immobilien: alle Standorte als Karten. Gemietete zeigen Last, Temperatur und GPUs,
## freie lassen sich mieten (Kaution sofort, Miete monatlich), gesperrte nennen die Bedingung.


static func data(_os: Control, snap: Dictionary) -> Dictionary:
	return AppViews.sites(snap)


static func build(os: Control, d: Dictionary) -> Control:
	var root := UiKit.vbox(18)
	var g := OsUi.grid(2, 18)
	for row: Dictionary in d.rows:
		g.add_child(_site(os, row))
	root.add_child(g)
	root.add_child(UiKit.callout("car", Fmt.t("Moving day"), d.move_text, &"info"))
	root.add_child(UiKit.callout("compute", Fmt.t("Fiber link"), d.pool_text, &"lilac"))
	return root


static func _site(os: Control, s: Dictionary) -> Control:
	var rented: bool = s.state == &"rented"
	var p := UiKit.panel(UiKit.PAPER, 18, 6, 16)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UiKit.vbox(10)
	p.add_child(v)
	var head := UiKit.hbox(12)
	head.add_child(UiKit.icon_tile("app-realestate" if int(s.tier) > 1 else "laptop",
		UiKit.LILAC_BG if int(s.tier) > 1 else UiKit.CREAM, 44))
	var names := UiKit.vbox(0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_child(UiKit.title(s.name, 20))
	names.add_child(UiKit.caps(Fmt.t("Tier %d") % int(s.tier)))
	head.add_child(names)
	var tone := UiKit.level_tone(s.level) if rented else (&"info" if s.state == &"available" else &"cream")
	var tag := UiKit.tag(s.status_text, tone, "lock" if s.state == &"locked" else "")
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(tag)
	v.add_child(head)
	v.add_child(_line(Fmt.t("Rent"), s.rent_text))
	if s.deposit_text != "" and not rented:
		v.add_child(_line(Fmt.t("Deposit"), s.deposit_text))
	v.add_child(_line(Fmt.t("Power"), s.power_text))
	v.add_child(_line(Fmt.t("Space"), s.racks_text))
	if rented:
		v.add_child(UiKit.rule())
		var load := UiKit.hbox(8)
		load.add_child(UiKit.caps(Fmt.t("Load")))
		var bar := UiKit.bar(clampf(float(s.load), 0.0, 1.0),
			UiKit.ALARM if float(s.load) > 0.9 else (UiKit.BUTTER if float(s.load) > 0.7 else UiKit.SKY), 10)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		load.add_child(bar)
		load.add_child(UiKit.mono(s.load_text, 13))
		v.add_child(load)
		var tags := HFlowContainer.new()
		tags.add_theme_constant_override("h_separation", 6)
		tags.add_theme_constant_override("v_separation", 6)
		tags.add_child(UiKit.tag(s.temp_text, UiKit.level_tone(s.level), "temperature"))
		tags.add_child(UiKit.tag(s.gpus_text, &"cream", "gpu"))
		tags.add_child(UiKit.tag(s.door_text, &"cream"))
		v.add_child(tags)
		v.add_child(_neighbors(os, s))
	elif s.can_rent:
		var b := UiKit.button(Fmt.t("Rent it"), &"ok", "check", 44)
		b.disabled = not s.affordable
		b.tooltip_text = "" if s.affordable else Fmt.t("You can't cover the deposit")
		var id: StringName = s.id
		var nm: String = s.name
		b.pressed.connect(func() -> void: os.run(AppCommands.rent_site(id), Fmt.t("%s rented! Keys are in the door.") % nm))
		v.add_child(b)
	return p


static func _line(caption: String, value: String) -> Control:
	var h := UiKit.hbox(8)
	h.add_child(UiKit.caps(caption))
	h.add_child(UiKit.hspace())
	h.add_child(UiKit.mono(value, 15))
	return h


## Nachbarschaft: Zustimmung als Balken, Stimmung als Schild, dazu das Straßenfest.
static func _neighbors(os: Control, s: Dictionary) -> Control:
	var v := UiKit.vbox(8)
	v.add_child(UiKit.rule())
	var row := UiKit.hbox(8)
	row.add_child(UiKit.caps(Fmt.t("Neighbors")))
	var acc := float(s.acceptance)
	var bar := UiKit.bar(acc, UiKit.ALARM if acc < 0.3 else (UiKit.BUTTER if acc < 0.6 else UiKit.MINT), 10)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	row.add_child(UiKit.mono(s.acceptance_text, 13))
	v.add_child(row)
	var tag := UiKit.tag(s.mood_text, UiKit.level_tone(s.mood_level), "neighbor-complaint")
	tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(tag)
	var b := UiKit.button(s.party_text, &"lilac", "users", 40)
	b.disabled = not s.can_party or not s.party_affordable
	b.tooltip_text = s.party_hint if not s.can_party else ("" if s.party_affordable else Fmt.t("Not enough money"))
	var id: StringName = s.id
	b.pressed.connect(func() -> void: os.run(AppCommands.sponsor_party(id), Fmt.t("Party's on! The neighbors love a bouncy castle.")))
	v.add_child(b)
	if s.party_hint != "":
		v.add_child(UiKit.caps(s.party_hint))
	return v
