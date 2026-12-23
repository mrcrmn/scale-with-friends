class_name DartReadout
extends RefCounted
## Dart im HUD: schwankender Zielpunkt mit Atemring und unten links die Karte mit Stand, Pfeilen und Zeit.
## Wer nur zuschaut, liest die Kreidetafel in der Bar.

const ROW := 27.0
const WIDE := 236.0


func draw(c: Control, darts: DartsSync) -> void:
	if darts == null or darts.hand == null:
		return
	if darts.hand.aiming():
		_draw_aim(c, darts.hand)
		var hint := KeyText.show(darts.hand.hint())
		if hint != "":
			var font := UiKit.font(&"bold")
			var w := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 32.0
			var r := Rect2(c.size.x * 0.5 - w * 0.5, c.size.y - 142.0, w, 34.0)
			c.draw_style_box(UiKit.box(Color(UiKit.PAPER, 0.92), 17, 2, UiKit.INK, 3, 0), r)
			c.draw_string(font, Vector2(r.position.x, r.position.y + 23.0), hint, HORIZONTAL_ALIGNMENT_CENTER, w, 18, UiKit.INK)
	if darts.playing_here():
		_draw_card(c, darts)


## Kleiner Punkt, wo der Pfeil hinzeigt, darum die Streuung und außen der Atem.
func _draw_aim(c: Control, hand: DartHand) -> void:
	var cam := hand.blob.camera
	var board := hand.darts.corner
	var at := cam.unproject_position(board.to_world(hand.point()))
	var edge := cam.unproject_position(board.to_world(hand.point() + Vector2(hand.spread(), 0)))
	var r := maxf(at.distance_to(edge), 5.0)
	var aim := hand.aim
	c.draw_arc(at, r, 0.0, TAU, 40, Color(UiKit.INK, 0.55), 5.0, true)
	c.draw_arc(at, r, 0.0, TAU, 40, Color(UiKit.PAPER, 0.95), 2.5, true)
	c.draw_circle(at, 4.0, UiKit.INK)
	c.draw_circle(at, 2.6, UiKit.BUTTER)
	if aim.breath < 0.995:
		var out := maxf(r, 20.0) + 9.0
		c.draw_arc(at, out, 0.0, TAU, 48, Color(UiKit.INK, 0.35), 7.0, true)
		c.draw_arc(at, out, -PI * 0.5, -PI * 0.5 + TAU * aim.breath, 48, UiKit.SKY if aim.steady > 0.3 else UiKit.ALARM, 4.0, true)


func _draw_card(c: Control, darts: DartsSync) -> void:
	var g := darts.shown
	var st := g.state
	var bold := UiKit.font(&"bold")
	var mono := UiKit.font(&"mono")
	var playing := g.playing()
	var h := 40.0 + ROW * st.players.size() + (34.0 if playing else 26.0)
	var r := Rect2(24.0, c.size.y - 24.0 - h, WIDE, h)
	c.draw_style_box(UiKit.box(Color(UiKit.PAPER, 0.95), 14, 2, UiKit.INK, 4, 0), r)
	var x := r.position.x + 14.0
	var right := r.end.x - 14.0
	var y := r.position.y + 25.0
	c.draw_string(UiKit.font(&"title"), Vector2(x, y), c.tr("Darts 301"), HORIZONTAL_ALIGNMENT_LEFT, 120, 17, UiKit.INK)
	if playing:
		var note := c.tr("Round %d/%d") % [st.round_no, DartMatch.ROUNDS]
		if st.turn_seconds > 0.0:
			note += " · %d s" % ceili(st.time_left)
		c.draw_string(bold, Vector2(x, y), note, HORIZONTAL_ALIGNMENT_RIGHT, right - x, 13, UiKit.RED if st.turn_seconds > 0.0 and st.time_left < 6.0 else UiKit.SOFT)
	var order: Array[int] = g.ranking() if st.phase == MatchState.Phase.OVER else st.players
	for p in order:
		y += ROW
		if st.is_turn(p) or st.winners.has(p):
			c.draw_style_box(UiKit.box(UiKit.BUTTER_BG, 8, 0, UiKit.INK, 0, 0), Rect2(x - 7.0, y - 19.0, right - x + 14.0, ROW - 1.0))
		c.draw_circle(Vector2(x + 7.0, y - 5.0), 7.0, UiKit.INK)
		c.draw_circle(Vector2(x + 7.0, y - 5.0), 5.2, Net.player_color(p))
		c.draw_string(bold, Vector2(x + 22.0, y), Net.player_name(p), HORIZONTAL_ALIGNMENT_LEFT, 120, 15, UiKit.INK)
		if st.phase != MatchState.Phase.LOBBY:
			c.draw_string(mono, Vector2(x, y), str(st.score(p)), HORIZONTAL_ALIGNMENT_RIGHT, right - x, 17, UiKit.INK)
	y += 28.0
	if playing:
		for i in DartMatch.DARTS:
			_draw_dart(c, Vector2(x + 2.0 + i * 24.0, y - 5.0), i >= g.hits.size())
		var fields: Array[String] = []
		for at in g.hits:
			fields.append(DartBoard.short(DartBoard.field(at)))
		var text := c.tr("Bust!") if g.bust else "  ".join(fields)
		c.draw_string(bold, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_RIGHT, right - x, 14, UiKit.RED if g.bust else UiKit.SOFT)
	else:
		var text := c.tr("Waiting for the start") if st.phase == MatchState.Phase.LOBBY else c.tr("Game over")
		if st.phase == MatchState.Phase.OVER and st.players.size() > 1:
			text = c.tr("%s buys the round") % Net.player_name(order[-1])
		c.draw_string(bold, Vector2(x, y - 4.0), text, HORIZONTAL_ALIGNMENT_LEFT, right - x, 13, UiKit.SOFT)


## Pfeil als kleines Zeichen; geworfene sind blass.
func _draw_dart(c: Control, at: Vector2, left: bool) -> void:
	var col := UiKit.INK if left else Color(UiKit.INK, 0.22)
	var flight := UiKit.CORAL if left else Color(UiKit.INK, 0.15)
	c.draw_line(at + Vector2(0, 5), at + Vector2(9, -4), col, 3.0, true)
	c.draw_colored_polygon(PackedVector2Array([at + Vector2(9, -4), at + Vector2(10, -11), at + Vector2(16, -9), at + Vector2(16, -5)]), flight)
