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

const ICON_DIR := "res://assets/ui/icons/%s.svg"

static var _theme: Theme
static var _fonts := {}
static var _icons := {}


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
	base.fallbacks = [ThemeDB.fallback_font]
	var f := FontVariation.new()
	f.base_font = base
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): FONT_WEIGHTS.get(kind, 600)}
	if kind == &"italic":
		f.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.2, 1), Vector2.ZERO)
	_fonts[kind] = f
	return f


# --- Theme ------------------------------------------------------------------------

static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font(&"body")
	t.default_font_size = 16
	for c: String in ["Label", "Button", "CheckBox", "LinkButton", "RichTextLabel"]:
		t.set_color("font_color", c, INK)
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_stylebox("panel", "PanelContainer", panel_box(PAPER))
	t.set_stylebox("panel", "Panel", StyleBoxEmpty.new())
	_button_styles(t, "Button", KINDS[&"secondary"][0], INK)
	# Schieberegler: cremefarbene Spur, runder Griff
	var track := box(CREAM, 999, 2, INK)
	track.content_margin_top = 5
	track.content_margin_bottom = 5
	t.set_stylebox("slider", "HSlider", track)
	var fill := box(CORAL, 999, 2, INK)
	fill.content_margin_top = 5
	fill.content_margin_bottom = 5
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_icon("grabber", "HSlider", knob(22, PAPER))
	t.set_icon("grabber_highlight", "HSlider", knob(24, PAPER))
	t.set_icon("grabber_disabled", "HSlider", knob(22, CREAM))
	t.set_constant("center_grabber", "HSlider", 1)
	# Schmale Scrollleiste
	var bar := box(Color(INK, 0.25), 999, 0)
	bar.content_margin_left = 3
	bar.content_margin_right = 3
	t.set_stylebox("grabber", "VScrollBar", bar)
	t.set_stylebox("grabber_highlight", "VScrollBar", box(Color(INK, 0.4), 999, 0))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(Color(INK, 0.5), 999, 0))
	var sc := StyleBoxEmpty.new()
	sc.content_margin_left = 6
	t.set_stylebox("scroll", "VScrollBar", sc)
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	t.set_stylebox("panel", "TooltipPanel", box(INK, 10, 0))
	t.set_color("font_color", "TooltipLabel", PAPER)
	t.set_constant("separation", "HBoxContainer", 8)
	t.set_constant("separation", "VBoxContainer", 8)
	# Eingabefelder: cremefarben, beim Tippen weiß mit Koralle-Rand
	var field := box(CREAM, 12, 2, INK, 0, 12)
	field.content_margin_top = 10
	field.content_margin_bottom = 10
	t.set_stylebox("normal", "LineEdit", field)
	var focus := box(PAPER, 12, 3, CORAL, 0, 12)
	focus.content_margin_top = 10
	focus.content_margin_bottom = 10
	t.set_stylebox("focus", "LineEdit", focus)
	t.set_stylebox("read_only", "LineEdit", box(SAND, 12, 2, SOFT, 0, 12))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("font_placeholder_color", "LineEdit", Color(SOFT, 0.7))
	t.set_color("caret_color", "LineEdit", CORAL)
	t.set_color("selection_color", "LineEdit", Color(LILAC, 0.6))
	t.set_font_size("font_size", "LineEdit", 18)
	_theme = t
	return t


static func _button_styles(t: Theme, type: String, bg: Color, fg: Color) -> void:
	for st: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		t.set_stylebox(st, type, button_box(st, bg))
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, type, fg)
	t.set_color("font_disabled_color", type, SOFT)
	t.set_font("font", type, font(&"bold"))
	t.set_font_size("font_size", type, 16)
	t.set_constant("h_separation", type, 8)
	t.set_constant("icon_max_width", type, 22)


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


static func panel_box(bg := PAPER, radius := 18, shadow := 6, pad := 16) -> StyleBoxFlat:
	return box(bg, radius, 2, INK, shadow, pad)


static func button_box(state: String, bg: Color, radius := 14) -> StyleBoxFlat:
	var s: StyleBoxFlat
	match state:
		"hover":
			s = box(bg.lightened(0.12) if bg.a > 0.0 else Color(INK, 0.06), radius, 2, INK, 4 if bg.a > 0.0 else 0)
		"pressed":
			s = box(bg.darkened(0.06) if bg.a > 0.0 else Color(INK, 0.1), radius, 2, INK, 1 if bg.a > 0.0 else 0)
			s.content_margin_top += 3
		"disabled":
			s = box(CREAM, radius, 2, Color(SOFT, 0.6))
		"focus":
			s = box(Color(0, 0, 0, 0), radius, 3, BLUE)
			s.expand_margin_left = 3
			s.expand_margin_right = 3
			s.expand_margin_top = 3
			s.expand_margin_bottom = 3
		_:
			s = box(bg, radius, 2, INK if bg.a > 0.0 else Color(0, 0, 0, 0), 4 if bg.a > 0.0 else 0)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 9 + (3 if state == "pressed" else 0)
	s.content_margin_bottom = 9
	return s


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
	var l := label(text.to_upper(), size, color, &"bold")
	return l


## Fließtext mit Zeilenumbruch
static func para(text: String, size := 15, color := SOFT, kind := &"body") -> Label:
	var l := label(text, size, color, kind)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 40
	return l


static func icon(name: String, size := 24, tint := Color.WHITE) -> TextureRect:
	var r := TextureRect.new()
	r.texture = icon_tex(name)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(size, size)
	r.modulate = tint
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func icon_tex(name: String) -> Texture2D:
	if _icons.has(name):
		return _icons[name]
	var path := ICON_DIR % name
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_icons[name] = tex
	return tex


static func button(text: String, kind := &"secondary", icon_name := "", min_h := 44) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size.y = min_h
	var bg: Color = KINDS.get(kind, KINDS[&"secondary"])[0]
	var fg: Color = KINDS.get(kind, KINDS[&"secondary"])[1]
	var radius := 14 if min_h >= 40 else 10
	for st: String in ["normal", "hover", "pressed", "disabled"]:
		var s := button_box(st, bg, radius)
		if min_h < 40:
			s.content_margin_top -= 4
			s.content_margin_bottom -= 4
			s.content_margin_left -= 4
			s.content_margin_right -= 4
		b.add_theme_stylebox_override(st, s)
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, fg)
	if icon_name != "":
		b.icon = icon_tex(icon_name)
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 22 if min_h >= 40 else 18)
	juice(b, &"ui_cash" if kind == &"ok" else &"ui_click")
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
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", panel_box(bg, radius, shadow, pad))
	return p


## Fläche ohne Schatten, z. B. Hinweiskästen und Kacheln
static func card(bg := CREAM, radius := 14, border := 2, pad := 12) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, radius, border, INK, 0, pad))
	return p


## Gestrichelte Leer-Fläche (z. B. „Buy GPU“ oder leere Zustände)
static func dashed(pad := 14) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxEmpty.new()
	s.set_content_margin_all(pad)
	p.add_theme_stylebox_override("panel", s)
	var d := DashedFrame.new()
	d.set_anchors_preset(Control.PRESET_FULL_RECT)
	d.show_behind_parent = true
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(d)
	return p


## Pill mit Ton, optional mit Icon: Statusanzeigen in der Topbar und auf Karten
static func pill(text: String, tone := &"neutral", icon_name := "", size := 14, mono_font := false) -> PanelContainer:
	var p := PanelContainer.new()
	var bg: Color = TONES.get(tone, TONES[&"neutral"])[1] if tone != &"neutral" else PAPER
	var s := box(bg, 999, 2, INK, 0, 0)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", s)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	if icon_name != "":
		h.add_child(icon(icon_name, size + 4))
	h.add_child(label(text, size, INK, &"mono" if mono_font else &"bold"))
	p.add_child(h)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## Kleiner Status-Tag
static func tag(text: String, tone := &"neutral", icon_name := "") -> PanelContainer:
	var p := PanelContainer.new()
	var bg: Color = TONES.get(tone, TONES[&"neutral"])[1] if tone != &"neutral" else CREAM
	var s := box(bg, 8, 2, INK, 0, 0)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 1
	s.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", s)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	if icon_name != "":
		h.add_child(icon(icon_name, 14))
	h.add_child(label(text, 13, INK, &"bold"))
	p.add_child(h)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## Zähler-Badge (coral) für App-Icons
static func badge(n: int) -> PanelContainer:
	var p := PanelContainer.new()
	var s := box(CORAL, 999, 2, INK, 0, 0)
	s.content_margin_left = 5
	s.content_margin_right = 5
	p.add_theme_stylebox_override("panel", s)
	var l := mono(str(n) if n < 100 else "99+", 12, PAPER)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = 10
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## Icon in farbiger Kachel (App-Icons, Listen)
static func icon_tile(name: String, bg: Color, size := 40, radius := 12) -> PanelContainer:
	var p := PanelContainer.new()
	var s := box(bg, radius, 2, INK, 0, 0)
	p.add_theme_stylebox_override("panel", s)
	p.custom_minimum_size = Vector2(size, size)
	var ic := icon(name, int(size * 0.62))
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(ic)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


static func bar(fraction: float, fill := MINT, height := 14, marks: Array = []) -> Bar:
	var b := Bar.new()
	b.fraction = fraction
	b.fill = fill
	b.marks = marks
	b.custom_minimum_size = Vector2(40, height)
	return b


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


static func hbox(sep := 8, children: Array = []) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	for c: Control in children:
		h.add_child(c)
	return h


static func vbox(sep := 8, children: Array = []) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	for c: Control in children:
		v.add_child(c)
	return v


## Trennlinie
static func rule(color := SAND) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size.y = 2
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func scroll(child: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(child)
	return s


static func slider(value: float, min_v: float, max_v: float, step: float, fill := CORAL) -> HSlider:
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step
	s.value = value
	s.focus_mode = Control.FOCUS_NONE
	s.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	s.custom_minimum_size.y = 26
	var f := box(fill, 999, 2, INK, 0, 0)
	f.content_margin_top = 5
	f.content_margin_bottom = 5
	s.add_theme_stylebox_override("grabber_area", f)
	s.add_theme_stylebox_override("grabber_area_highlight", f)
	return s


static func toggle(on: bool) -> Toggle:
	var t := Toggle.new()
	t.button_pressed = on
	return t


## Kopf einer Karte: Icon + Titel, optional rechts etwas
static func card_head(icon_name: String, text: String, right: Control = null, size := 20) -> HBoxContainer:
	var h := hbox(10)
	if icon_name != "":
		h.add_child(icon(icon_name, 24))
	h.add_child(title(text, size))
	h.add_child(hspace())
	if right:
		h.add_child(right)
	return h


## Kennzahl-Kachel: Icon, Überschrift, große Zahl, Unterzeile oder Tag
static func stat(icon_name: String, icon_bg: Color, caption: String, value: String, sub: Control = null, value_size := 24) -> PanelContainer:
	var p := panel(PAPER, 18, 6, 14)
	var h := hbox(12)
	if icon_name != "":
		var it := icon_tile(icon_name, icon_bg, 44)
		it.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		h.add_child(it)
	var v := vbox(2)
	v.add_child(caps(caption))
	v.add_child(mono(value, value_size))
	if sub:
		v.add_child(sub)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	p.add_child(h)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p


## Hinweiskasten in Tonfarbe mit Icon
static func callout(icon_name: String, head: String, body: String, tone := &"info", action: Control = null) -> PanelContainer:
	var p := card(TONES.get(tone, TONES[&"info"])[0], 16, 2, 14)
	var h := hbox(12)
	if icon_name != "":
		var it := icon_tile(icon_name, TONES.get(tone, TONES[&"info"])[1], 40)
		it.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		h.add_child(it)
	var v := vbox(2)
	if head != "":
		v.add_child(label(head, 16, INK, &"bold"))
	if body != "":
		v.add_child(para(body, 14, INK))
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	if action:
		action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(action)
	p.add_child(h)
	return p


## Hinweise auf laufende Ereignisse (Liste aus AppViews.events).
static func event_callouts(items: Array) -> Array[Control]:
	var out: Array[Control] = []
	for e: Dictionary in items:
		out.append(callout(String(e.icon), String(e.title), String(e.body), StringName(e.tone),
			tag(String(e.left_text), &"neutral", "clock")))
	return out


## Ton zu Stufe aus AppViews (ok/warn/alert)
static func level_tone(level: StringName) -> StringName:
	match level:
		&"warn":
			return &"warn"
		&"alert":
			return &"alarm"
		&"good":
			return &"ok"
		&"info":
			return &"info"
	return &"ok"


static func level_icon(level: StringName) -> String:
	match level:
		&"warn":
			return "status-warn"
		&"alert", &"alarm":
			return "status-alarm"
		&"info":
			return "status-info"
	return "status-ok"


## Runder Griff für Schieberegler
static func knob(size: int, color: Color) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := (size - 1) / 2.0
	var r := c
	for y in size:
		for x in size:
			var d := Vector2(x - c, y - c).length()
			var col := Color(0, 0, 0, 0)
			if d <= r:
				col = INK if d > r - 2.2 else color
				col.a = clampf(r - d + 0.5, 0.0, 1.0)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


# --- Gezeichnete Bausteine --------------------------------------------------------

## Fortschrittsbalken mit Rand, optional mehreren Segmenten und Markierungen
class Bar extends Control:
	var fraction := 0.0:
		set(v):
			fraction = clampf(v, 0.0, 1.0)
			queue_redraw()
	var fill := MINT
	## Mehrere Segmente: [[Anteil, Farbe], …] statt fraction/fill
	var segments: Array = []
	## Markierungen bei Anteilen 0–1
	var marks: Array = []
	var track := CREAM

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var rad := int(size.y / 2.0)
		draw_style_box(UiKit.box(track, rad, 0, INK, 0, 0), r)
		var inner := r.grow(-2.0)
		if segments.is_empty():
			if fraction > 0.0:
				var w := maxf(inner.size.x * fraction, inner.size.y)
				draw_style_box(UiKit.box(fill, rad, 0, INK, 0, 0), Rect2(inner.position, Vector2(w, inner.size.y)))
		else:
			var x := inner.position.x
			for i in segments.size():
				var seg: Array = segments[i]
				var w := inner.size.x * clampf(float(seg[0]), 0.0, 1.0)
				if w <= 0.5:
					continue
				var sb := UiKit.box(seg[1], 0, 0, INK, 0, 0)
				if i == 0:
					sb.corner_radius_top_left = rad
					sb.corner_radius_bottom_left = rad
				if i == segments.size() - 1 or x + w >= inner.end.x - 1.0:
					sb.corner_radius_top_right = rad
					sb.corner_radius_bottom_right = rad
				draw_style_box(sb, Rect2(Vector2(x, inner.position.y), Vector2(w, inner.size.y)))
				x += w
				if i < segments.size() - 1:
					draw_line(Vector2(x, inner.position.y), Vector2(x, inner.end.y), INK, 2.0)
		for m in marks:
			var mx := inner.position.x + inner.size.x * float(m)
			draw_line(Vector2(mx, 2), Vector2(mx, size.y - 2), Color(INK, 0.35), 2.0)
		draw_style_box(UiKit.box(Color(0, 0, 0, 0), rad, 2, INK, 0, 0), r)


## Gestrichelter Rahmen
class DashedFrame extends Control:
	func _draw() -> void:
		var r := Rect2(Vector2(1, 1), size - Vector2(2, 2))
		var rad := 14.0
		var pts := PackedVector2Array()
		# Abgerundetes Rechteck als Punktfolge
		for corner in 4:
			var c: Vector2 = [r.position + Vector2(rad, rad), Vector2(r.end.x - rad, r.position.y + rad),
				r.end - Vector2(rad, rad), Vector2(r.position.x + rad, r.end.y - rad)][corner]
			for i in 7:
				var a := PI + corner * PI / 2.0 + i * PI / 12.0
				pts.append(c + Vector2(cos(a), sin(a)) * rad)
		pts.append(pts[0])
		var dash := 7.0
		var gap := 5.0
		var acc := 0.0
		var on := true
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			var len := a.distance_to(b)
			var pos := 0.0
			while pos < len:
				var step := minf((dash if on else gap) - acc, len - pos)
				if on:
					draw_line(a.lerp(b, pos / len), a.lerp(b, (pos + step) / len), SOFT, 2.0, true)
				pos += step
				acc += step
				if acc >= (dash if on else gap) - 0.01:
					acc = 0.0
					on = not on


## Kippschalter
class Toggle extends Button:
	func _init() -> void:
		toggle_mode = true
		flat = true
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(52, 30)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		toggled.connect(func(_on: bool) -> void: queue_redraw())
		UiKit.juice(self, &"ui_toggle", 1.06)
		for st: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())

	func _draw() -> void:
		var r := Rect2(Vector2(0, (size.y - 30) / 2.0), Vector2(52, 30))
		var bg := UiKit.MINT if button_pressed else UiKit.CREAM
		if disabled:
			bg = UiKit.CREAM
		draw_style_box(UiKit.box(bg, 15, 2, UiKit.INK, 0, 0), r)
		var cx := r.end.x - 15.0 if button_pressed else r.position.x + 15.0
		draw_circle(Vector2(cx, r.get_center().y), 10.0, UiKit.PAPER)
		draw_arc(Vector2(cx, r.get_center().y), 10.0, 0, TAU, 32, UiKit.INK, 2.0, true)


## Kleiner Blob (Kandidaten, Team, Telefon)
class BlobFace extends Control:
	var color := Color("8fd8d2")

	func _init(c := Color("8fd8d2"), s := 44) -> void:
		color = c
		custom_minimum_size = Vector2(s, s)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var pts := PackedVector2Array()
		# Tropfenform: oben rund, unten flach
		for i in 25:
			var a := PI + i * PI / 24.0
			pts.append(Vector2(w * 0.5 + cos(a) * w * 0.4, h * 0.5 + sin(a) * h * 0.42))
		pts.append(Vector2(w * 0.92, h * 0.92))
		pts.append(Vector2(w * 0.08, h * 0.92))
		draw_colored_polygon(pts, color)
		pts.append(pts[0])
		draw_polyline(pts, UiKit.INK, 2.0, true)
		draw_circle(Vector2(w * 0.38, h * 0.52), w * 0.045, UiKit.INK)
		draw_circle(Vector2(w * 0.62, h * 0.52), w * 0.045, UiKit.INK)
		draw_arc(Vector2(w * 0.5, h * 0.6), w * 0.08, 0.2, PI - 0.2, 10, UiKit.INK, 2.0, true)
