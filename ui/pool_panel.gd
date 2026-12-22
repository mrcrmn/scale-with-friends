class_name PoolPanel
extends Control
## Anzeige am Billardtisch: oben beide Seiten mit ihren restlichen Kugeln und der Uhr, darunter was
## gerade passiert ist, unten Stärke und Tasten, solange man am Tisch steht. Sehen alle, die mitspielen
## oder danebenstehen.

const NEAR := 6.0                         ## so nah sehen auch Zuschauer den Stand (m)
const SAY_S := 3.4
const SIDE_W := 236.0
const H := 50.0
const MID := 58.0
const BALLS := [Color("ee9a1e"), Color("2f6cc4")]
const BLACK := Color("1d1c22")

var view: PoolView
var _say := ""
var _say_color := UiKit.PAPER
var _say_t := 0.0
var _last := []                           ## Wertung, die schon angesagt ist
var _shake := 0.0


func _init(v: PoolView) -> void:
	view = v
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_say_t = maxf(0.0, _say_t - delta)
	_shake = maxf(0.0, _shake - delta)
	var show_it := _wanted()
	if show_it or visible:
		visible = show_it
		queue_redraw()


func _wanted() -> bool:
	var game := view.sync.game
	var w: Node = view.sync.world
	if view.player.is_on():
		return true
	if game.match_state.phase == MatchState.Phase.LOBBY or not (w.hud and w.hud.visible) or w.local_blob == null:
		return false
	if game.over() and _say_t <= 0.0:
		return false
	return (w.local_blob as Node3D).global_position.distance_to(view.global_position) < NEAR


static func title(who: int) -> String:
	return PoolRegular.title(who) if PoolMatch.is_bot(who) else Net.player_name(who)


func names(side: int) -> String:
	return " & ".join(view.sync.game.side_players(side).map(title))


## Neuer Stand: ansagen, wie der letzte Stoß ausging.
func on_updated() -> void:
	var game := view.sync.game
	var key := [game.game_no * 1000 + game.match_state.round_no, game.shot, game.verdict.get("kind", &""), game.match_state.phase, game.match_state.turn]
	if key == _last:
		return
	var turned: bool = _last.is_empty() or key[4] != _last[4] or key[0] != _last[0]
	_last = key
	if not _near_enough():
		return
	var v := game.verdict
	var foul: bool = v.get("foul", false)
	if game.over():
		var line := tr("%s wins!") % " & ".join(game.match_state.winners.map(title))
		if v.get("kind") == PoolRules.EARLY:
			line = tr("Black went down too soon.") + " " + line
		_tell(line, UiKit.BUTTER, 6.0)
		if view.sync.me() in game.match_state.winners:
			Sfx.play("fanfare", null, -7.0)
			Fx.party([view.to_global(Vector3(0, PoolView.CLOTH + 0.5, 0))] as Array[Vector3], 60, false)
		return
	if not game.playing() or game.rolling:
		return
	var who := game.current()
	var next := tr("Your shot") if who == view.sync.me() else tr("%s to shoot") % title(who)
	var texts := {PoolRules.GOOD: tr("Nice! Go again"), PoolRules.SCRATCH: tr("Foul: the white went down"), PoolRules.WRONG: tr("Foul: wrong ball first"),
		PoolRules.AIR: tr("Foul: nothing hit"), &"time": tr("Too slow")}
	var what: String = texts.get(v.get("kind", &""), "")
	if v.get("kind") == PoolRules.GOOD:
		next = "" if v.get("by") == view.sync.me() else next
	if what != "" or turned:
		_tell(what + (" · " if what != "" and next != "" else "") + next, UiKit.CORAL if foul else UiKit.PAPER, SAY_S)
	if foul:
		_shake = 0.3
		Sfx.play("ui_deny", null, -8.0)
	elif who == view.sync.me() and turned:
		Sfx.play("ui_toggle", null, -6.0, 1.2)


func _near_enough() -> bool:
	var b: Node3D = view.sync.world.local_blob
	return b != null and (view.player.is_on() or b.global_position.distance_to(view.global_position) < NEAR)


func _tell(text: String, color: Color, seconds: float) -> void:
	_say = text
	_say_color = color
	_say_t = seconds


func _draw() -> void:
	var game := view.sync.game
	var mid := size.x * 0.5
	var y := 14.0
	var turn_side := game.side_of(game.current()) if game.playing() else -1
	for side in PoolRules.SIDES:
		var x := mid - MID * 0.5 - SIDE_W + 6.0 if side == 0 else mid + MID * 0.5 - 6.0
		var r := Rect2(x, y, SIDE_W, H)
		var on := side == turn_side
		draw_style_box(UiKit.box(UiKit.BUTTER if on else Color(UiKit.PAPER, 0.94), 16, 3 if on else 2, UiKit.INK, 4, 0), r)
		_side(side, r)
	# Uhr in der Mitte
	var c := Vector2(mid, y + H * 0.5)
	draw_circle(c, MID * 0.5 + 3.0, UiKit.INK)
	draw_circle(c, MID * 0.5, UiKit.PAPER)
	if game.playing():
		var left := clampf(game.match_state.time_left / PoolMatch.TURN_SECONDS, 0.0, 1.0)
		var hurry := game.match_state.time_left < 6.0 and not game.rolling
		draw_arc(c, MID * 0.5 - 5.0, -PI * 0.5, -PI * 0.5 + TAU * left, 40, UiKit.CORAL if hurry else UiKit.MINT, 6.0, true)
		_text(UiKit.font(&"title"), str(ceili(game.match_state.time_left)), c + Vector2(0, 8), 22, UiKit.CORAL if hurry else UiKit.INK)
	else:
		_text(UiKit.font(&"title"), "–", c + Vector2(0, 8), 22, UiKit.INK)
	if _say_t > 0.0 and _say != "":
		_pill(_say, Vector2(mid + sin(_shake * 60.0) * _shake * 18.0, y + H + 27.0), 18, _say_color, minf(_say_t * 3.0, 1.0))
	if view.player.is_on():
		_help(mid)


func _side(side: int, r: Rect2) -> void:
	var game := view.sync.game
	var own := PoolRules.left(game.table, side)
	var done := own.is_empty()
	var dots := PoolRules.PER_SIDE
	var out := -1.0 if side == 0 else 1.0
	var edge := r.position.x + 24.0 if side == 0 else r.end.x - 24.0
	for k in dots:
		var at := Vector2(edge - out * k * 23.0, r.get_center().y)
		draw_circle(at, 10.5, UiKit.INK)
		if done:
			draw_circle(at, 8.5, BLACK if k == 0 and game.table.down[PoolTable.BLACK] == 0 else Color(UiKit.INK, 0.25).blend(Color(UiKit.PAPER, 0.7)))
			if k == 0:
				draw_circle(at, 3.4, UiKit.PAPER)
			continue
		var there := k < own.size()
		draw_circle(at, 8.5, BALLS[side] if there else UiKit.SAND)
		if there and side == 1:            # halbe Kugeln tragen den Streifen
			draw_rect(Rect2(at + Vector2(-8.0, -9.0), Vector2(16.0, 4.2)), UiKit.PAPER)
			draw_rect(Rect2(at + Vector2(-8.0, 4.8), Vector2(16.0, 4.2)), UiKit.PAPER)
			draw_arc(at, 9.6, 0.0, TAU, 24, UiKit.INK, 2.2, true)
		elif there:
			draw_circle(at, 3.2, UiKit.PAPER)
	var font := UiKit.font(&"bold")
	var room := r.size.x - 24.0 - dots * 23.0 - 26.0
	var text := names(side)
	var fs := 18
	while fs > 11 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs -= 1
	var w := minf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, room)
	var x := r.position.x + 24.0 + dots * 23.0 if side == 0 else r.end.x - 24.0 - dots * 23.0 - w
	draw_string(font, Vector2(x, r.get_center().y + fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, room, fs, UiKit.INK)


func _help(mid: float) -> void:
	var p := view.player
	var y := size.y - 34.0
	if p.my_turn():
		var w := 340.0
		var r := Rect2(mid - w * 0.5, y - 62.0, w, 22.0)
		draw_style_box(UiKit.box(Color(UiKit.PAPER, 0.95), 11, 2, UiKit.INK, 3, 0), r)
		var power := p.power_now()
		if power > 0.02:
			var hot := UiKit.MINT.lerp(UiKit.BUTTER, clampf(power * 2.0, 0.0, 1.0)).lerp(UiKit.CORAL, clampf(power * 2.0 - 1.0, 0.0, 1.0))
			draw_style_box(UiKit.box(hot, 8, 0, UiKit.INK, 0, 0), Rect2(r.position + Vector2(4, 4), Vector2(maxf((w - 8.0) * power, 14.0), 14.0)))
		for k in [0.25, 0.5, 0.75]:
			draw_line(Vector2(r.position.x + w * k, r.position.y + 5.0), Vector2(r.position.x + w * k, r.end.y - 5.0), Color(UiKit.INK, 0.35), 2.0)
		_pill(tr("Mouse: aim · Hold LMB: power · RMB: from above · Shift: finer · E: step back"), Vector2(mid, y), 15, UiKit.PAPER, 0.95)
	else:
		_pill(tr("RMB: from above · E: step back"), Vector2(mid, y), 15, UiKit.PAPER, 0.9)


func _pill(text: String, at: Vector2, fs: int, color: Color, alpha: float) -> void:
	var font := UiKit.font(&"bold")
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 30.0
	var h := fs + 16.0
	draw_style_box(UiKit.box(Color(color, 0.95 * alpha), 14, 2, Color(UiKit.INK, alpha), 3 if alpha > 0.9 else 0, 0), Rect2(at - Vector2(w, h) * 0.5, Vector2(w, h)))
	_text(font, text, at + Vector2(0, fs * 0.36), fs, Color(UiKit.INK, alpha))


func _text(font: Font, text: String, at: Vector2, fs: int, color: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
