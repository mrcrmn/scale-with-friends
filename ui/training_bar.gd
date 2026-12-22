class_name TrainingBar
extends RefCounted
## Fortschritt des laufenden Trainings im HUD, rechts unter den Vitalwerten: Name, Prozent, Balken
## mit Checkpoints und wann das Modell fertig ist. Gezeichnet wird auf die Fläche des HUD.

const WIDTH := 312.0
const HEIGHT := 72.0
const TOP := 104.0
const FILLS := {&"info": UiKit.LILAC, &"ok": UiKit.MINT, &"warn": UiKit.BUTTER}

var _shown := -1.0      ## angezeigter Anteil, läuft dem echten weich nach
var _name := ""
var _flash := 0.0       ## Aufblitzen, wenn ein Checkpoint erreicht ist
var _reached := 0


## Zeichnet den Balken und gibt seine Unterkante zurück (0, wenn nichts trainiert).
func draw(c: Control, d: Dictionary, delta: float) -> float:
	if d.is_empty():
		_shown = -1.0
		return 0.0
	_follow(d, delta)
	var bold := UiKit.font(&"bold")
	var mono := UiKit.font(&"mono")
	var r := Rect2(Vector2(c.size.x - 24.0 - WIDTH, TOP), Vector2(WIDTH, HEIGHT))
	var bg: Color = UiKit.BUTTER_BG if d.tone == &"warn" else (UiKit.MINT_BG if d.tone == &"ok" else UiKit.PAPER)
	c.draw_style_box(UiKit.box(Color(bg.lerp(Color.WHITE, _flash * 0.7), 0.95), 16, 2, UiKit.INK, 3, 0), r)
	var icon := UiKit.icon_tex("app-models", 20)
	if icon:
		c.draw_texture_rect(icon, Rect2(r.position + Vector2(12.0, 9.0), Vector2(20, 20)), false)
	var pw := mono.get_string_size(d.percent_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	c.draw_string(mono, Vector2(r.end.x - 14.0 - pw, r.position.y + 25.0), d.percent_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiKit.INK)
	c.draw_string(bold, Vector2(r.position.x + 38.0, r.position.y + 25.0), d.name, HORIZONTAL_ALIGNMENT_LEFT,
		WIDTH - 38.0 - pw - 22.0, 16, UiKit.INK, TextServer.JUSTIFICATION_NONE)
	_track(c, Rect2(Vector2(r.position.x + 14.0, r.position.y + 35.0), Vector2(WIDTH - 28.0, 12.0)), d)
	c.draw_string(bold, Vector2(r.position.x + 14.0, r.end.y - 9.0), d.text, HORIZONTAL_ALIGNMENT_LEFT, WIDTH - 28.0, 13, UiKit.SOFT)
	return r.end.y


func _follow(d: Dictionary, delta: float) -> void:
	var goal := float(d.fraction)
	var reached := (d.marks as Array).filter(func(m: Dictionary) -> bool: return m.reached).size()
	if _shown < 0.0 or d.name != _name or goal < _shown - 0.2:
		_shown = goal
	elif reached > _reached:
		_flash = 1.0
	_name = d.name
	_reached = reached
	_shown = lerpf(_shown, goal, 1.0 - exp(-delta * 4.0))
	_flash = maxf(0.0, _flash - delta * 1.2)


func _track(c: Control, r: Rect2, d: Dictionary) -> void:
	var rad := int(r.size.y * 0.5)
	c.draw_style_box(UiKit.box(UiKit.CREAM, rad, 2, UiKit.INK, 0, 0), r)
	if _shown > 0.0:
		c.draw_style_box(UiKit.box(FILLS.get(d.tone, UiKit.LILAC), rad, 2, UiKit.INK, 0, 0),
			Rect2(r.position, Vector2(maxf(r.size.x * clampf(_shown, 0.0, 1.0), r.size.y), r.size.y)))
	for m: Dictionary in d.marks:
		if float(m.at) < 1.0:
			var x := roundf(r.position.x + r.size.x * float(m.at))
			c.draw_line(Vector2(x, r.position.y + 2.0), Vector2(x, r.end.y - 2.0), Color(UiKit.INK, 0.8 if m.reached else 0.35), 2.0)
