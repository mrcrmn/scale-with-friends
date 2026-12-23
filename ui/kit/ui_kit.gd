class_name UiKit
extends RefCounted
## Design-System „Soft Toy Tech UI“ als Godot-Bausteine (Laptop, Telefon, später Menüs).
## Farben und Maße stammen aus dem UI-Entwurf: 2 px Tintenrand, harte Schatten, runde Ecken.
## Alle Bausteine sind statische Fabriken; sichtbare Texte kommen schon übersetzt herein.

# --- Farben ---------------------------------------------------------------------
const INK := Color("2b2838")
const SOFT := Color("5d5870")
const PAPER := Color("fffaf2")
const CREAM := Color("f7ecd9")
const SAND := Color("ecdcc0")
const CORAL := Color("ff7f61")
const LILAC := Color("b8a5f4")
const MINT := Color("6fd6a8")
const BUTTER := Color("ffd65c")
const ALARM := Color("ff7a70")
const RED := Color("b83a3a")
const SKY := Color("8ccbf0")
const BLUE := Color("3f86b8")
const GREEN := Color("2f7d57")
const NIGHT := Color("1d1e33")
const NIGHT2 := Color("2a2c4a")
const NIGHT3 := Color("3b3e66")
const NEON := Color("6cffb0")
const MUTE := Color("c9c6e0")
const MINT_BG := Color("dcf5e9")
const BUTTER_BG := Color("fff0bf")
const ALARM_BG := Color("ffe1dc")
const SKY_BG := Color("e1f1fb")
const LILAC_BG := Color("ebe5fd")
const CORAL_BG := Color("ffe3da")
const BLOBS: Array[Color] = [Color("ff9aa2"), Color("8fd8d2"), Color("b5a6f0"), Color("ffd28a")]

## Tonfarben: Hintergrund und Füllung
const TONES := {
	&"ok": [MINT_BG, MINT], &"warn": [BUTTER_BG, BUTTER], &"alarm": [ALARM_BG, ALARM],
	&"info": [SKY_BG, SKY], &"neutral": [PAPER, CREAM], &"lilac": [LILAC_BG, LILAC],
	&"coral": [CORAL_BG, CORAL], &"cream": [CREAM, SAND],
}

## Button-Arten: Hintergrund, Schrift
const KINDS := {
	&"primary": [CORAL, INK], &"secondary": [PAPER, INK], &"ok": [MINT, INK],
	&"danger": [ALARM, INK], &"lilac": [LILAC, INK], &"butter": [BUTTER, INK],
	&"ghost": [Color(0, 0, 0, 0), INK], &"night": [NIGHT3, PAPER],
}

## Zustände und Schriftfarben, die ein Knopf im Theme kennt
const BUTTON_STATES: Array[String] = ["normal", "hover", "pressed", "disabled"]
const BUTTON_COLORS: Array[String] = ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color",
	"font_hover_pressed_color"]

const ICON_DIR := "res://assets/ui/icons/%s.svg"
const ICON_PX := 24             ## Kantenlänge, in der die Icons gezeichnet sind

# Gezeichnete Bausteine
const Bar := preload("res://ui/kit/bar.gd")
const DashedFrame := preload("res://ui/kit/dashed_frame.gd")
const Toggle := preload("res://ui/kit/toggle.gd")
const BlobFace := preload("res://ui/kit/blob_face.gd")
const BlobButton := preload("res://ui/kit/blob_button.gd")

static var _theme: Theme
static var _fonts := {}
static var _icons := {}
static var _pad_icons: FontFile


# --- Schriften --------------------------------------------------------------------
## Fredoka (Titel), Nunito (Text) und JetBrains Mono (Zahlen) als variable Schriften
## (OFL, assets/fonts). Die Stärke kommt über die wght-Achse; Kursiv wird schräg gestellt.

const FONT_FILES := {
	&"title": "res://assets/fonts/Fredoka.ttf",
	&"mono": "res://assets/fonts/JetBrainsMono.ttf",
	&"body": "res://assets/fonts/Nunito.ttf",
}
const FONT_WEIGHTS := {&"title": 600, &"mono": 600, &"bold": 800, &"italic": 600, &"body": 600}

static func font(kind := &"body") -> Font:
	if _fonts.has(kind):
		return _fonts[kind]
	var file: String = FONT_FILES.get(kind, FONT_FILES[&"body"])
	var base: FontFile = load(file)
	base.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	base.fallbacks = [ThemeDB.fallback_font, pad_icons()] if kind == &"mono" else [ThemeDB.fallback_font, symbols(), pad_icons()]
	var f := FontVariation.new()
	f.base_font = base
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): FONT_WEIGHTS.get(kind, 600)}
	if kind == &"italic":
		f.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.2, 1), Vector2.ZERO)
	_fonts[kind] = f
	return f


## Schrift für Zeichen, die den anderen fehlen: Pfeile und ✕ ◯ □ △ stehen in JetBrains Mono.
static func symbols() -> Font:
	return load(FONT_FILES[&"mono"])


## Icons der PlayStation-Tasten als Schrift, damit sie in jedem Text stehen können (PadFont).
static func pad_icons() -> Font:
	if _pad_icons == null:
		var sources: Array[String] = []
		for icon in PadMap.all_icons():
			sources.append((load(ICON_DIR % icon) as DPITexture).get_source())
		_pad_icons = PadFont.build(sources)
	return _pad_icons


## Das Theme für alle Oberflächen (einmal gebaut, siehe KitTheme)
static func theme() -> Theme:
	if _theme == null:
		_theme = KitTheme.build()
	return _theme


# --- StyleBoxen -------------------------------------------------------------------

## Fläche mit Tintenrand und optionalem harten Schatten nach unten.
static func box(bg: Color, radius := 14, border := 2, border_color := INK, shadow := 0, pad := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.set_border_width_all(border)
	s.border_color = border_color
	s.set_content_margin_all(pad)
	s.anti_aliasing = true
	s.corner_detail = 10
	if shadow > 0:
		s.shadow_color = INK
		s.shadow_size = 1
		s.shadow_offset = Vector2(0, shadow - 1)
	return s


## Setzt die Innenabstände einer Fläche: x links und rechts, y oben und unten.
static func insets(s: StyleBoxFlat, x: float, y: float) -> StyleBoxFlat:
	s.content_margin_left = x
	s.content_margin_right = x
	s.content_margin_top = y
	s.content_margin_bottom = y
	return s


static func panel_box(bg := PAPER, radius := 18, shadow := 6, pad := 16) -> StyleBoxFlat:
	return box(bg, radius, 2, INK, shadow, pad)


static func button_box(state: String, bg: Color, radius := 14) -> StyleBoxFlat:
	var solid := bg.a > 0.0
	var s: StyleBoxFlat
	match state:
		"hover":
			s = box(bg.lightened(0.12) if solid else Color(INK, 0.06), radius, 2, INK, 4 if solid else 0)
		"pressed":
			s = box(bg.darkened(0.06) if solid else Color(INK, 0.1), radius, 2, INK, 1 if solid else 0)
		"disabled":
			s = box(CREAM, radius, 2, Color(SOFT, 0.6))
		"focus":
			s = box(Color(0, 0, 0, 0), radius, 3, BLUE)
			s.set_expand_margin_all(3)
		_:
			s = box(bg, radius, 2, INK if solid else Color(0, 0, 0, 0), 4 if solid else 0)
	insets(s, 16, 9)
	if state == "pressed":
		s.content_margin_top += 3
	return s


## Nimmt einem Knopf jede eigene Fläche; was man sieht, zeichnen dann seine Kinder.
static func bare(b: Button) -> void:
	for st: String in BUTTON_STATES + ["focus", "hover_pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())


# --- Bausteine -------------------------------------------------------------------

static func label(text: String, size := 16, color := INK, kind := &"body") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(kind))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func title(text: String, size := 20, color := INK) -> Label:
	return label(text, size, color, &"title")


static func mono(text: String, size := 16, color := INK) -> Label:
	return label(text, size, color, &"mono")


## Kleine Überschrift in Großbuchstaben, z. B. „NEXT STEP“
static func caps(text: String, color := SOFT, size := 12) -> Label:
	return label(text.to_upper(), size, color, &"bold")


## Einzeiler, der den Platz in der Zeile füllt und zu Langes mit … kürzt
static func line(text: String, size := 15, color := INK, kind := &"bold") -> Label:
	var l := label(text, size, color, kind)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## Fließtext mit Zeilenumbruch
static func para(text: String, size := 15, color := SOFT, kind := &"body") -> Label:
	var l := label(text, size, color, kind)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 40
	return l


static func icon(name: String, size := 24, tint := Color.WHITE) -> TextureRect:
	var r := TextureRect.new()
	r.texture = icon_tex(name, size)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(size, size)
	r.modulate = tint
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Icon in der Größe, in der es gezeichnet wird. Die SVGs sind als DPITexture importiert: Godot
## rastert sie passend zur echten Pixeldichte. Eine andere Zeichengröße als size würde das fertige
## Bild strecken und unscharf machen.
## rim = heller Rand für dunklen Grund, nur für die Tasten des Gamepads (PadFont.rimmed).
static func icon_tex(name: String, size := ICON_PX, rim := false) -> Texture2D:
	var key := "%s@%d%s" % [name, size, "+" if rim else ""]
	if _icons.has(key):
		return _icons[key]
	var path := ICON_DIR % name
	var tex: DPITexture = load(path) if ResourceLoader.exists(path) else null
	if tex and (size != ICON_PX or rim):
		tex = DPITexture.create_from_string(PadFont.rimmed(tex.get_source()) if rim else tex.get_source(), float(size) / ICON_PX)
	_icons[key] = tex
	return tex


## on_press läuft nach dem Klang aus juice().
static func button(text: String, kind := &"secondary", icon_name := "", min_h := 44, on_press := Callable()) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size.y = min_h
	recolor(b, kind)
	var small := min_h < 40
	if icon_name != "":
		var px := 18 if small else 22
		b.icon = icon_tex(icon_name, px)
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", px)
	juice(b, &"ui_cash" if kind == &"ok" else &"ui_click")
	if on_press.is_valid():
		b.pressed.connect(on_press)
	return b


## Gibt einem Knopf die Farben einer Art, auch nachträglich (Auswahl aus mehreren).
static func recolor(b: Button, kind: StringName) -> void:
	var colors: Array = KINDS.get(kind, KINDS[&"secondary"])
	var small := b.custom_minimum_size.y < 40.0
	for st: String in BUTTON_STATES:
		var s := button_box(st, colors[0], 10 if small else 14)
		if small:
			insets(s, 12, 5)
			s.content_margin_top += 3 if st == "pressed" else 0
		b.add_theme_stylebox_override(st, s)
	for c: String in BUTTON_COLORS:
		b.add_theme_color_override(c, colors[1])


## Gibt einen Knopf frei oder sperrt ihn; gesperrt nennt der Tooltip den Grund.
static func gate(b: Button, open: bool, why := "") -> Button:
	b.disabled = not open
	b.tooltip_text = "" if open else why
	return b


# --- Rückmeldung: Hover, Drücken, Klang ------------------------------------------

const HOVER_SCALE := 1.035
const PRESS_SCALE := 0.95

## Macht einen Button lebendig: Klang beim Überfahren und Klicken, kleine Feder-Animation,
## bei gesperrten Buttons ein kurzes Kopfschütteln mit Ablehn-Ton.
static func juice(b: BaseButton, sound := &"ui_click", hover_scale := HOVER_SCALE) -> void:
	if b.has_meta(&"juiced"):
		return
	b.set_meta(&"juiced", true)
	b.resized.connect(func() -> void: b.pivot_offset = b.size / 2.0)
	b.mouse_entered.connect(func() -> void:
		if b.disabled:
			return
		Sfx.play("ui_hover", null, -20.0)
		_spring(b, hover_scale, 0.12))
	b.mouse_exited.connect(func() -> void: _spring(b, 1.0, 0.16))
	b.button_down.connect(func() -> void: _spring(b, PRESS_SCALE, 0.06))
	b.button_up.connect(func() -> void:
		_spring(b, hover_scale if b.is_hovered() else 1.0, 0.35, Tween.TRANS_ELASTIC))
	if sound != &"":
		b.pressed.connect(func() -> void: Sfx.play(String(sound), null, -8.0))
	b.gui_input.connect(func(ev: InputEvent) -> void:
		if b.disabled and ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			deny(b))


## Kopfschütteln mit Ablehn-Ton (gesperrter Button, ungültige Eingabe)
static func deny(c: Control) -> void:
	Sfx.play("ui_deny", null, -10.0)
	if not c.is_inside_tree():
		return
	var x := c.position.x
	var tw := c.create_tween()
	for dx: float in [6.0, -5.0, 3.0, -2.0, 0.0]:
		tw.tween_property(c, "position:x", x + dx, 0.04)


static func _spring(c: Control, target: float, time: float, trans := Tween.TRANS_BACK) -> void:
	if not c.is_inside_tree():
		c.scale = Vector2.ONE * target
		return
	var old: Tween = c.get_meta(&"spring") if c.has_meta(&"spring") else null
	if old and old.is_valid():
		old.kill()
	var tw := c.create_tween().set_trans(trans).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE * target, time)
	c.set_meta(&"spring", tw)


## Panel mit Rand und hartem Schatten
static func panel(bg := PAPER, radius := 18, shadow := 6, pad := 16) -> PanelContainer:
	return framed(panel_box(bg, radius, shadow, pad))


## Fläche ohne Schatten, z. B. Hinweiskästen und Kacheln
static func card(bg := CREAM, radius := 14, border := 2, pad := 12) -> PanelContainer:
	return framed(box(bg, radius, border, INK, 0, pad))


## PanelContainer mit dieser Fläche, optional gleich mit Inhalt
static func framed(s: StyleBox, child: Control = null) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", s)
	if child:
		p.add_child(child)
	return p


## Hängt child in den Behälter und gibt den Behälter zurück (zum Verschachteln in einem Ausdruck).
static func put(container: Control, child: Control) -> Control:
	container.add_child(child)
	return container


## Gestrichelte Leer-Fläche (z. B. „Buy GPU“ oder leere Zustände)
static func dashed(pad := 14) -> PanelContainer:
	var s := StyleBoxEmpty.new()
	s.set_content_margin_all(pad)
	var d := DashedFrame.new()
	d.pad = pad
	d.set_anchors_preset(Control.PRESET_FULL_RECT)
	d.show_behind_parent = true
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return framed(s, d)


## Pill mit Ton, optional mit Icon: Statusanzeigen in der Topbar und auf Karten
static func pill(text: String, tone := &"neutral", icon_name := "", size := 14, mono_font := false) -> PanelContainer:
	var bg: Color = PAPER if tone == &"neutral" else tone_of(tone)[1]
	return _chip(insets(box(bg, 999), 12, 4), icon(icon_name, size + 4) if icon_name != "" else null,
		label(text, size, INK, &"mono" if mono_font else &"bold"), 6)


## Kleiner Status-Tag
static func tag(text: String, tone := &"neutral", icon_name := "") -> PanelContainer:
	var p := _chip(insets(box(tone_of(tone)[1], 8), 8, 1), icon(icon_name, 14) if icon_name != "" else null,
		label(text, 13, INK, &"bold"), 4)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


static func _chip(s: StyleBoxFlat, ic: Control, text: Label, sep: int) -> PanelContainer:
	var p := framed(s, hbox(sep, [ic, text]))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## Zähler-Badge (coral) für App-Icons
static func badge(n: int) -> PanelContainer:
	var l := mono("", 12, PAPER)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = 10
	var p := framed(insets(box(CORAL, 999), 5, 0), l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_badge(p, n)
	return p


static func set_badge(p: PanelContainer, n: int) -> void:
	(p.get_child(0) as Label).text = str(n) if n < 100 else "99+"


## Icon in farbiger Kachel (App-Icons, Listen)
static func icon_tile(name: String, bg: Color, size := 40, radius := 12) -> PanelContainer:
	var ic := icon(name, int(size * 0.62))
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var p := framed(box(bg, radius, 2, INK, 0, 0), ic)
	p.custom_minimum_size = Vector2(size, size)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


## Dehnt ein Element waagerecht auf den freien Platz.
static func expand(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


static func bar(fraction: float, fill := MINT, height := 14, marks: Array = []) -> UiKit.Bar:
	var b := Bar.new()
	b.fraction = fraction
	b.fill = fill
	b.marks = marks
	b.custom_minimum_size = Vector2(40, height)
	return b


## Balken in einer Zeile neben Text: füllt die Breite, sitzt senkrecht mittig.
static func row_bar(fraction: float, fill := MINT, height := 10) -> UiKit.Bar:
	var b := bar(fraction, fill, height)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


## Ampelfarbe eines Werts: ab high Mint, ab mid Butter, darunter Alarm.
static func traffic(value: float, high: float, mid: float) -> Color:
	return MINT if value >= high else (BUTTER if value >= mid else ALARM)


## Füllfarbe einer Auslastung: über mid Butter, über high Alarm.
static func load_color(value: float, mid: float, high: float) -> Color:
	return ALARM if value > high else (BUTTER if value > mid else SKY)


static func hspace(w := 0) -> Control:
	var c := Control.new()
	c.custom_minimum_size.x = w
	if w == 0:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func vspace(h := 0) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	if h == 0:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Zeile bzw. Spalte mit Abstand und Inhalt. null in der Liste wird übersprungen; so lassen
## sich Teile mit „x if bedingung else null“ weglassen.
static func hbox(sep := 8, children: Array = []) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	add_all(h, children)
	return h


static func vbox(sep := 8, children: Array = []) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	add_all(v, children)
	return v


## Reihe, die bei Platzmangel umbricht (Tags)
static func flow(sep := 6, children: Array = []) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", sep)
	f.add_theme_constant_override("v_separation", sep)
	add_all(f, children)
	return f


## Zeile mit einem Teil links und einem ganz rechts
static func spread(left: Array, right: Array, sep := 8) -> HBoxContainer:
	return hbox(sep, left + [hspace()] + right)


static func add_all(container: Control, children: Array) -> void:
	for c: Control in children:
		if c:
			container.add_child(c)


## Rand um einen Inhalt, je Seite in Pixeln
static func margin(left: int, top: int, right: int, bottom: int, child: Control = null) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", left)
	m.add_theme_constant_override("margin_top", top)
	m.add_theme_constant_override("margin_right", right)
	m.add_theme_constant_override("margin_bottom", bottom)
	add_all(m, [child])
	return m


## Trennlinie
static func rule(color := SAND) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size.y = 2
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func scroll(child: Control) -> ScrollContainer:
	var s := WheelScroll.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(child)
	return s


static func slider(value: float, min_v: float, max_v: float, step: float, color := CORAL) -> HSlider:
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step
	s.value = value
	s.scrollable = false   # sonst verstellt jedes Rollen über dem Regler unbemerkt den Wert
	s.focus_mode = Control.FOCUS_NONE
	s.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	s.custom_minimum_size.y = 26
	var f := insets(box(color, 999), 0, 5)
	s.add_theme_stylebox_override("grabber_area", f)
	s.add_theme_stylebox_override("grabber_area_highlight", f)
	return s


static func toggle(on: bool) -> Toggle:
	var t := Toggle.new()
	t.button_pressed = on
	return t


## Spiel-Logo mit Schriftzug (Menü und Ladebildschirm); gap rückt die beiden Zeilen zusammen.
static func logo_head(logo_px: int, title_px: int, gap: int, sep: int) -> HBoxContainer:
	var logo := icon("", logo_px)
	logo.texture = load("res://assets/icon/icon.svg")
	var name := title(Fmt.t("Scale with\nFriends"), title_px, PAPER)
	name.add_theme_constant_override("line_spacing", gap)
	return hbox(sep, [logo, name])


## Kopf einer Karte: Icon + Titel, optional rechts etwas
static func card_head(icon_name: String, text: String, right: Control = null, size := 20) -> HBoxContainer:
	return spread([icon(icon_name, 24) if icon_name != "" else null, title(text, size)], [right], 10)


## Kennzahl-Kachel: Icon, Überschrift, große Zahl, Unterzeile oder Tag
static func stat(icon_name: String, icon_bg: Color, caption: String, value: String, sub: Control = null, value_size := 24) -> PanelContainer:
	var p := panel(PAPER, 18, 6, 14)
	p.add_child(hbox(12, [_top_tile(icon_name, icon_bg, 44), expand(vbox(2, [caps(caption), mono(value, value_size), sub]))]))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p


## Icon-Kachel, die neben mehrzeiligem Text oben bleibt
static func _top_tile(icon_name: String, bg: Color, size: int, radius := 12) -> Control:
	if icon_name == "":
		return null
	var it := icon_tile(icon_name, bg, size, radius)
	it.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return it


## Hinweiskasten in Tonfarbe mit Icon
static func callout(icon_name: String, head: String, body: String, tone := &"info", action: Control = null) -> PanelContainer:
	var colors: Array = TONES.get(tone, TONES[&"info"])
	var p := card(colors[0], 16, 2, 14)
	if action:
		action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(hbox(12, [_top_tile(icon_name, colors[1], 40), expand(vbox(2, [
		label(head, 16, INK, &"bold") if head != "" else null,
		para(body, 14, INK) if body != "" else null])), action]))
	return p


## Hinweise auf laufende Ereignisse (Liste aus AppViews.events).
static func event_callouts(items: Array) -> Array[Control]:
	var out: Array[Control] = []
	for e: Dictionary in items:
		out.append(callout(String(e.icon), String(e.title), String(e.body), StringName(e.tone),
			tag(String(e.left_text), &"neutral", "clock")))
	return out


## Hintergrund und Füllung zu einem Ton
static func tone_of(tone: StringName) -> Array:
	return TONES.get(tone, TONES[&"neutral"])


## Ton zu Stufe aus AppViews (ok/warn/alert)
static func level_tone(level: StringName) -> StringName:
	match level:
		&"warn":
			return &"warn"
		&"alert":
			return &"alarm"
		&"info":
			return &"info"
	return &"ok"


## Füllfarbe zu einer Stufe (Balken, Punkte)
static func level_color(level: StringName) -> Color:
	return TONES[level_tone(level)][1]


static func level_icon(level: StringName) -> String:
	match level:
		&"warn":
			return "status-warn"
		&"alert", &"alarm":
			return "status-alarm"
		&"info":
			return "status-info"
	return "status-ok"
