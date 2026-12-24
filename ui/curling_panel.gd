class_name CurlingPanel
extends GamePanel
## Anzeige auf der Curlingbahn: oben beide Seiten mit Punkten, restlichen Stühlen und der Uhr (im Koop
## Punkte bis zum Release), rechts die Ringe von oben, in der Mitte die Ansage, unten Tempo und Tasten.

const NEAR := 13.0                        ## so nah sehen auch Zuschauer den Stand (m)
const SIDE_W := 250.0
const H := 54.0
const MID := 58.0
const TINT := [UiKit.CORAL, UiKit.SKY, Color("a9a49a")]
const PLAN := 25.0                        ## Bildpunkte je Meter in der Aufsicht
const PLAN_FROM := 5.4                    ## … zeigt die Bahn ab hier

var sync: CurlingSync
var _last := []


func _init(s: CurlingSync) -> void:
	super()
	sync = s


func _wanted() -> bool:
	var g := sync.game
	var w: Node = sync.world
	if sync.player.is_on():
		return true
	if g.state.phase == MatchState.Phase.LOBBY and g.state.players.is_empty() or not (w.hud and w.hud.visible) or w.local_blob == null:
		return false
	if g.over() and _say_t <= 0.0:
		return false
	return _close()


func _close() -> bool:
	var b: Node3D = sync.world.local_blob
	return b != null and b.global_position.distance_to(sync.place.to_global(CurlingSync.MID)) < NEAR


func names(side: int) -> String:
	return " & ".join(sync.game.side_players(side).map(CurlingSync.title))


# --- Ansage ---------------------------------------------------------------------------------------

func on_updated() -> void:
	var g := sync.game
	var key := [g.game_no, g.shot * 100 + g.thrown, g.sprint, g.state.phase, g.current(), g.verdict.get("kind", &""), g.rolling, g.mode]
	if key == _last:
		return
	var fresh: bool = _last.is_empty() or key[0] != _last[0]
	var shoved: bool = not _last.is_empty() and key[6] and not _last[6]
	_last = key
	if not (sync.player.is_on() or _close()):
		return
	if g.over():
		_tell_end()
		return
	if not g.playing():
		return
	if shoved:
		if g.side_of(sync.me()) == g.pushing_side():
			tell(tr("Hold LMB: sweep in front of the chair"), UiKit.MINT, 2.6)
		return
	if g.rolling:
		return
	var who := g.current()
	var next := tr("Your push") if who == sync.me() else tr("%s pushes next") % CurlingSync.title(who)
	if fresh and g.shot == 0:
		var what := tr("Two sprints, three chairs each. Closest to SHIPPED scores.") if g.mode == CurlMatch.VERSUS else tr("Together to %d points. Every legacy chair you kick out counts 1.") % CurlMatch.GOAL
		tell(what + " " + next, UiKit.PAPER, 6.0)
		return
	if g.thrown == 0 and g.sprint > 1:
		tell(tr("Sprint %d. The sheet is clear.") % g.sprint + " " + next, UiKit.BUTTER, 4.0)
		return
	var v := g.verdict
	var good := int(v.get("points", 0)) > 0
	var line := verdict_line(v)
	if g.heavy_next() and g.pause > 0.0 and (v.get("tally", []) as Array).is_empty():
		next += " · " + tr("the executive chair")
	if not (v.get("tally", []) as Array).is_empty():
		next = tr("Sprint over: %d to %d") % [g.totals[0], g.totals[1]]
	tell(line + (" · " if line != "" else "") + next, UiKit.MINT if good else UiKit.PAPER, SAY_S + 0.6, not good and line != "")
	if int(v.get("by", 0)) == sync.me():
		Sfx.play("success" if good else "ui_deny", null, -10.0)


static func verdict_line(v: Dictionary) -> String:
	var out := ""
	match StringName(v.get("kind", &"")):
		&"in":
			out = {5: Fmt.t("Shipped! +5"), 3: Fmt.t("In beta. +3"), 1: Fmt.t("Demo works. +1")}.get(int(v.points), Fmt.t("Straight to the backlog"))
		&"short":
			out = Fmt.t("Stuck in code review")
		&"past":
			out = Fmt.t("Straight to the dumpster")
		&"time":
			out = Fmt.t("Meeting ran over, push skipped")
	if int(v.get("bumped", 0)) > 0:
		out += ("" if out == "" else " · ") + Fmt.t("%d reorganized") % int(v.bumped)
	return out


func _tell_end() -> void:
	var g := sync.game
	if g.mode == CurlMatch.COOP:
		var points := g.score(0)
		tell(tr("Release shipped with %d points!") % points if points >= CurlMatch.GOAL else tr("%d of %d points. Release postponed.") % [points, CurlMatch.GOAL],
			UiKit.BUTTER if points >= CurlMatch.GOAL else UiKit.PAPER, 7.0)
	elif g.state.winners.size() == g.state.players.size():
		tell(tr("A tie. Nobody gets the severance."), UiKit.BUTTER, 7.0)
	else:
		tell(tr("%s wins!") % " & ".join(g.state.winners.map(CurlingSync.title)), UiKit.BUTTER, 7.0)


# --- Zeichnen -------------------------------------------------------------------------------------

func _draw() -> void:
	var g := sync.game
	var mid := size.x * 0.5
	var y := 14.0
	if g.mode == CurlMatch.VERSUS:
		var turn := g.pushing_side() if g.playing() else -1
		for side in 2:
			var x := mid - MID * 0.5 - SIDE_W + 6.0 if side == 0 else mid + MID * 0.5 - 6.0
			_side(side, Rect2(x, y, SIDE_W, H), side == turn)
	else:
		_coop(Rect2(mid + MID * 0.5 - 6.0, y, SIDE_W, H), Rect2(mid - MID * 0.5 - SIDE_W + 6.0, y, SIDE_W, H))
	clock(Vector2(mid, y + H * 0.5), g.state.time_left / CurlMatch.TURN_SECONDS, g.state.time_left, g.playing())
	draw_say(Vector2(mid, y + H + 28.0))
	if g.state.phase != MatchState.Phase.LOBBY:
		_plan(Vector2(size.x - 28.0 - ChairSheet.HALF * 2.0 * PLAN, 92.0 if sync.player.is_on() else 138.0))
	if sync.player.is_on():
		_controls(mid)


func _side(side: int, r: Rect2, on: bool) -> void:
	var g := sync.game
	card(r, UiKit.BUTTER if on else UiKit.PAPER, 3 if on else 2)
	var right := side == 0                          # zur Uhr hin stehen die Punkte
	var badge := Rect2(r.end.x - 62.0 if right else r.position.x + 28.0, r.position.y + 8.0, 34.0, H - 16.0)
	draw_style_box(UiKit.box(TINT[side], 9, 2, UiKit.INK, 0, 0), badge)
	text(UiKit.font(&"title"), str(g.score(side)), badge.get_center() + Vector2(0, 9), 24, UiKit.PAPER)
	var from := r.position.x + 14.0 if right else badge.end.x + 10.0
	var room := SIDE_W - 90.0
	text_in(UiKit.font(&"bold"), names(side), Vector2(from, r.position.y + 23.0), 17, room)
	var left := g.chairs_left(side)
	for k in CurlMatch.PER_SIDE:
		var at := Vector2(from + 7.0 + k * 19.0, r.position.y + 38.0)
		var chief := k == 0
		draw_circle(at, 7.5 if chief else 6.0, UiKit.INK)
		draw_circle(at, 5.5 if chief else 4.0, TINT[side] if k < left else UiKit.SAND)
	text_in(UiKit.font(&"bold"), tr("MOVE FAST") if side == 0 else tr("BREAK THINGS"), Vector2(from + 64.0, r.position.y + 42.0), 11, room - 64.0, Color(UiKit.INK, 0.6))


func _coop(points: Rect2, chairs: Rect2) -> void:
	var g := sync.game
	card(points)
	var score := g.score(0)
	text_in(UiKit.font(&"bold"), tr("Points to release"), points.position + Vector2(30.0, 21.0), 15, 150.0)
	text_in(UiKit.font(&"title"), "%d/%d" % [score, CurlMatch.GOAL], Vector2(points.end.x - 14.0, points.position.y + 24.0), 20, 70.0, UiKit.INK, true)
	var bar := Rect2(points.position + Vector2(30.0, 31.0), Vector2(SIDE_W - 44.0, 12.0))
	draw_style_box(UiKit.box(UiKit.SAND, 6, 2, UiKit.INK, 0, 0), bar)
	var share := clampf(float(score) / CurlMatch.GOAL, 0.0, 1.0)
	if share > 0.02:
		draw_style_box(UiKit.box(UiKit.MINT if share >= 1.0 else UiKit.BUTTER, 5, 0, UiKit.INK, 0, 0), Rect2(bar.position + Vector2(2, 2), Vector2(maxf((bar.size.x - 4.0) * share, 8.0), 8.0)))
	card(chairs)
	text_in(UiKit.font(&"bold"), names(0), chairs.position + Vector2(14.0, 22.0), 16, SIDE_W - 48.0)
	var left := g.chairs_left(0) if g.playing() else CurlMatch.COOP_CHAIRS
	for k in CurlMatch.COOP_CHAIRS:
		var at := chairs.position + Vector2(21.0 + k * 17.0, 39.0)
		draw_circle(at, 6.0, UiKit.INK)
		draw_circle(at, 4.0, UiKit.CORAL if k < left else UiKit.SAND)
	text_in(UiKit.font(&"bold"), tr("Best %d") % sync.board.top(), Vector2(chairs.end.x - 32.0, chairs.position.y + 43.0), 13, 54.0, Color(UiKit.INK, 0.6), true)


## Ringe von oben, Rollrichtung nach oben.
func _plan(at: Vector2) -> void:
	var long := (ChairSheet.END - PLAN_FROM) * PLAN
	var wide := ChairSheet.HALF * 2.0 * PLAN
	card(Rect2(at - Vector2(9, 9), Vector2(wide + 18, long + 18)), UiKit.CREAM, 2, 14)
	draw_rect(Rect2(at, Vector2(wide, long)), Color("d9b98a"))
	var to := func(p: Vector2) -> Vector2: return at + Vector2((p.x + ChairSheet.HALF) * PLAN, (ChairSheet.END - p.y) * PLAN)
	var hub: Vector2 = to.call(ChairSheet.HOUSE)
	for ring: Array in [[1.32, UiKit.SKY], [0.84, UiKit.PAPER], [0.38, UiKit.CORAL]]:
		draw_circle(hub, float(ring[0]) * PLAN, ring[1])
	draw_dashed_line(to.call(Vector2(-ChairSheet.HALF, ChairSheet.HOG)), to.call(Vector2(ChairSheet.HALF, ChairSheet.HOG)), UiKit.INK, 2.0, 5.0)
	var g := sync.game
	for i in g.sheet.chairs.size():
		var c := g.sheet.chairs[i]
		if not c.on() or c.p.y < PLAN_FROM + 0.2:
			continue
		var p: Vector2 = to.call(c.p)
		var live := g.rolling and i == g.sheet.live
		draw_circle(p, ChairSheet.R * PLAN + (3.5 if live else 2.0), UiKit.INK)
		draw_circle(p, ChairSheet.R * PLAN + (1.0 if live else 0.0), TINT[mini(c.side, 2)])
		if c.mass > 1.01:
			draw_circle(p, 2.5, UiKit.INK)
	var a: Array = sync.aims.get(g.current(), [])
	if g.playing() and not g.rolling and g.pause <= 0.0 and a.size() > 2:
		var x_at := func(y: float) -> Vector2: return to.call(Vector2(clampf(float(a[0]) + tan(float(a[1])) * y, -ChairSheet.HALF, ChairSheet.HALF), y))
		draw_dashed_line(x_at.call(PLAN_FROM), x_at.call(13.0), Color(UiKit.INK, 0.55), 2.0, 6.0)


func _controls(mid: float) -> void:
	var g := sync.game
	var p := sync.player
	var y := size.y - 30.0
	if g.over():
		pill(tr("LMB: Rematch · F: %s · E: step back · X: leave") % mode_name(g.next_mode()) if sync.may_choose(sync.me()) else tr("LMB: Rematch · E: step back · X: leave"), Vector2(mid, y), 16)
	elif p.my_turn():
		pill(tr("Mouse: direction · A D: sideways · Hold LMB: power · RMB: rings · E: step back"), Vector2(mid, y), 16)
		var r := Rect2(mid - 180.0, y - 58.0, 360.0, 26.0)
		var power := p.power_now()
		meter(r, power, UiKit.MINT.lerp(UiKit.CORAL, power * power))
		# Mit so viel Tempo bleibt der Stuhl ohne Wischen in der Mitte stehen
		var want := ChairSheet.power_for(ChairSheet.HOUSE.y)
		var x := r.position.x + 4.0 + (r.size.x - 8.0) * want
		draw_line(Vector2(x, r.position.y - 5.0), Vector2(x, r.end.y + 5.0), UiKit.INK, 4.0)
		text(UiKit.font(&"bold"), tr("rings"), Vector2(x, r.position.y - 9.0), 13, UiKit.PAPER)
		_drift(g, Vector2(mid, r.position.y - 38.0))
	elif p.my_chair():
		var strong := sync.brooms.has(sync.me())
		pill(tr("Hold LMB: sweep · farther and straighter"), Vector2(mid, y), 16)
		meter(Rect2(mid - 120.0, y - 52.0, 240.0, 22.0), g.sweeping, UiKit.MINT if strong else UiKit.BUTTER)
	else:
		pill(tr("RMB: rings · E: step back · X: leave"), Vector2(mid, y), 16)


## Pfeil: Dahin zieht dieser Stuhl von selbst (eine Rolle klemmt immer).
func _drift(g: CurlMatch, at: Vector2) -> void:
	var pull := g.pull_of(g.shot + 1)
	var line := tr("Sticky wheel: pulls right") if pull > 0.0 else tr("Sticky wheel: pulls left")
	pill(line, at, 14, UiKit.BUTTER)
	var dir := signf(pull)
	var from := at + Vector2(dir * 128.0, 0)
	for k in 1 + int(absf(pull) > 0.6) + int(absf(pull) > 0.85):
		var p := from + Vector2(dir * k * 13.0, 0)
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -9), p + Vector2(dir * 11.0, 0), p + Vector2(0, 9)]), UiKit.BUTTER)
		draw_polyline(PackedVector2Array([p + Vector2(0, -9), p + Vector2(dir * 11.0, 0), p + Vector2(0, 9), p + Vector2(0, -9)]), UiKit.INK, 2.0, true)


static func mode_name(mode: StringName) -> String:
	return Fmt.t("Co-op release") if mode == CurlMatch.COOP else Fmt.t("Versus")
