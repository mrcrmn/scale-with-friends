class_name GamePanel
extends Control
## Bausteine für die Anzeigen von „Rolling Release“ und „Full Stack“: Ansage in der Mitte, Tastenhilfe
## unten, runde Uhr, Schilder und Text. Was drinsteht, zeichnet das Spiel.

const SAY_S := 3.2

var _say := ""
var _say_color := UiKit.PAPER
var _say_t := 0.0
var _shake := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


## Soll sie gerade zu sehen sein?
func _wanted() -> bool:
	return false


func _process(delta: float) -> void:
	_say_t = maxf(0.0, _say_t - delta)
	_shake = maxf(0.0, _shake - delta)
	var show_it := _wanted()
	if show_it or visible:
		visible = show_it
		queue_redraw()


func tell(text: String, color := UiKit.PAPER, seconds := SAY_S, shaky := false) -> void:
	_say = text
	_say_color = color
	_say_t = seconds
	_shake = 0.3 if shaky else 0.0


func draw_say(at: Vector2) -> void:
	if _say_t > 0.0 and _say != "":
		pill(_say, at + Vector2(sin(_shake * 60.0) * _shake * 18.0, 0.0), 19, _say_color, minf(_say_t * 3.0, 1.0))


func card(r: Rect2, color := UiKit.PAPER, rim := 2, radius := 16) -> void:
	draw_style_box(UiKit.box(Color(color, 0.95), radius, rim, UiKit.INK, 4, 0), r)


func pill(line: String, at: Vector2, fs: int, color := UiKit.PAPER, alpha := 1.0) -> void:
	var font := UiKit.font(&"bold")
	line = KeyText.show(line)
	var w := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 30.0
	while w > size.x - 24.0 and fs > 10:
		fs -= 1
		w = font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 30.0
	var h := fs + 16.0
	draw_style_box(UiKit.box(Color(color, 0.95 * alpha), 14, 2, Color(UiKit.INK, alpha), 3 if alpha > 0.9 else 0, 0), Rect2(at - Vector2(w, h) * 0.5, Vector2(w, h)))
	text(font, line, at + Vector2(0, fs * 0.36), fs, Color(UiKit.INK, alpha))


## Mittig um at.
func text(font: Font, line: String, at: Vector2, fs: int, color := UiKit.INK) -> void:
	var w := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, at - Vector2(w * 0.5, 0), line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


## Linksbündig (right: rechtsbündig bis at), wird kleiner, bis es in room passt.
func text_in(font: Font, line: String, at: Vector2, fs: int, room: float, color := UiKit.INK, right := false) -> void:
	while fs > 10 and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs -= 1
	var w := minf(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, room)
	draw_string(font, at - Vector2(w if right else 0.0, 0), line, HORIZONTAL_ALIGNMENT_LEFT, room, fs, color)


## Runde Uhr; share 0..1 = was noch übrig ist, left = Sekunden (leer: Strich).
func clock(at: Vector2, share: float, left: float, running := true) -> void:
	draw_circle(at, 32.0, UiKit.INK)
	draw_circle(at, 29.0, UiKit.PAPER)
	if not running:
		text(UiKit.font(&"title"), "–", at + Vector2(0, 8), 22)
		return
	var hurry := left < 6.0
	draw_arc(at, 24.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(share, 0.0, 1.0), 40, UiKit.CORAL if hurry else UiKit.MINT, 6.0, true)
	text(UiKit.font(&"title"), str(ceili(left)), at + Vector2(0, 8), 22, UiKit.CORAL if hurry else UiKit.INK)


## Balken von 0 bis 1.
func meter(r: Rect2, value: float, color: Color) -> void:
	draw_style_box(UiKit.box(Color(UiKit.PAPER, 0.95), 11, 2, UiKit.INK, 3, 0), r)
	if value > 0.02:
		draw_style_box(UiKit.box(color, 8, 0, UiKit.INK, 0, 0), Rect2(r.position + Vector2(4, 4), Vector2(maxf((r.size.x - 8.0) * value, 14.0), r.size.y - 8.0)))
