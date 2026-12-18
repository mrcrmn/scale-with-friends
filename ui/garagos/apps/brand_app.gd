extends RefCounted
## Firmenauftritt: Firmenname, Name der Modellfamilie und zwei Logo-Farben.
## Änderungen sind erst ein Entwurf (os.state["brand_draft"]) und gelten nach „Save brand“
## für alle: Schild an der Garage, Kombi, Rangliste und jedes neue Modell.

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

	var root := UiKit.hbox(18)
	var left := OsUi.column(0, 18)
	var right := OsUi.column(380, 18)
	root.add_child(left)
	root.add_child(right)

	# Vorschau rechts: Logo, Schild, Modellname. Wird beim Tippen direkt nachgeführt.
	var preview := OsUi.section("graphics", Fmt.t("Preview"))
	var logo := _logo(draft, 132)
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	OsUi.add(preview, logo)
	var sign := _sign(draft)
	OsUi.add(preview, sign)
	var model := UiKit.pill(_model(draft, d), &"lilac", "model-released", 15)
	model.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	OsUi.add(preview, model)
	right.add_child(preview)
	right.add_child(UiKit.callout("status-info", Fmt.t("Where it shows"),
		Fmt.t("The sign on the garage, the car doors, the leaderboard and every model you release from now on. Models already out keep their old names."),
		&"info"))

	# Formular links
	var form := OsUi.section("settings", Fmt.t("Company"))
	OsUi.add(form, UiKit.caps(Fmt.t("Company name")))
	var name_edit := _field(draft.company, int(d.max_name), Fmt.t("e.g. Garage Labs"))
	OsUi.add(form, name_edit)
	OsUi.add(form, UiKit.caps(Fmt.t("Model family")))
	var family_edit := _field(draft.family, int(d.max_family), Fmt.t("e.g. Blob"))
	OsUi.add(form, family_edit)
	OsUi.add(form, UiKit.para(Fmt.t("Your next model will be called %s.") % _model(draft, d), 14))
	name_edit.text_changed.connect(func(t: String) -> void:
		draft.company = t
		_update_logo(logo, draft)
		_update_sign(sign, draft))
	family_edit.text_changed.connect(func(t: String) -> void:
		draft.family = t
		_set_pill_text(model, _model(draft, d)))
	left.add_child(form)

	var colors := OsUi.section("graphics", Fmt.t("Logo colors"))
	OsUi.add(colors, UiKit.caps(Fmt.t("Main color")))
	OsUi.add(colors, _swatches(os, draft, "primary", d.colors))
	OsUi.add(colors, UiKit.caps(Fmt.t("Accent color")))
	OsUi.add(colors, _swatches(os, draft, "secondary", d.colors))
	left.add_child(colors)

	var buttons := UiKit.hbox(12)
	var save := UiKit.button(Fmt.t("Save brand"), &"ok", "check", 48)
	save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save.pressed.connect(func() -> void:
		var c := AppCommands.set_brand(String(draft.company), String(draft.family), int(draft.primary), int(draft.secondary))
		if os.run(c, Fmt.t("Rebranded! The sign painter is on the way.")):
			os.state.erase(DRAFT))
	buttons.add_child(save)
	var reset := UiKit.button(Fmt.t("Discard"), &"secondary", "close", 48)
	reset.disabled = not changed
	reset.pressed.connect(func() -> void:
		os.set_state(DRAFT, {}))
	buttons.add_child(reset)
	left.add_child(buttons)
	return root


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
static func _swatches(os: Control, draft: Dictionary, key: String, colors: Array) -> Control:
	var h := HFlowContainer.new()
	h.add_theme_constant_override("h_separation", 8)
	h.add_theme_constant_override("v_separation", 8)
	var other := "secondary" if key == "primary" else "primary"
	for i in colors.size():
		var sel := int(draft[key]) == i
		var taken := int(draft[other]) == i
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(44, 44)
		p.add_theme_stylebox_override("panel", UiKit.box(colors[i], 12, 4 if sel else 2,
			UiKit.CORAL if sel else UiKit.INK, 0, 0))
		p.tooltip_text = Fmt.t("Used as the other color") if taken else ""
		if taken:
			p.modulate.a = 0.35
		elif not sel:
			var idx := i
			var base: StyleBoxFlat = p.get_theme_stylebox("panel")
			var hover: StyleBoxFlat = base.duplicate()
			hover.set_border_width_all(4)
			p.mouse_filter = Control.MOUSE_FILTER_STOP
			p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			p.mouse_entered.connect(func() -> void:
				p.add_theme_stylebox_override("panel", hover)
				Sfx.play("ui_hover", null, -22.0))
			p.mouse_exited.connect(func() -> void: p.add_theme_stylebox_override("panel", base))
			p.gui_input.connect(func(e: InputEvent) -> void:
				if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
					Sfx.play("ui_click", null, -10.0)
					draft[key] = idx
					os.set_state(DRAFT, draft))
		if sel:
			var c := CenterContainer.new()
			c.add_child(UiKit.icon("check", 20, UiKit.INK if colors[i].get_luminance() > 0.55 else UiKit.PAPER))
			p.add_child(c)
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
	var p := PanelContainer.new()
	var h := UiKit.hbox(12)
	var logo := _logo(draft, 48)
	h.add_child(logo)
	var l := UiKit.title("", 22)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(l)
	p.add_child(h)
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


static func _set_pill_text(p: PanelContainer, text: String) -> void:
	for l in p.find_children("*", "Label", true, false):
		(l as Label).text = text
		return


## Entwurf als Brand (ungültige Teile fallen auf den Standard zurück), nur für die Vorschau.
static func _brand_of(draft: Dictionary) -> Brand:
	var b := Brand.new()
	b.load_dict({"company": draft.company, "family": draft.family, "primary": draft.primary,
		"secondary": draft.secondary})
	return b
