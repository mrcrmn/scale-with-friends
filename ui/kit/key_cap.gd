class_name KeyCap
extends PanelContainer
## Eine Tastenkappe: die Beschriftung in einem Kästchen oder, mit dem PlayStation-Pad in der Hand, das
## Icon der Taste ohne Kästchen. Als Control für Karten und Listen, mit paint() für alles, was selbst
## zeichnet. Welche Taste das ist, sagt KeyText.

const TALL := 2.0                ## Höhe von Icon und Kästchen, in Schriftgrößen
const LEAST := 28.0

var key := ""
var font_size := 14


## follows = key ist eine Taste der Tastatur, wird übersetzt und wechselt mit dem Gerät.
func _init(of_key: String, fs := 14, follows := true) -> void:
	key = of_key
	font_size = fs
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if follows:
		add_to_group(KeyText.GROUP)
		refresh_keys()
	else:
		show_sign(key)


func refresh_keys() -> void:
	show_sign(KeyText.cap(key))


## Zeigt eine fertige Beschriftung oder das Zeichen eines Icons.
func show_sign(text: String) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var icon := PadMap.icon_at(text)
	if icon != "":
		add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		add_child(UiKit.icon(icon, int(font_size * TALL)))
	else:
		add_theme_stylebox_override("panel", UiKit.insets(UiKit.box(UiKit.PAPER, 7, 2, UiKit.INK, 3), 7, 1))
		var l := UiKit.label(text, font_size, UiKit.INK, &"bold")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size.x = font_size
		add_child(l)
	for c: Control in get_children():
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE


## Breite einer gezeichneten Kappe
static func wide(text: String, fs := 14, least := LEAST) -> float:
	if PadMap.icon_at(text) != "":
		return fs * TALL
	return maxf(UiKit.font(&"bold").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 16.0, least)


## Zeichnet das Icon der Taste mit der Mitte bei mid. false = es gibt keins, dann ist ein Kästchen dran.
## Mit hellem Rand, weil der Grund dunkel sein kann (Welt, Pult); down = gedrückt.
static func paint_icon(c: CanvasItem, mid: Vector2, text: String, fs := 14, down := false) -> bool:
	var icon := PadMap.icon_at(text)
	if icon == "":
		return false
	var px := int(fs * TALL)
	var at := (mid - Vector2.ONE * px * 0.5 + (Vector2(0, 2) if down else Vector2.ZERO)).round()
	c.draw_texture_rect(UiKit.icon_tex(icon, px, true), Rect2(at, Vector2.ONE * px), false, UiKit.BUTTER if down else Color.WHITE)
	return true
