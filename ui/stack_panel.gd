class_name StackPanel
extends GamePanel
## Anzeige am Pfannkuchenturm: oben Höhe und Herzen (im Duell je Mitspieler eine Karte) mit der Uhr, die
## Ansage, links die nächste Lage mit ihrer Eigenheit, unten die Tasten.

const NEAR := 8.0                         ## so nah sehen auch Zuschauer den Stand (m)
const H := 54.0
const MID := 58.0
const SIDE_W := 250.0
const CARD_W := 176.0

var sync: StackSync
var _last := []


func _init(s: StackSync) -> void:
	super()
	sync = s


func _wanted() -> bool:
	var g := sync.game
	var w: Node = sync.world
	if sync.player.is_on():
		return true
	if g.state.players.is_empty() or not (w.hud and w.hud.visible) or w.local_blob == null:
		return false
	if g.over() and _say_t <= 0.0:
		return false
	return _close()


func _close() -> bool:
	var b: Node3D = sync.world.local_blob
	return b != null and b.global_position.distance_to(sync.place.global_position) < NEAR


static func mode_name(mode: StringName) -> String:
	return Fmt.t("Co-op tower") if mode == StackMatch.COOP else Fmt.t("Duel")


# --- Ansage ---------------------------------------------------------------------------------------

func on_updated() -> void:
	var g := sync.game
	var key := [g.game_no, g.state.phase, g.current(), g.mode]
	if key == _last:
		return
	var fresh: bool = _last.is_empty() or key[0] != _last[0]
	_last = key
	if not (sync.player.is_on() or _close()):
		return
	if g.playing() and fresh:
		var what := tr("Stack as high as you can. Drop when the ring is over the tower.") if g.mode == StackMatch.COOP else tr("Take turns. Whoever topples the tower loses.")
		tell(what, UiKit.PAPER, 6.0)
	elif g.playing() and g.current() == sync.me():
		Sfx.play("ui_toggle", null, -8.0, 1.2)


## Die Lage liegt: was daraus wurde.
func on_landed() -> void:
	var g := sync.game
	if not (sync.player.is_on() or _close()):
		return
	if g.over():
		_tell_end()
		return
	var next := tr("Your drop") if g.current() == sync.me() else tr("%s drops next") % StackSync.title(g.current())
	var line := ""
	var color := UiKit.PAPER
	match StringName(g.last.get("kind", &"")):
		&"miss":
			line = tr("Missed. One heart gone")
			color = UiKit.CORAL
		&"perfect":
			line = tr("Perfect. The tower calms down")
			color = UiKit.MINT
		&"ok":
			var s: float = g.tower.strain(g.tower.amp).ratio
			if s > 0.75:
				line = tr("That is technical debt")
				color = UiKit.BUTTER
	tell(line + (" · " if line != "" else "") + next, color, SAY_S, color == UiKit.CORAL)


func on_shaken(who: int) -> void:
	if sync.player.is_on() or _close():
		tell(tr("%s shakes the table. Scope creep!") % StackSync.title(who), UiKit.CORAL, SAY_S, true)


func _tell_end() -> void:
	var g := sync.game
	if g.mode == StackMatch.COOP:
		tell((tr("Down it goes. %d layers!") if not g.fallen.is_empty() else tr("%d layers!")) % g.best, UiKit.BUTTER, 7.0)
	elif not g.state.winners.is_empty():
		tell(tr("%s wins!") % " & ".join(g.state.winners.map(StackSync.title)), UiKit.BUTTER, 7.0)


# --- Zeichnen -------------------------------------------------------------------------------------

func _draw() -> void:
	var g := sync.game
	var mid := size.x * 0.5
	var y := 14.0
	if g.mode == StackMatch.COOP:
		_coop(Rect2(mid - MID * 0.5 - SIDE_W + 6.0, y, SIDE_W, H), Rect2(mid + MID * 0.5 - 6.0, y, SIDE_W, H))
		clock(Vector2(mid, y + H * 0.5), g.state.time_left / StackMatch.TURN_SECONDS, g.state.time_left, g.playing())
	else:
		_duel(mid, y)
	draw_say(Vector2(mid, y + H + 28.0))
	if sync.player.is_on():
		if g.playing():
			_next(Vector2(26.0, size.y * 0.5 - 60.0))
			_altitude(Vector2(size.x - 62.0, size.y * 0.5))
		_controls(mid)


func _heart(at: Vector2, r: float, full: bool) -> void:
	for pass_ in 2:
		var k := r + (2.0 if pass_ == 0 else 0.0)
		var c := UiKit.INK if pass_ == 0 else (UiKit.CORAL if full else UiKit.SAND)
		draw_circle(at + Vector2(-k * 0.46, -k * 0.22), k * 0.55, c)
		draw_circle(at + Vector2(k * 0.46, -k * 0.22), k * 0.55, c)
		draw_colored_polygon(PackedVector2Array([at + Vector2(-k * 0.94, 0.02 * k), at + Vector2(0, -k * 0.3), at + Vector2(k * 0.94, 0.02 * k), at + Vector2(0, k)]), c)


func _coop(left: Rect2, right: Rect2) -> void:
	var g := sync.game
	card(left)
	text_in(UiKit.font(&"bold"), " & ".join(g.state.players.map(StackSync.title)), left.position + Vector2(14.0, 21.0), 15, SIDE_W - 48.0)
	for k in StackMatch.HEARTS[StackMatch.COOP]:
		_heart(left.position + Vector2(24.0 + k * 26.0, 39.0), 9.0, k < g.hearts_of(0) or not g.playing() and not g.over())
	if g.combo > 1:
		text_in(UiKit.font(&"bold"), tr("Perfect x%d") % g.combo, Vector2(left.end.x - 32.0, left.position.y + 44.0), 14, 110.0, UiKit.INK, true)
	card(right)
	text_in(UiKit.font(&"title"), str(g.tower.size() if g.playing() else g.best), right.position + Vector2(32.0, 38.0), 32, 60.0)
	text_in(UiKit.font(&"bold"), tr("layers · %.2f m") % g.tower.height(), right.position + Vector2(86.0, 23.0), 15, 150.0)
	text_in(UiKit.font(&"bold"), tr("Best %d") % sync.board.top(), right.position + Vector2(86.0, 42.0), 14, 150.0, Color(UiKit.INK, 0.6))


## Je Mitspieler eine Karte: Name, Herzen, ob er noch rütteln darf.
func _duel(mid: float, y: float) -> void:
	var g := sync.game
	var many := g.state.players.size()
	var wide := many * (CARD_W + 8.0) + MID
	var x := mid - wide * 0.5
	for i in many:
		var p := g.state.players[i]
		if i == ceili(many / 2.0):
			x += MID
		var on := g.playing() and g.current() == p
		var out := g.over() and not g.state.winners.has(p)
		var r := Rect2(x, y, CARD_W, H)
		card(r, UiKit.BUTTER if on else (UiKit.SAND if out else UiKit.PAPER), 3 if on else 2)
		text_in(UiKit.font(&"bold"), StackSync.title(p), r.position + Vector2(14.0, 22.0), 16, CARD_W - 28.0)
		for k in StackMatch.HEARTS[StackMatch.VERSUS]:
			_heart(r.position + Vector2(24.0 + k * 24.0, 38.0), 8.0, k < g.hearts_of(p))
		var left := StackMatch.SHAKES - int(g.shakes.get(p, 0))
		text_in(UiKit.font(&"bold"), tr("1 shake left") if left > 0 else tr("no shakes"), Vector2(r.end.x - 12.0, r.position.y + 43.0), 12, 84.0, Color(UiKit.INK, 0.75 if left > 0 else 0.4), true)
		x += CARD_W + 8.0
	var middle := mid - wide * 0.5 + ceili(many / 2.0) * (CARD_W + 8.0) + MID * 0.5 - 4.0
	clock(Vector2(middle, y + H * 0.5), g.state.time_left / StackMatch.TURN_SECONDS, g.state.time_left, g.playing())


func _next(at: Vector2) -> void:
	var l := sync.game.layer_next()
	var r := Rect2(at, Vector2(214.0, 96.0))
	card(r, UiKit.CREAM)
	text_in(UiKit.font(&"bold"), tr("On the hook"), at + Vector2(14.0, 21.0), 12, 186.0, Color(UiKit.INK, 0.6))
	text_in(UiKit.font(&"title"), tr(l.title), at + Vector2(14.0, 43.0), 19, 186.0)
	draw_multiline_string(UiKit.font(&"bold"), at + Vector2(14.0, 63.0), tr(l.note), HORIZONTAL_ALIGNMENT_LEFT, 188.0, 13, 2, Color(UiKit.INK, 0.8))


## Messlatte rechts: Höhe, Marken, Bestwert.
func _altitude(at: Vector2) -> void:
	var g := sync.game
	var long := minf(size.y * 0.52, 380.0)
	var most: float = sync.place.marks[&"ipo"]
	var r := Rect2(at - Vector2(9.0, long * 0.5), Vector2(18.0, long))
	card(r.grow(3.0), UiKit.PAPER, 2, 11)
	var share := clampf(g.tower.height() / most, 0.0, 1.0)
	if share > 0.01:
		draw_style_box(UiKit.box(UiKit.BUTTER, 6, 0, UiKit.INK, 0, 0), Rect2(r.position.x + 1.0, r.end.y - long * share, 16.0, long * share))
	for id in StackPlace.MARKS:
		var h: float = float(sync.place.marks[id]) / most
		var p := Vector2(r.position.x, r.end.y - long * h)
		draw_line(p + Vector2(-4, 0), p + Vector2(18, 0), UiKit.INK, 2.0)
		var line := StackPlace.mark_name(id)
		var done := h <= share
		var w := UiKit.font(&"bold").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_style_box(UiKit.box(UiKit.MINT if done else Color(UiKit.PAPER, 0.9), 7, 1, UiKit.INK, 0, 0), Rect2(p.x - w - 22.0, p.y - 10.0, w + 14.0, 20.0))
		draw_string(UiKit.font(&"bold"), Vector2(p.x - w - 15.0, p.y + 4.5), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiKit.INK)


func _controls(mid: float) -> void:
	var g := sync.game
	var y := size.y - 30.0
	if g.over():
		pill(tr("LMB: Rematch · F: %s · E: step back · X: leave") % mode_name(g.next_mode()) if sync.may_choose(sync.me()) else tr("LMB: Rematch · E: step back · X: leave"), Vector2(mid, y), 16)
	elif g.current() == sync.me():
		pill(tr("LMB: let go · Mouse: look around · RMB: from above · E: step back"), Vector2(mid, y), 16)
	elif g.mode == StackMatch.COOP:
		pill(tr("Hold LMB: steady the plate · RMB: from above · E: step back"), Vector2(mid, y), 16)
		var left := g.stamina(sync.me())
		meter(Rect2(mid - 120.0, y - 52.0, 240.0, 22.0), left, UiKit.MINT if left > 0.3 else UiKit.CORAL)
	elif g.may_shake(sync.me()):
		pill(tr("F: shake the table once. If it falls, you lose · RMB: from above"), Vector2(mid, y), 16)
	else:
		pill(tr("RMB: from above · E: step back · X: leave"), Vector2(mid, y), 16)
