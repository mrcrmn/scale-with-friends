class_name ArcheryReadout
extends RefCounted
## „Moving Targets“ im HUD: das wandernde Visier mit den Marken für jede Entfernung, wer dran ist, Pfeile,
## Zeit und Punkte. Den Wind zeigt absichtlich nur die Fahne auf dem Platz.

const MARKS: Array[int] = [12, 20, 30, 60]
const WIDE := 236.0

var _pop := 0.0
var _seen := 0
var _drop := 0.0               ## rutscht unter die Meldungen des HUD


func draw(c: Control, d: Dictionary, dt: float, toasts := 0) -> void:
	_drop = lerpf(_drop, 46.0 * maxi(toasts - 1, 0), 1.0 - exp(-dt * 12.0))
	if d.is_empty():
		return
	if d.able:
		_sight(c, d)
	_status(c, d)
	_scores(c, d)
	_praise(c, d, dt)


## Visier: Der Ring zieht sich beim Spannen zu, darunter stehen die Marken. Ziel auf die Marke seiner Entfernung setzen.
func _sight(c: Control, d: Dictionary) -> void:
	var half := c.size.y * 0.5
	var scale := half / tan(deg_to_rad(float(d.fov)) * 0.5)
	var off: Vector2 = d.offset
	var mid := c.size * 0.5 + Vector2(tan(off.x), -tan(off.y)) * scale
	var pull: float = d.draw
	var ink := Color(UiKit.INK, 0.55)
	if pull <= 0.0:
		c.draw_circle(mid, 4.0, ink)
		c.draw_circle(mid, 2.6, Color(UiKit.PAPER, 0.95) if d.ready else Color(UiKit.MUTE, 0.8))
		return
	var tint := UiKit.PAPER.lerp(UiKit.MINT, smoothstep(0.85, 1.0, pull)).lerp(UiKit.CORAL, smoothstep(0.1, 0.8, float(d.shiver)))
	var r := lerpf(38.0, 13.0, pull)
	c.draw_arc(mid, r, 0.0, TAU, 40, ink, 5.0, true)
	c.draw_arc(mid, r, 0.0, TAU, 40, tint, 2.6, true)
	c.draw_circle(mid, 3.4, ink)
	c.draw_circle(mid, 2.2, tint)
	var show := smoothstep(0.3, 0.8, pull)
	if show <= 0.0:
		return
	var font := UiKit.font(&"mono")
	var end := mid
	for k in MARKS.size():
		var y := tan(ArrowFlight.drop_angle(MARKS[k], maxf(pull, 0.3))) * scale
		var at := mid + Vector2(0.0, y)
		if y > half * 0.8:
			break
		var w := 13.0 - k * 1.6
		c.draw_line(at - Vector2(w + 1.0, 0), at + Vector2(w + 1.0, 0), Color(UiKit.INK, 0.5 * show), 5.0)
		c.draw_line(at - Vector2(w, 0), at + Vector2(w, 0), Color(tint, 0.95 * show), 2.4)
		var word := str(MARKS[k])
		var right := k % 2 == 0                    # abwechselnd, sonst liegen 12 und 20 übereinander
		var put := at + Vector2(w + 7.0 if right else -w - 7.0 - font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x, 5.0)
		c.draw_string_outline(font, put, word, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(UiKit.INK, 0.7 * show))
		c.draw_string(font, put, word, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(UiKit.PAPER, show))
		end = at
	c.draw_line(mid + Vector2(0, r), end, Color(UiKit.INK, 0.35 * show), 3.0)
	c.draw_line(mid + Vector2(0, r), end, Color(tint, 0.6 * show), 1.4)


## Oben in der Mitte: was gerade zu tun ist, mit Pfeilen und Zeit.
func _status(c: Control, d: Dictionary) -> void:
	var text := ""
	var tint := UiKit.PAPER
	var arrows := -1
	match int(d.phase):
		MatchState.Phase.LOBBY:
			text = Fmt.t("Practice · LMB: Draw · RMB: Zoom · F: Return the bow")
		MatchState.Phase.OVER:
			text = Fmt.t("Final score · E at the bow rack: Rematch")
		_:
			if d.mine:
				arrows = int(d.arrows)
				text = Fmt.t("Round %d of %d · Your turn") % [d.round, ArcheryRound.ROUNDS]
				tint = UiKit.BUTTER
				if not d.waits:
					text += " · %d" % ceili(float(d.time))
				if int(ceilf(float(d.time))) <= 5 and not d.waits:
					tint = UiKit.ALARM_BG
			else:
				text = Fmt.t("Round %d of %d · %s is aiming") % [d.round, ArcheryRound.ROUNDS, d.who]
	if not d.line and d.able and (int(d.phase) != MatchState.Phase.PLAY or d.mine):
		text = Fmt.t("Shots only count from the shooting line")
		tint = UiKit.CORAL_BG
	elif d.tired:
		text = Fmt.t("Arms gave up. Let go and draw again.")
		tint = UiKit.CORAL_BG
	text = KeyText.show(text)
	var font := UiKit.font(&"bold")
	var fs := 18
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var extra := 22.0 * ArcheryRound.ARROWS + 8.0 if arrows >= 0 else 0.0
	var r := Rect2(Vector2((c.size.x - w - extra) * 0.5 - 20.0, 104.0 + _drop), Vector2(w + extra + 40.0, 40.0))
	c.draw_style_box(UiKit.box(Color(tint, 0.95), 18, 2, UiKit.INK, 3, 0), r)
	c.draw_string(font, r.position + Vector2(20.0, 26.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiKit.INK)
	for k in ArcheryRound.ARROWS if arrows >= 0 else 0:
		_arrow(c, Vector2(r.position.x + 20.0 + w + 20.0 + k * 22.0, r.get_center().y), k < arrows)


## Kleiner Pfeil mit rotem Saugnapf, verschossen nur noch blass.
func _arrow(c: Control, at: Vector2, left: bool) -> void:
	var ink := UiKit.INK if left else Color(UiKit.INK, 0.22)
	c.draw_line(at + Vector2(-4, 11), at + Vector2(4, -7), ink, 3.0, true)
	c.draw_circle(at + Vector2(5, -9), 5.0, ink)
	c.draw_circle(at + Vector2(5, -9), 3.2, UiKit.CORAL if left else Color(UiKit.PAPER, 0.8))


## Punktestand rechts unter den Anzeigen, solange gespielt wird und danach.
func _scores(c: Control, d: Dictionary) -> void:
	if int(d.phase) == MatchState.Phase.LOBBY:
		return
	var list: Array = d.players
	var bold := UiKit.font(&"bold")
	var mono := UiKit.font(&"mono")
	var y := 104.0
	for e: Dictionary in list:
		var r := Rect2(Vector2(c.size.x - 20.0 - WIDE, y), Vector2(WIDE, 38.0))
		var bg := UiKit.BUTTER if e.turn or e.won else UiKit.PAPER
		c.draw_style_box(UiKit.box(Color(bg, 0.95), 12, 3 if e.me else 2, UiKit.INK, 3, 0), r)
		c.draw_string(bold, r.position + Vector2(14.0, 25.0), String(e.name), HORIZONTAL_ALIGNMENT_LEFT, WIDE - 92.0, 17, UiKit.INK)
		c.draw_string(mono, r.position + Vector2(WIDE - 80.0, 25.0), str(e.score), HORIZONTAL_ALIGNMENT_RIGHT, 66.0, 18, UiKit.INK)
		y += 44.0


## Volltreffer und Boje groß im Bild; die übrigen Punkte steigen am Ziel auf (ArcheryRange.pop_points).
func _praise(c: Control, d: Dictionary, dt: float) -> void:
	_pop = maxf(_pop - dt * 3.5, 0.0)
	var hit: Dictionary = d.hit
	if hit.is_empty():
		return
	if int(hit.id) != _seen:
		_seen = int(hit.id)
		_pop = 1.0
	var best := int(hit.ring) == TargetWalk.RINGS
	if not best and int(hit.i) != TargetWalk.BUOY:
		return
	var a := clampf(float(d.fresh) * 4.0, 0.0, 1.0)
	var font := UiKit.font(&"title")
	var fs := roundi((40.0 if best else 30.0) * (1.0 + 0.25 * _pop))
	var text := "+%d" % int(hit.points)
	if int(hit.i) == TargetWalk.BUOY:
		text += "  " + Fmt.t("North star!")
	elif best:
		text += "  " + Fmt.t("Bullseye!")
	var at := Vector2(0.0, c.size.y * 0.29)
	c.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, c.size.x, fs, 12, Color(UiKit.INK, a))
	c.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, c.size.x, fs, Color(UiKit.BUTTER if best else UiKit.PAPER, a))
