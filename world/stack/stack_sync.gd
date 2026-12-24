class_name StackSync
extends Node
## „Full Stack“ über das Netz: Der Host führt die Partie (StackMatch). Das Pendel des Krans folgt allein
## aus der Uhr des Zugs, deshalb schickt der Werfer nur, zu welcher Uhrzeit er losgelassen hat, und der
## Host rechnet den Treffer aus. Liegt als Kind „Stack“ unter der Welt, damit der Node-Pfad auf allen
## Rechnern gleich ist. Der Ort (StackPlace) hängt darunter.

signal updated                 ## neuer Stand: Aufstellung, Zug, Lage, Ende

const REACH := 7.0                             ## m vom Teller: So nah muss man sein, um mitzumachen
const LOST := 13.0                             ## wer so weit weggeht, ist ausgestiegen
const HEAR := 45.0
const BOT_SKILL := 0.6
## Plätze der Übrigen rund um den Teller (Winkel ab +Z Richtung +X)
const SEATS: Array[float] = [-1.55, 1.85, 2.55]
const SEAT_R := 1.22

var world: Node
var game := StackMatch.new()
var board := TownBoard.new(StackMatch.CEILING)
var fell_on := 0                               ## Spieltag des letzten Einsturzes (Schild an der Tafel)
var place: StackPlace
var player: StackPlayer
var crew: StackCrew
var bot_skill := BOT_SKILL

var _bot: StackBot
var _bot_for := -1
var _watch_t := 0.0
var _done_game := -1
var _marks := {}                               ## Marken, die in dieser Partie schon gefeiert sind
var _late := {}                                ## Ende, das erst nach dem Fall gefeiert wird


func _init(w: Node) -> void:
	world = w
	name = "Stack"


func _ready() -> void:
	StackSounds.add()
	place = StackPlace.new(world)
	player = StackPlayer.new(self)
	add_child(place)
	add_child(player)
	crew = StackCrew.new(self)
	place.add_child(crew)
	for spot: Array in StackSpot.SPOTS:
		place.add_child(StackSpot.new(self, spot[0], spot[1]))
	game.changed.connect(_on_changed)
	game.shaken.connect(_on_shaken)
	Net.player_registered.connect(_on_registered)
	Net.player_left.connect(_on_left)
	world.intern.watch(game.changed, game.state, game.losers, func() -> bool: return game.mode == StackMatch.VERSUS, InternSync.STACK)
	fell_on = _today()
	_show(true)


func me() -> int:
	return Net.my_id()


## Entscheidet dieser Rechner (Host oder ohne Netz)?
func decides() -> bool:
	return not Net.is_online() or Net.is_host()


static func title(who: int) -> String:
	return StackCrew.title(who) if StackMatch.is_bot(who) else Net.player_name(who)


func _today() -> int:
	return world.day_night.clock.day if world.day_night else 1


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


func may_choose(who: int) -> bool:
	return not game.playing() and (game.state.has(who) or game.humans().is_empty())


## Lage fallen lassen, so wie der Kran gerade zu sehen ist.
func drop() -> void:
	if not game.may_drop(me()) or place.tower.busy():
		return
	var at := game.clock
	place.pull_lever()
	if decides():
		game.drop(me(), game.number + 1, at)
		return
	# Nicht auf den Host warten: Die Lage fällt schon, ihr Ergebnis kommt nach
	var turn := fposmod(float(hash(Vector2i(game.salt, game.number))) * 0.001, TAU)
	place.tower.release(game.number + 1, game.hook_at(at), game.layer_next(), turn, game.tower.height())
	_req_drop.rpc_id(1, game.number + 1, at)


func shake() -> void:
	if decides():
		_do_shake(me())
	elif game.may_shake(me()):
		_req_shake.rpc_id(1)


## Teller ruhig halten (Koop).
func hold(on: bool) -> void:
	if game._holding.has(me()) == on:
		return
	game.hold(me(), on)
	if Net.is_online():
		_hold.rpc(on)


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
func _req_drop(n: int, at: float) -> void:
	if not Net.is_host():
		return
	var who := multiplayer.get_remote_sender_id()
	if not near(who) or not game.drop(who, n, at):
		_state.rpc_id(who, game.to_dict())


@rpc("any_peer", "call_remote", "reliable")
func _req_shake() -> void:
	if Net.is_host():
		_do_shake(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _hold(on: bool) -> void:
	game.hold(multiplayer.get_remote_sender_id(), on)


func near(who: int, reach := REACH) -> bool:
	var blob: Blob = world.blobs.get(who)
	return blob != null and blob.global_position.distance_to(place.global_position) < reach


func _do_join(who: int) -> void:
	if near(who):
		game.join(who)


func _do_start(who: int) -> void:
	if near(who) and game.state.has(who):
		game.start()


func _do_choose(who: int, mode: StringName) -> void:
	if near(who) and may_choose(who):
		game.choose(mode)


func _do_shake(who: int) -> void:
	if near(who):
		game.shake(who)


# --- Host verteilt ------------------------------------------------------------------------------

func _on_changed() -> void:
	if game.over() and _done_game != game.game_no:
		_done_game = game.game_no
		_finish()
	_show()
	if Net.is_online() and Net.is_host():
		_state.rpc(game.to_dict())


func _on_shaken(who: int) -> void:
	_rattle(who)
	if Net.is_online() and Net.is_host():
		_shook.rpc(who)


@rpc("authority", "call_remote", "reliable")
func _shook(who: int) -> void:
	_rattle(who)


func _rattle(who: int) -> void:
	place.rattle()
	if player.panel:
		player.panel.on_shaken(who)


func _on_registered(id: int) -> void:
	if Net.is_host() and id != 1:
		_state.rpc_id(id, game.to_dict())
		_book.rpc_id(id, board.to_dict(), fell_on)


func _on_left(id: int) -> void:
	if Net.is_host():
		game.leave(id)


@rpc("authority", "call_remote", "reliable")
func _state(d: Dictionary) -> void:
	if game.apply_dict(d):
		_show()


@rpc("authority", "call_remote", "reliable")
func _book(d: Dictionary, fell: int) -> void:
	board.load_dict(d)
	fell_on = fell
	_show(true)


func _show(instant := false) -> void:
	if game.number == 0:
		_marks.clear()
	place.show_rows(StackPlace.rows(game, board, title), instant)
	place.show_days(_today() - fell_on)
	updated.emit()


# --- Spielstand ---------------------------------------------------------------------------------

## Der Turm bleibt stehen, bis jemand neu anfängt.
func to_save() -> Dictionary:
	return {"board": board.to_dict(), "fell": fell_on, "tower": game.remains()}


func apply_save(d: Variant) -> void:
	if not (d is Dictionary):
		return
	board.load_dict(d.get("board"))
	fell_on = clampi(int(d.get("fell", _today())), 0, _today())
	if d.get("tower") is Dictionary and not (d.tower as Dictionary).is_empty():
		game.tower.apply_dict(d.tower)
	_show(true)


# --- Ende ---------------------------------------------------------------------------------------

## Host: Koop kommt auf die Rekordtafel, ein Einsturz auf das Schild. Gefeiert wird, wenn alles liegt.
func _finish() -> void:
	var names: Array = []
	var kind := &""
	if not game.fallen.is_empty():
		fell_on = _today()
	if game.mode == StackMatch.COOP:
		names = game.state.players.map(title)
		if game.humans().size() > 0 and game.best > 0:
			kind = board.submit(" & ".join(names), game.best, _today())
	else:
		names = game.state.winners.map(title)
	if Net.is_online():
		_ended.rpc(names, game.best, kind, board.to_dict(), fell_on, game.mode)
	_late = {"names": names, "layers": game.best, "kind": kind, "mode": game.mode, "t": 0.0}


@rpc("authority", "call_remote", "reliable")
func _ended(names: Array, layers: int, kind: StringName, book: Dictionary, fell: int, mode: StringName) -> void:
	board.load_dict(book)
	fell_on = fell
	_late = {"names": names, "layers": layers, "kind": kind, "mode": mode, "t": 0.0}


func _celebrate(e: Dictionary) -> void:
	_show()
	var line := Fmt.t("%s: %d layers") % [" & ".join(e.names), int(e.layers)]
	var blob: Blob = world.local_blob
	if blob == null or blob.global_position.distance_to(place.global_position) > HEAR:
		if e.kind == &"record" and world.hud:
			world.hud.toast(Fmt.t("Full Stack record – %s") % line, UiKit.BUTTER)
		return
	place.cheer(4.0)
	var spots: Array[Vector3] = [place.to_global(Vector3(-1.4, 1.6, 0.6)), place.to_global(Vector3(1.4, 1.6, 0.6))]
	if e.kind == &"record" and int(e.layers) >= 5:
		Sfx.play("fanfare_big", null, -6.0)
		GamePlace.banner(Fmt.t("NEW TOWN RECORD · FULL STACK"), line, UiKit.CORAL, Milestones.Tier.HUGE)
		Fx.party(spots, 140, true)
	elif e.mode == StackMatch.VERSUS or e.kind != &"game":
		Sfx.play("fanfare", null, -8.0)
		Fx.party(spots, 70, false)


## Lage liegt (auf jedem Rechner): neue Marke auf der Messlatte?
func on_landed(_result: Dictionary) -> void:
	var mark := place.mark_at(game.tower.height()) if game.fallen.is_empty() else &""
	if mark != &"" and not _marks.has(mark):
		_marks[mark] = true
		place.pop(Vector3(0.75, StackPlace.PLATE + game.tower.height() + 0.1, 0), StackPlace.mark_name(mark), UiKit.BUTTER, true)
		Sfx.play("coin", place.to_global(Vector3(0, 2, 0)), -5.0)
		place.cheer(1.8)
	if player.panel:
		player.panel.on_landed()


# --- Ablauf -------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	game.step(delta, decides())
	if decides():
		_play_bots()
		_watch(delta)
	if not _late.is_empty() and not place.tower.busy():
		_late.t += delta
		if _late.t > 1.0:
			var e := _late
			_late = {}
			_celebrate(e)


func _process(delta: float) -> void:
	if place.watched(delta) or player.is_on() or place.tower.busy():
		place.show_game(game, delta)


## Platz für diesen Mitspieler: [Stelle, wohin er schaut], [] = steht frei herum.
func post_of(who: int) -> Array:
	if not game.playing():
		return []
	var hub := Vector3(0, StackPlace.FLOOR, 0)
	if who == game.current():
		return [StackPlace.CONSOLE + Basis(Vector3.UP, StackPlace.CONSOLE_YAW) * Vector3(0.0, 0, 0.78), hub]
	var others := game.state.players.filter(func(p: int) -> bool: return p != game.current())
	var a := SEATS[others.find(who) % SEATS.size()]
	return [Vector3(sin(a) * SEAT_R, StackPlace.FLOOR, cos(a) * SEAT_R), hub]


func _watch(delta: float) -> void:
	_watch_t -= delta
	if _watch_t > 0.0:
		return
	_watch_t = 1.0
	place.show_days(_today() - fell_on)
	for who in game.humans():
		if not near(who, LOST):
			game.leave(who)


func _play_bots() -> void:
	var who := game.current()
	if not game.playing() or not StackMatch.is_bot(who) or game.pause > 0.0:
		_bot_for = -1
		return
	if _bot == null:
		_bot = StackBot.new(bot_skill)
	_bot.skill = bot_skill
	if _bot_for != game.number:
		_bot_for = game.number
		_bot.plan(game)
	if game.clock >= _bot.release and not place.tower.busy():
		place.pull_lever()
		game.drop(who, game.number + 1, game.clock)
