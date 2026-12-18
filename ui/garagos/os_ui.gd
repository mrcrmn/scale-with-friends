class_name OsUi
extends RefCounted
## Bausteine, die mehrere GaragOS-Apps teilen: Abschnitte, Filter-Chips, Tabellen, Leerzustände.


## Abschnitt mit Kopf (Icon, Titel, optional rechts etwas). Inhalt mit add() anhängen.
static func section(icon_name: String, text: String, right: Control = null, bg := UiKit.PAPER) -> PanelContainer:
	var p := UiKit.panel(bg, 18, 6, 18)
	var v := UiKit.vbox(12)
	v.add_child(UiKit.card_head(icon_name, text, right))
	p.add_child(v)
	p.set_meta(&"body", v)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p


static func add(section_panel: PanelContainer, c: Control) -> Control:
	(section_panel.get_meta(&"body") as VBoxContainer).add_child(c)
	return c


static func grid(cols: int, sep := 14) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", sep)
	g.add_theme_constant_override("v_separation", sep)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return g


## Spalte mit fester Breite (0 = füllt den Rest)
static func column(width := 0, sep := 16) -> VBoxContainer:
	var v := UiKit.vbox(sep)
	if width > 0:
		v.custom_minimum_size.x = width
	else:
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v


## Filter-Chips: options = [[id, Text, Anzahl], …]; Anzahl < 0 blendet die Zahl aus.
static func chips(options: Array, current: Variant, on_pick: Callable) -> HBoxContainer:
	var h := UiKit.hbox(8)
	for o: Array in options:
		var text := String(o[1])
		if o.size() > 2 and int(o[2]) >= 0:
			text += "  %d" % int(o[2])
		var active: bool = o[0] == current
		var b := UiKit.button(text, &"night" if active else &"secondary", "", 34)
		b.pressed.connect(on_pick.bind(o[0]))
		h.add_child(b)
	return h


## Tabellenzeile mit festen Spaltenbreiten (0 = dehnt sich)
static func row(cells: Array, widths: Array, bg := Color(0, 0, 0, 0), pad := 10) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := UiKit.box(bg, 10, 0, UiKit.INK, 0, 0)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", sb)
	var h := UiKit.hbox(12)
	for i in cells.size():
		var c: Control = cells[i]
		var w: int = widths[i] if i < widths.size() else 0
		if w > 0:
			c.custom_minimum_size.x = w
		else:
			c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if c is Label:
			(c as Label).clip_text = true
			(c as Label).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		h.add_child(c)
	p.add_child(h)
	return p


## Rechtsbündiges Label (Beträge in Tabellen)
static func right(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l


## Gestrichelter Leerzustand mit Icon, Text und optionalem Knopf
static func empty(icon_name: String, text: String, action: Control = null) -> PanelContainer:
	var d := UiKit.dashed(24)
	var v := UiKit.vbox(10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var ic := UiKit.icon(icon_name, 40)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.modulate = Color(1, 1, 1, 0.7)
	v.add_child(ic)
	var l := UiKit.para(text, 15)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	if action:
		action.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(action)
	d.add_child(v)
	d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return d


## Klickbare Karte: ganze Fläche reagiert, mit Hover-Rand und Klang.
static func clickable(p: PanelContainer, on_click: Callable, selected := false) -> PanelContainer:
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var base: StyleBoxFlat = p.get_theme_stylebox("panel").duplicate()
	if selected:
		base.border_width_left = 2
		base.border_width_right = 2
		base.border_width_top = 2
		base.border_width_bottom = 2
		base.border_color = UiKit.INK
		base.bg_color = UiKit.LILAC_BG
	p.add_theme_stylebox_override("panel", base)
	var hover: StyleBoxFlat = base.duplicate()
	hover.bg_color = base.bg_color.lerp(UiKit.CREAM, 0.6) if not selected else base.bg_color
	hover.border_width_left = 2
	hover.border_width_right = 2
	hover.border_width_top = 2
	hover.border_width_bottom = 2
	hover.border_color = UiKit.INK
	p.mouse_entered.connect(func() -> void:
		p.add_theme_stylebox_override("panel", hover)
		Sfx.play("ui_hover", null, -22.0))
	p.mouse_exited.connect(func() -> void: p.add_theme_stylebox_override("panel", base))
	p.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			Sfx.play("ui_click", null, -10.0)
			on_click.call())
	return p


## Kennzahl in einer kleinen Kachel (Großbuchstaben-Überschrift, Zahl darunter)
static func figure(caption: String, value: String, size := 20, bg := UiKit.CREAM) -> PanelContainer:
	var c := UiKit.card(bg, 12, 2, 10)
	var v := UiKit.vbox(2)
	v.add_child(UiKit.caps(caption))
	v.add_child(UiKit.mono(value, size))
	c.add_child(v)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


## Icon zum Hardware-Typ aus dem Katalog
static func kind_icon(kind: StringName) -> String:
	match kind:
		&"gpu":
			return "gpu"
		&"server":
			return "server"
		&"fan":
			return "fan"
		&"ac":
			return "air-conditioner"
	return "package"


static func kind_bg(kind: StringName) -> Color:
	match kind:
		&"gpu":
			return UiKit.LILAC_BG
		&"server":
			return UiKit.SKY_BG
		&"fan", &"ac":
			return UiKit.MINT_BG
	return UiKit.BUTTER_BG
