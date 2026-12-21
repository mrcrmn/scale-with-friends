extends RefCounted
## Firmenauftritt: Firmenname, Name der Modellfamilie und zwei Logo-Farben.
## Änderungen sind erst ein Entwurf (os.state["brand_draft"]) und gelten nach „Save brand“
## für alle: Schild an der Garage, Van, Rangliste und jedes neue Modell.

const DRAFT := "brand_draft"


static func data(_os: Control, snap: Dictionary) -> Dictionary:
	return AppViews.brand(snap)


static func build(os: Control, d: Dictionary) -> Control:
	var draft: Dictionary = os.get_state(DRAFT, {})
	if draft.is_empty():
		draft = {"company": d.company, "family": d.family, "primary": d.primary, "secondary": d.secondary}
		os.state[DRAFT] = draft
	var changed: bool = draft.company != d.company or draft.family != d.family \
		or int(draft.primary) != int(d.primary) or int(draft.secondary) != int(d.secondary)

	# Vorschau: Logo, Schild, Modellname. Wird beim Tippen direkt nachgeführt.
	var logo := _logo(draft, 132)
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var sign := _sign(draft)
	var model := UiKit.pill(_model(draft, d), &"lilac", "model-released", 15)
	model.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var name_edit := _field(draft.company, int(d.max_name), Fmt.t("e.g. Garage Labs"))
	name_edit.text_changed.connect(func(t: String) -> void:
		draft.company = t
		_update_logo(logo, draft)
		_update_sign(sign, draft))
	var family_edit := _field(draft.family, int(d.max_family), Fmt.t("e.g. Blob"))
	family_edit.text_changed.connect(func(t: String) -> void:
		draft.family = t
		(model.find_children("*", "Label", true, false)[0] as Label).text = _model(draft, d))

	var save := UiKit.button(Fmt.t("Save brand"), &"ok", "check", 48, func() -> void:
		var c := AppCommands.set_brand(String(draft.company), String(draft.family), int(draft.primary), int(draft.secondary))
		if os.run(c, Fmt.t("Rebranded! The sign painter is on the way.")):
			os.state.erase(DRAFT))
	var reset := UiKit.button(Fmt.t("Discard"), &"secondary", "close", 48, func() -> void: os.set_state(DRAFT, {}))

	return UiKit.hbox(18, [
		OsUi.column(0, 18, [
			OsUi.section("settings", Fmt.t("Company"), null, [
				UiKit.caps(Fmt.t("Company name")), name_edit,
				UiKit.caps(Fmt.t("Model family")), family_edit,
				UiKit.para(Fmt.t("Your next model will be called %s.") % _model(draft, d), 14)]),
			OsUi.section("graphics", Fmt.t("Logo colors"), null, [
				UiKit.caps(Fmt.t("Main color")), _swatches(os, draft, "primary", "secondary", d.colors),
				UiKit.caps(Fmt.t("Accent color")), _swatches(os, draft, "secondary", "primary", d.colors)]),
			UiKit.hbox(12, [UiKit.expand(save), UiKit.gate(reset, changed)])]),
		OsUi.column(380, 18, [
			OsUi.section("graphics", Fmt.t("Preview"), null, [logo, sign, model]),
			UiKit.callout("status-info", Fmt.t("Where it shows"),
				Fmt.t("The sign on the garage, the van, the leaderboard and every model you release from now on. Models already out keep their old names."),
				&"info")])])


static func _field(text: String, max_len: int, hint: String) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.max_length = max_len
	e.placeholder_text = hint
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.custom_minimum_size.y = 48
	e.add_theme_font_override("font", UiKit.font(&"bold"))
	e.select_all_on_focus = false
	e.caret_blink = true
	return e


static func _model(draft: Dictionary, d: Dictionary) -> String:
	var fam := Brand.clean(draft.family, Brand.MAX_FAMILY)
	var next := String(d.next_model)
	# next_model enthält schon die gespeicherte Familie; die gegen den Entwurf tauschen
	var saved := String(d.family)
	if next.begins_with(saved + " "):
		next = next.substr(saved.length() + 1)
	return "%s %s" % [fam if fam != "" else "…", next]


## Farbfelder als Reihe; das gewählte trägt einen dicken Rand, das der anderen Rolle ist gesperrt.
static func _swatches(os: Control, draft: Dictionary, key: String, other: String, colors: Array) -> Control:
	var h := UiKit.flow(8)
	for i in colors.size():
		var sel := int(draft[key]) == i
		var p := UiKit.framed(UiKit.box(colors[i], 12, 4 if sel else 2, UiKit.CORAL if sel else UiKit.INK, 0, 0))
		p.custom_minimum_size = Vector2(44, 44)
		if int(draft[other]) == i:
			p.tooltip_text = Fmt.t("Used as the other color")
			p.modulate.a = 0.35
		elif not sel:
			OsUi.pressable(p, UiKit.box(colors[i], 12, 4, UiKit.INK, 0, 0), func() -> void:
				draft[key] = i
				os.set_state(DRAFT, draft))
		if sel:
			p.add_child(UiKit.put(CenterContainer.new(),
				UiKit.icon("check", 20, UiKit.INK if colors[i].get_luminance() > 0.55 else UiKit.PAPER)))
		h.add_child(p)
	return h


## Logo: rundes Quadrat in der Hauptfarbe, Rand in der Akzentfarbe, Initialen.
static func _logo(draft: Dictionary, size: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(size, size)
	var l := UiKit.title("", int(size * 0.42))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	p.set_meta(&"label", l)
	_update_logo(p, draft)
	return p


static func _update_logo(p: PanelContainer, draft: Dictionary) -> void:
	var b := _brand_of(draft)
	p.add_theme_stylebox_override("panel", UiKit.box(b.primary_color(), int(p.custom_minimum_size.x * 0.24), 8,
		b.secondary_color(), 0, 0))
	var l: Label = p.get_meta(&"label")
	l.text = b.initials()
	l.add_theme_color_override("font_color", b.ink_on_primary())


## Kleines Garagenschild: Logo links, Firmenname rechts, Akzentstreifen unten.
static func _sign(draft: Dictionary) -> PanelContainer:
	var logo := _logo(draft, 48)
	var l := UiKit.title("", 22)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var p := PanelContainer.new()
	p.add_child(UiKit.hbox(12, [logo, l]))
	p.set_meta(&"logo", logo)
	p.set_meta(&"label", l)
	_update_sign(p, draft)
	return p


static func _update_sign(p: PanelContainer, draft: Dictionary) -> void:
	var b := _brand_of(draft)
	var sb := UiKit.box(UiKit.PAPER, 14, 2, UiKit.INK, 0, 10)
	sb.border_width_bottom = 8
	sb.border_color = b.secondary_color()
	p.add_theme_stylebox_override("panel", sb)
	_update_logo(p.get_meta(&"logo"), draft)
	(p.get_meta(&"label") as Label).text = b.company if not draft.company.strip_edges().is_empty() else "…"


## Entwurf als Brand (ungültige Teile fallen auf den Standard zurück), nur für die Vorschau.
static func _brand_of(draft: Dictionary) -> Brand:
	var b := Brand.new()
	b.load_dict(draft)
	return b
