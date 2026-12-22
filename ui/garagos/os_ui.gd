class_name OsUi
extends RefCounted
## Bausteine, die mehrere GaragOS-Apps teilen: Abschnitte, Filter-Chips, Tabellen, Leerzustände.

## Hardware-Typ aus dem Katalog: Icon und Kachelfarbe
const HARDWARE := {
	&"gpu": ["gpu", UiKit.LILAC_BG], &"server": ["server", UiKit.SKY_BG],
	&"fan": ["fan", UiKit.MINT_BG], &"ac": ["air-conditioner", UiKit.MINT_BG],
	&"boost": ["laughing-gas", UiKit.BUTTER_BG],
	&"turnkey": ["turnkey-rack", UiKit.SKY_BG],
}
const OTHER_HARDWARE := ["package", UiKit.BUTTER_BG]


## Karte mit Schatten, die ihre Zelle füllt, Inhalt untereinander
static func sheet(children: Array, sep := 10, pad := 16, bg := UiKit.PAPER) -> PanelContainer:
	var p := UiKit.panel(bg, 18, 6, pad)
	p.add_child(UiKit.vbox(sep, children))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p


## Abschnitt mit Kopf (Icon, Titel, optional rechts etwas) und Inhalt; mehr mit add() anhängen.
static func section(icon_name: String, text: String, right_part: Control = null, children: Array = []) -> PanelContainer:
	return sheet([UiKit.card_head(icon_name, text, right_part)] + children, 12, 18)


static func add(section_panel: PanelContainer, c: Control) -> Control:
	section_panel.get_child(0).add_child(c)
	return c


static func grid(cols: int, sep := 14, children: Array = []) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", sep)
	g.add_theme_constant_override("v_separation", sep)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiKit.add_all(g, children)
	return g


## Spalte mit fester Breite (0 = füllt den Rest)
static func column(width := 0, sep := 16, children: Array = []) -> VBoxContainer:
	var v := UiKit.vbox(sep, children)
	if width > 0:
		v.custom_minimum_size.x = width
	else:
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v


## Filter-Chips: filters = [[id, Text], …], counts = id → Anzahl
static func chips(filters: Array, counts: Dictionary, current: StringName, on_pick: Callable, os: Control = null) -> HBoxContainer:
	var h := UiKit.hbox(8)
	for f: Array in filters:
		var b := UiKit.button("%s  %d" % [Fmt.t(f[1]), int(counts.get(f[0], 0))],
			&"night" if f[0] == current else &"secondary", "", 34, on_pick.bind(f[0]))
		h.add_child(b)
		if os:
			os.mark(StringName("filter:%s" % f[0]), b)
	return h


## Tabellenzeile mit festen Spaltenbreiten (0 = dehnt sich)
static func row(cells: Array, widths: Array, bg := Color(0, 0, 0, 0), pad := 10) -> PanelContainer:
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
	return UiKit.framed(UiKit.insets(UiKit.box(bg, 10, 0), pad, 6), h)


## Rechtsbündiges Label (Beträge in Tabellen)
static func right(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l


## Gestrichelter Leerzustand mit Icon, Text und optionalem Knopf
static func empty(icon_name: String, text: String, action: Control = null) -> PanelContainer:
	var ic := UiKit.icon(icon_name, 40, Color(1, 1, 1, 0.7))
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var l := UiKit.para(text, 15)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if action:
		action.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var v := UiKit.vbox(10, [ic, l, action])
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var d := UiKit.dashed(24)
	d.add_child(v)
	d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return d


## Klickbare Karte: ganze Fläche reagiert, mit Hover-Rand und Klang.
static func clickable(p: PanelContainer, on_click: Callable, selected := false) -> PanelContainer:
	var base: StyleBoxFlat = p.get_theme_stylebox("panel").duplicate()
	if selected:
		base.set_border_width_all(2)
		base.border_color = UiKit.INK
		base.bg_color = UiKit.LILAC_BG
	p.add_theme_stylebox_override("panel", base)
	var hover: StyleBoxFlat = base.duplicate()
	if not selected:
		hover.bg_color = base.bg_color.lerp(UiKit.CREAM, 0.6)
	hover.set_border_width_all(2)
	hover.border_color = UiKit.INK
	return pressable(p, hover, on_click)


## Macht eine Fläche zum Knopf: eigenes Aussehen unter der Maus, Klang und Klick.
static func pressable(p: PanelContainer, hover: StyleBox, on_click: Callable) -> PanelContainer:
	var base := p.get_theme_stylebox("panel")
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	p.mouse_entered.connect(func() -> void:
		p.add_theme_stylebox_override("panel", hover)
		Sfx.play("ui_hover", null, -22.0))
	p.mouse_exited.connect(func() -> void: p.add_theme_stylebox_override("panel", base))
	p.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			Sfx.play("ui_click", null, -10.0)
			on_click.call())
	return p


## Solange jemand den Regler zieht, baut GaragOS nichts neu auf; beim Loslassen läuft on_release.
static func hold_while_dragging(os: Control, sl: Slider, on_release: Callable) -> void:
	sl.drag_started.connect(func() -> void: os.hold += 1)
	sl.drag_ended.connect(func(_changed: bool) -> void:
		os.hold = maxi(os.hold - 1, 0)
		Sfx.play("ui_toggle", null, -8.0)
		on_release.call())


## Kennzahl in einer kleinen Kachel (Großbuchstaben-Überschrift, Zahl darunter)
static func figure(caption: String, value: String, size := 20, bg := UiKit.CREAM) -> PanelContainer:
	var c := UiKit.card(bg, 12, 2, 10)
	c.add_child(UiKit.vbox(2, [UiKit.caps(caption), UiKit.mono(value, size)]))
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


## Icon zum Hardware-Typ aus dem Katalog
static func kind_icon(kind: StringName) -> String:
	return HARDWARE.get(kind, OTHER_HARDWARE)[0]


static func kind_bg(kind: StringName) -> Color:
	return HARDWARE.get(kind, OTHER_HARDWARE)[1]
