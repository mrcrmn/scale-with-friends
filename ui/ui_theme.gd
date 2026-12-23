class_name UiTheme
## Gemeinsames UI-Theme: runde Ecken, Pastell, dunkle Tinte.

static var _theme: Theme


static func make() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font_size = 20
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.fallbacks = [UiKit.symbols(), UiKit.pad_icons()]   # Tasten des Gamepads
	t.default_font = font
	t.set_color("font_color", "Label", Palette.INK)
	t.set_color("font_color", "Button", Palette.INK)
	t.set_color("font_hover_color", "Button", Palette.INK)
	t.set_color("font_pressed_color", "Button", Palette.INK)
	t.set_color("font_focus_color", "Button", Palette.INK)
	t.set_color("font_color", "LineEdit", Palette.INK)
	t.set_stylebox("panel", "PanelContainer", box(Palette.WHITE, 28, 28))
	t.set_stylebox("normal", "Button", box(Palette.SHOP, 18, 10))
	t.set_stylebox("hover", "Button", box(Palette.SHOP.lightened(0.2), 18, 10))
	t.set_stylebox("pressed", "Button", box(Palette.SHOP.darkened(0.15), 18, 10))
	t.set_stylebox("focus", "Button", box(Color(0, 0, 0, 0), 18, 10, Palette.SHOP_SIGN))
	t.set_stylebox("normal", "LineEdit", box(Palette.CREAM, 14, 10))
	t.set_stylebox("focus", "LineEdit", box(Color(0, 0, 0, 0), 14, 10, Palette.SHOP))
	_theme = t
	return t


static func box(color: Color, radius := 16, pad := 12, border := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	s.anti_aliasing = true
	if border.a > 0.0:
		s.set_border_width_all(3)
		s.border_color = border
	return s
