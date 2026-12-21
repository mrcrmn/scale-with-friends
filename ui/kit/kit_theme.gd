class_name KitTheme
extends RefCounted
## Baut das Godot-Theme zum UiKit: Schriften, Knöpfe, Schieberegler, Scrollleiste, Eingabefelder.
## Geholt wird es über UiKit.theme(), das es nur einmal bauen lässt.


static func build() -> Theme:
	var t := Theme.new()
	t.default_font = UiKit.font(&"body")
	t.default_font_size = 16
	for c: String in ["Label", "Button", "CheckBox", "LinkButton", "RichTextLabel"]:
		t.set_color("font_color", c, UiKit.INK)
	t.set_color("default_color", "RichTextLabel", UiKit.INK)
	t.set_stylebox("panel", "PanelContainer", UiKit.panel_box(UiKit.PAPER))
	t.set_stylebox("panel", "Panel", StyleBoxEmpty.new())
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	t.set_stylebox("panel", "TooltipPanel", UiKit.box(UiKit.INK, 10, 0))
	t.set_color("font_color", "TooltipLabel", UiKit.PAPER)
	t.set_constant("separation", "HBoxContainer", 8)
	t.set_constant("separation", "VBoxContainer", 8)
	_button(t)
	_slider(t)
	_scroll_bar(t)
	_line_edit(t)
	return t


static func _button(t: Theme) -> void:
	var kind: Array = UiKit.KINDS[&"secondary"]
	for st: String in UiKit.BUTTON_STATES + ["focus"]:
		t.set_stylebox(st, "Button", UiKit.button_box(st, kind[0]))
	for c: String in UiKit.BUTTON_COLORS:
		t.set_color(c, "Button", kind[1])
	t.set_color("font_disabled_color", "Button", UiKit.SOFT)
	t.set_font("font", "Button", UiKit.font(&"bold"))
	t.set_font_size("font_size", "Button", 16)
	t.set_constant("h_separation", "Button", 8)
	t.set_constant("icon_max_width", "Button", 22)


## Schieberegler: cremefarbene Spur, runder Griff
static func _slider(t: Theme) -> void:
	t.set_stylebox("slider", "HSlider", UiKit.insets(UiKit.box(UiKit.CREAM, 999), 12, 5))
	var fill := UiKit.insets(UiKit.box(UiKit.CORAL, 999), 12, 5)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_icon("grabber", "HSlider", _knob(22, UiKit.PAPER))
	t.set_icon("grabber_highlight", "HSlider", _knob(24, UiKit.PAPER))
	t.set_icon("grabber_disabled", "HSlider", _knob(22, UiKit.CREAM))
	t.set_constant("center_grabber", "HSlider", 1)


## Schmale Scrollleiste
static func _scroll_bar(t: Theme) -> void:
	t.set_stylebox("grabber", "VScrollBar", UiKit.insets(UiKit.box(Color(UiKit.INK, 0.25), 999, 0), 3, 12))
	t.set_stylebox("grabber_highlight", "VScrollBar", UiKit.box(Color(UiKit.INK, 0.4), 999, 0))
	t.set_stylebox("grabber_pressed", "VScrollBar", UiKit.box(Color(UiKit.INK, 0.5), 999, 0))
	var track := StyleBoxEmpty.new()
	track.content_margin_left = 6
	t.set_stylebox("scroll", "VScrollBar", track)


## Eingabefelder: cremefarben, beim Tippen weiß mit Koralle-Rand
static func _line_edit(t: Theme) -> void:
	t.set_stylebox("normal", "LineEdit", UiKit.insets(UiKit.box(UiKit.CREAM, 12), 12, 10))
	t.set_stylebox("focus", "LineEdit", UiKit.insets(UiKit.box(UiKit.PAPER, 12, 3, UiKit.CORAL), 12, 10))
	t.set_stylebox("read_only", "LineEdit", UiKit.box(UiKit.SAND, 12, 2, UiKit.SOFT))
	t.set_color("font_color", "LineEdit", UiKit.INK)
	t.set_color("font_placeholder_color", "LineEdit", Color(UiKit.SOFT, 0.7))
	t.set_color("caret_color", "LineEdit", UiKit.CORAL)
	t.set_color("selection_color", "LineEdit", Color(UiKit.LILAC, 0.6))
	t.set_font_size("font_size", "LineEdit", 18)


## Runder Griff für Schieberegler
static func _knob(size: int, color: Color) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var r := (size - 1) / 2.0
	for y in size:
		for x in size:
			var d := Vector2(x - r, y - r).length()
			var col := Color(0, 0, 0, 0)
			if d <= r:
				col = UiKit.INK if d > r - 2.2 else color
				col.a = clampf(r - d + 0.5, 0.0, 1.0)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)
