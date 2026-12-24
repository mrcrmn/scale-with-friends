class_name CurlingSync
extends Node
## „Rolling Release“ über das Netz: Der Host führt die Partie (CurlMatch), rechnet jeden Stuhl voraus und
## zählt, wer gerade wirklich vor ihm wischt. Übertragen werden der Schubs und zehnmal je Sekunde, wie
## weit gerechnet ist und wann gewischt wurde; Gäste rechnen genau das nach. Liegt als Kind „Curling“
## unter der Welt, damit der Node-Pfad auf allen Rechnern gleich ist. Der Ort (CurlingPlace) hängt darunter.

signal updated                 ## neuer Stand: Aufstellung, Zug, Wertung, Ende

const MID := Vector3(0, 0, -7.0)               ## Mitte der Anlage, für Abstände
const REACH := 16.0                            ## m: So nah muss man sein, um mitzumachen
const LOST := 26.0                             ## wer so weit weggeht, ist ausgestiegen
const HEAR := 45.0                             ## so weit feiert man mit
const SWEEP_REACH := 1.9                       ## m vom Stuhl bis zum Wischer
const SWEEP := [0.0, 0.7, 1.0]                 ## Stärke je Zahl der Wischer
const AIM_GAP := 1.0 / 15.0
const BEAT := 0.1                              ## s zwischen zwei Meldungen, wie weit gerechnet ist
const BOT_SKILL := 0.62
const BOT_LOOK := 1.3
const BOT_TURN := 0.9
const BOT_PULL := 0.9
const BOT_STEPS := 260                         ## Schritte je Physiktakt, die ein Bot vorausrechnet
const BOT_EYES := 0.2                          ## s, bis ein Bot beim Wischen neu nachsieht
const TAKE_ALONG := 0.78                       ## m: Wer im Weg steht, fliegt um

var world: Node
var game := CurlMatch.new()
var board := TownBoard.new(CurlMatch.COOP_CHAIRS * 5 + CurlMatch.LEGACY_SPOTS.size())
var place: CurlingPlace
var player: CurlingPlayer
var crew: CurlingCrew
var aims := {}                 ## Spieler → [Ansatz, Winkel, wie weit ausgeholt 0..1]
var brooms := {}               ## Spieler → true, solange er wischt
var drift := -1.0              ## Abweichung des eigenen Endstands vom Host beim letzten Stuhl (m)

var _pending := {}             ## Endstand vom Host, der auf den eigenen rollenden Stuhl wartet
var _aim_t := 0.0
var _beat := 0.0
var _watch_t := 0.0
var _bot: CurlBot
var _bot_t := 0.0
var _bot_ready := 0.0
var _bot_from := Vector2.ZERO
var _goal := ChairSheet.HOUSE                  ## hier soll der rollende Stuhl hin (für wischende Bots)
var _eyes := 0.0
var _bots_sweep := false
var _done_game := -1                           ## diese Partie ist schon eingetragen
var _flopped := false


func _init(w: Node) -> void:
	world = w
	name = "Curling"


func _ready() -> void:
	CurlingSounds.add()
	place = CurlingPlace.new(world)
	player = CurlingPlayer.new(self)
	add_child(place)
	add_child(player)
	crew = CurlingCrew.new(self)
	place.add_child(crew)
	player.let_through(place.rails)
	for spot: Array in CurlingSpot.SPOTS:
		place.add_child(CurlingSpot.new(self, spot[0], spot[1]))
	game.changed.connect(_on_changed)
	game.pushed.connect(_on_pushed)
	Net.player_registered.connect(_on_registered)
	Net.player_left.connect(_on_left)
	world.intern.watch(game.changed, game.state, game.losers, func() -> bool: return game.mode == CurlMatch.VERSUS, InternSync.CURLING)
	place.show_rows(CurlingPlace.rows(game, board, title), true)


func me() -> int:
	return Net.my_id()


## Entscheidet dieser Rechner (Host oder ohne Netz)?
func decides() -> bool:
	return not Net.is_online() or Net.is_host()


static func title(who: int) -> String:
	return CurlingCrew.title(who) if CurlMatch.is_bot(who) else Net.player_name(who)


# --- Wünsche ------------------------------------------------------------------------------------

func join() -> void:
	if decides():
		_do_join(me())
	else:
		_req_join.rpc_id(1)


func leave() -> void:
	if decides():
		game.leave(me())
	else:
		_req_leave.rpc_id(1)


## Anfangen oder Revanche.
func start() -> void:
	if decides():
		_do_start(me())
	else:
		_req_start.rpc_id(1)


func choose(mode: StringName) -> void:
	if decides():
		_do_choose(me(), mode)
	else:
		_req_choose.rpc_id(1, mode)


## Darf dieser Spieler die Spielart wechseln? Wartet schon jemand, entscheiden die Mitspieler.
func may_choose(who: int) -> bool:
	return not game.playing() and (game.state.has(who) or game.humans().is_empty())


func push(x: float, angle: float, power: float) -> void:
	var wish := {"x": x, "angle": angle, "power": power}
	if decides():
		game.push(me(), game.shot + 1, wish)
	elif game.may_push(me()):
		_req_push.rpc_id(1, game.shot + 1, wish)


## Wohin der eigene Spieler gerade zielt; alle sehen Stuhl und Pfeil dort.
func aim(x: float, angle: float, pull: float) -> void:
	aims[me()] = [x, angle, pull]
	if Net.is_online() and _aim_t <= 0.0:
		_aim_t = AIM_GAP
		_aim.rpc(me(), x, angle, pull)


func sweep(on: bool) -> void:
	if brooms.has(me()) == on:
		return
	_set_broom(me(), on)
	if Net.is_online():
		_broom.rpc(on)


@rpc("any_peer", "call_remote", "reliable")
func _req_join() -> void:
	if Net.is_host():
		_do_join(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _req_leave() -> void:
	if Net.is_host():
		game.leave(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _req_start() -> void:
	if Net.is_host():
		_do_start(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _req_choose(mode: StringName) -> void:
	if Net.is_host():
		_do_choose(multiplayer.get_remote_sender_id(), mode)


@rpc("any_peer", "call_remote", "reliable")
func _req_push(number: int, wish: Dictionary) -> void:
	if not Net.is_host():
		return
	var who := multiplayer.get_remote_sender_id()
	if not near(who) or not game.push(who, number, wish):
		_state.rpc_id(who, game.to_dict())


@rpc("any_peer", "call_remote", "reliable")
func _req_state() -> void:
	if Net.is_host():
		_state.rpc_id(multiplayer.get_remote_sender_id(), game.to_dict())


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _aim(who: int, x: float, angle: float, pull: float) -> void:
	var from := multiplayer.get_remote_sender_id()
	if (from == who or from == 1 and CurlMatch.is_bot(who)) and is_finite(x) and is_finite(angle) and is_finite(pull):
		aims[who] = [clampf(x, -ChairSheet.SHIFT, ChairSheet.SHIFT), clampf(angle, -ChairSheet.ANGLE, ChairSheet.ANGLE), clampf(pull, 0.0, 1.0)]


@rpc("any_peer", "call_remote", "reliable")
func _broom(on: bool) -> void:
	_set_broom(multiplayer.get_remote_sender_id(), on)


func _set_broom(who: int, on: bool) -> void:
	if on and game.state.has(who):
		brooms[who] = true
	else:
		brooms.erase(who)


func near(who: int, reach := REACH) -> bool:
	var blob: Blob = world.blobs.get(who)
	return blob != null and blob.global_position.distance_to(place.to_global(MID)) < reach


func _do_join(who: int) -> void:
	if near(who):
		game.join(who)


func _do_start(who: int) -> void:
	if near(who) and game.state.has(who):
		game.start()


func _do_choose(who: int, mode: StringName) -> void:
	if near(who) and may_choose(who):
		game.choose(mode)


# --- Host verteilt ------------------------------------------------------------------------------

func _on_pushed(number: int, p: Dictionary) -> void:
	_launched(int(p.by))
	if Net.is_online():
		_push.rpc(number, p)


func _on_changed() -> void:
	if game.over() and _done_game != game.game_no:
		_done_game = game.game_no
		_finish()
	_show()
	if Net.is_online() and Net.is_host():
		_state.rpc(game.to_dict())


func _on_registered(id: int) -> void:
	if Net.is_host() and id != 1:
		_state.rpc_id(id, game.to_dict())
		_book.rpc_id(id, board.to_dict())


func _on_left(id: int) -> void:
	aims.erase(id)
	brooms.erase(id)
	if Net.is_host():
		game.leave(id)


@rpc("authority", "call_remote", "reliable")
func _push(number: int, p: Dictionary) -> void:
	if not _pending.is_empty():
		_apply(_pending)
	if game.rolling and game.shot == number:
		return
	if game.rolling or game.shot != number - 1:
		_req_state.rpc_id(1)
		return
	game.play(number, p)
	_launched(int(p.by))
	updated.emit()


@rpc("authority", "call_remote", "unreliable_ordered")
func _progress(d: Dictionary) -> void:
	game.hear(d)


@rpc("authority", "call_remote", "reliable")
func _state(d: Dictionary) -> void:
	if game.rolling and int(d.get("shot", -1)) == game.shot and int(d.get("game", -1)) == game.game_no:
		game.hear({"shot": game.shot, "steps": int(d.get("ran", 0)), "sweeps": d.get("sweeps", [])})
		if d.has("push"):                  # mitten im Rollen hat nur die Aufstellung gewechselt
			game.state.apply_dict(d.get("match", {}))
			_show()
			return
		if not game.caught_up(d):
			_pending = d
			return
	_apply(d)


## Stand vom Host übernehmen; vorher vergleichen, wo die eigenen Stühle stehen.
func _apply(d: Dictionary) -> void:
	_pending = {}
	if game.rolling and not d.has("push") and int(d.get("shot", -1)) == game.shot and d.get("sheet") is Dictionary and not (d.get("wipe", false)):
		drift = game.sheet.distance_to(d.sheet)
	if game.apply_dict(d):
		_show()


@rpc("authority", "call_remote", "reliable")
func _book(d: Dictionary) -> void:
	board.load_dict(d)
	_show()


## Alles, was am Stand hängt: Tafel, Figuren, Besen, HUD.
func _show() -> void:
	for who: int in brooms.keys():
		if not game.state.has(who):
			brooms.erase(who)
	place.show_rows(CurlingPlace.rows(game, board, title))
	crew.dress()
	updated.emit()


func _launched(by: int) -> void:
	aims.erase(by)
	Sfx.play("whoosh", place.to_global(Vector3(0, 0.6, 0)), -6.0, 0.9)
	var b: Variant = world.blobs.get(by)
	if is_instance_valid(b) and (b as Blob).visual:
		(b as Blob).visual.squash(-2.5)


## Rekordtafel aus dem Spielstand.
func apply_save(d: Variant) -> void:
	board.load_dict(d)
	place.show_rows(CurlingPlace.rows(game, board, title), true)


# --- Ende ---------------------------------------------------------------------------------------

## Host: Koop kommt auf die Rekordtafel, gefeiert wird immer.
func _finish() -> void:
	var names: Array = []
	var kind := &""
	var points := 0
	if game.mode == CurlMatch.COOP:
		names = game.state.players.map(title)
		points = game.score(0)
		if game.humans().size() > 0 and points > 0:
			kind = board.submit(" & ".join(names), points, world.day_night.clock.day)
	else:
		names = game.state.winners.map(title)
		points = game.score(game.side_of(game.state.winners[0])) if not game.state.winners.is_empty() else 0
	if Net.is_online():
		_ended.rpc(names, points, kind, board.to_dict(), game.mode)
	_celebrate(names, points, kind, game.mode)


@rpc("authority", "call_remote", "reliable")
func _ended(names: Array, points: int, kind: StringName, book: Dictionary, mode: StringName) -> void:
	board.load_dict(book)
	_celebrate(names, points, kind, mode)


func _celebrate(names: Array, points: int, kind: StringName, mode: StringName) -> void:
	var headline := Fmt.t("%s: %d points") % [" & ".join(names), points]
	var blob: Blob = world.local_blob
	if blob == null or blob.global_position.distance_to(place.to_global(MID)) > HEAR:
		if kind == &"record" and world.hud:
			world.hud.toast(Fmt.t("Rolling Release record – %s") % headline, UiKit.BUTTER)
		return
	place.cheer(4.0)
	var spots: Array[Vector3] = [place.to_global(Vector3(-1.6, 1.4, -11.0)), place.to_global(Vector3(1.6, 1.4, -11.0))]
	if kind == &"record":
		Sfx.play("fanfare_big", null, -6.0)
		GamePlace.banner(Fmt.t("NEW TOWN RECORD · ROLLING RELEASE"), headline, UiKit.CORAL, Milestones.Tier.HUGE)
		Fx.party(spots, 140, true)
	elif mode == CurlMatch.COOP and points < CurlMatch.GOAL:
		Sfx.play("fail", null, -9.0)
	else:
		Sfx.play("fanfare", null, -7.0)
		Fx.party(spots, 80, false)


# --- Ablauf -------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_aim_t -= delta
	if decides():
		if game.rolling:
			game.set_sweep(SWEEP[mini(sweepers().size(), SWEEP.size() - 1)])
		game.step(delta)
		_play_bots(delta)
		_watch(delta)
		_beat -= delta
		if game.rolling and _beat <= 0.0 and Net.is_online():
			_beat = BEAT
			_progress.rpc(game.progress())
	else:
		game.follow(delta)
		if not _pending.is_empty() and game.caught_up(_pending):
			_apply(_pending)
	place.hear(game.sheet.hits)
	if place.watched(delta) or player.is_on():
		place.show_game(game, aims.get(game.current(), []), brooms.size() if game.rolling else 0, delta)
	_take_along()


## Wer gerade wirklich wischt: richtige Seite und nah genug am rollenden Stuhl.
func sweepers() -> Array[int]:
	var out: Array[int] = []
	var c := game.sheet.live_chair()
	if not game.rolling or c == null or not c.on():
		return out
	for who: int in brooms:
		if game.side_of(who) == game.pushing_side() and where(who).distance_to(c.p) < SWEEP_REACH:
			out.append(who)
	return out


## Wo jemand auf der Bahn steht (Bahnkoordinaten).
func where(who: int) -> Vector2:
	if CurlMatch.is_bot(who):
		return crew.where(who)
	var blob: Blob = world.blobs.get(who)
	return place.on_sheet(blob.global_position) if blob else Vector2.INF


## Platz auf der Bahn für diesen Mitspieler: [Stelle, wohin er schaut], [] = steht frei herum.
func post_of(who: int) -> Array:
	if not game.playing():
		return []
	var side := game.side_of(who)
	var i := game.side_players(side).find(who)
	var s := -1.0 if i % 2 == 0 else 1.0
	var row := floorf(i / 2.0)
	var c := game.sheet.live_chair()
	if game.rolling and c:
		if side == game.pushing_side():
			var ahead := c.v * 0.22
			var y := minf(c.p.y + 0.40 - row * 0.95, ChairSheet.END - 0.75) if c.on() else minf(where(who).y, ChairSheet.END - 0.75)
			return [Vector2(clampf(c.p.x + s * 0.68, -1.95, 1.95), y) + ahead * float(c.on()), Vector2(c.p.x, y + 1.0)]
	elif who == game.current():
		var a: Array = aims.get(who, [0.0, 0.0, 0.0])
		return [Vector2(float(a[0]) - sin(a[1]) * 0.8, -0.88 - 0.22 * float(a[2])), Vector2(float(a[0]) + sin(a[1]) * 3.0, 3.0)]
	elif side == game.side_of(game.current()):
		return [Vector2(s * 1.05, 3.3 + row * 1.2), Vector2(0.0, 0.0)]
	return [Vector2(s * 2.35, 7.4 + row * 1.2), c.p if game.rolling and c else Vector2.ZERO]


## Wer im Weg steht und nicht mitspielt, wird umgefahren.
func _take_along() -> void:
	var c := game.sheet.live_chair()
	var b: Blob = world.local_blob
	if not game.rolling or c == null or not c.on() or b == null or game.state.has(me()):
		_flopped = false
		return
	if _flopped or b.is_ragdoll() or b.vehicle or c.v.length() < 0.7:
		return
	var way := place.on_sheet(b.global_position) - c.p
	if way.length() < TAKE_ALONG and absf(b.global_position.y - place.to_global(Vector3.UP * CurlingPlace.TOP).y) < 0.7:
		_flopped = true
		b.flop(place.global_basis * Vector3(c.v.x, 1.2, -c.v.y) * 0.9)
		Sfx.play("curl_bump", b.global_position, -2.0)


func _watch(delta: float) -> void:
	_watch_t -= delta
	if _watch_t > 0.0:
		return
	_watch_t = 1.0
	for who in game.humans():
		if not near(who, LOST):
			game.leave(who)


# --- Bots ---------------------------------------------------------------------------------------

## Bot am Zug: schaut (und rechnet dabei), richtet den Stuhl aus, holt aus. Danach wischen Bots mit.
func _play_bots(delta: float) -> void:
	if game.rolling:
		_bot = null
		_sweep_bots(delta)
		return
	_bots_sweep = false
	for who: int in brooms.keys():
		if CurlMatch.is_bot(who):
			_set_broom(who, false)
	var who := game.current()
	if not game.may_push(who) or not CurlMatch.is_bot(who):
		_bot = null
		if who > 0:
			_goal = ChairSheet.HOUSE
		return
	if _bot == null:
		_bot = CurlBot.new(game.sheet, game.side_of(who), game.pull_of(game.shot + 1), game.heavy_next(), BOT_SKILL)
		_bot_t = 0.0
		_bot_ready = -1.0
		_bot_from = Vector2(randf_range(-0.5, 0.5), randf_range(-0.10, 0.10))
	_bot_t += delta
	# Erst losschieben, wenn die Figur auch hinter dem Stuhl steht
	var there := crew.where(who).distance_to(Vector2(0, -0.9)) < 1.4 or _bot_t > 6.0
	if _bot_ready < 0.0 and _bot.think(BOT_STEPS) and _bot_t > BOT_LOOK and there:
		_bot_ready = _bot_t
	var x := _bot_from.x
	var angle := _bot_from.y + 0.02 * sin(_bot_t * 1.7)
	var pull := 0.0
	if _bot_ready >= 0.0:
		var t := _bot_t - _bot_ready
		var k := smoothstep(0.0, BOT_TURN, t)
		x = lerpf(x, _bot.x, k)
		angle = lerpf(angle, _bot.angle, k)
		pull = smoothstep(BOT_TURN + 0.2, BOT_TURN + 0.2 + BOT_PULL, t) * _bot.power
		if t > BOT_TURN + BOT_PULL + 0.35:
			var b := _bot
			_bot = null
			_goal = b.target
			game.push(who, game.shot + 1, {"x": b.x, "angle": b.angle, "power": b.power})
			return
	aims[who] = [x, angle, pull]
	if Net.is_online() and _aim_t <= 0.0:
		_aim_t = AIM_GAP
		_aim.rpc(who, x, angle, pull)


func _sweep_bots(delta: float) -> void:
	_eyes -= delta
	if _eyes <= 0.0:
		_eyes = BOT_EYES
		_bots_sweep = CurlBot.should_sweep(game.sheet, _goal)
	for who in game.side_players(game.pushing_side()):
		if CurlMatch.is_bot(who) and brooms.has(who) != _bots_sweep:
			_set_broom(who, _bots_sweep)
			if Net.is_online():
				_bot_broom.rpc(who, _bots_sweep)


@rpc("authority", "call_remote", "reliable")
func _bot_broom(who: int, on: bool) -> void:
	_set_broom(who, on)
