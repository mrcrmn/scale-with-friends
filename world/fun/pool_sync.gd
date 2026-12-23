class_name PoolSync
extends Node
## Billard über das Netz: Der Host führt die Partie (PoolMatch) und die Bots. Übertragen werden Winkel
## und Stärke, jeder rechnet den Stoß selbst; am Ende gelten die Positionen des Hosts. Liegt als Kind
## „Pool“ unter der Welt, damit der Node-Pfad auf allen Rechnern gleich ist.
## Den Tisch stellt place() auf: Kneipe mit Bar.POOL, zum Prüfen --pool.

signal updated                 ## neuer Stand: Aufstellung, Zug, Wertung, Ende

const REACH := 5.0             ## m vom Tisch; weiter weg spielt niemand mit (Prüfung auf dem Host)
const LOST := 14.0             ## wer so weit weggeht, ist ausgestiegen
const AIM_GAP := 1.0 / 15.0    ## s zwischen zwei Meldungen, wohin jemand zielt
const BOT_SKILL := 0.5
const BOT_LOOK := 1.1          ## s, die ein Bot mindestens schaut …
const BOT_TURN := 0.9          ## … den Queue dreht …
const BOT_PULL := 0.7          ## … und ausholt
const BOT_STEPS := 40          ## Schritte je Physiktakt, die ein Bot vorausrechnet (gut 0,5 ms)

var world: Node
var game := PoolMatch.new()
var view: PoolView             ## null, solange kein Tisch steht
var aims := {}                 ## Spieler → [Winkel, wie weit ausgeholt 0..1]
var drift := -1.0              ## Abweichung des eigenen Endstands vom Host beim letzten Stoß (m), −1 = keiner

var _pending := {}             ## Stand vom Host, der auf die eigenen rollenden Kugeln wartet
var _aim_t := 0.0
var _watch_t := 0.0
var _bot: PoolBot
var _bot_t := 0.0
var _bot_ready := 0.0          ## Zeitpunkt, ab dem er dreht
var _bot_from := 0.0


func _init(w: Node) -> void:
	world = w
	name = "Pool"


func _ready() -> void:
	game.changed.connect(_on_changed)
	game.struck.connect(_on_struck)
	Net.player_registered.connect(_on_registered)
	Net.player_left.connect(_on_left)


func me() -> int:
	return Net.my_id()


## Entscheidet dieser Rechner (Host oder ohne Netz)?
func decides() -> bool:
	return not Net.is_online() or Net.is_host()


# --- Tisch --------------------------------------------------------------------------------------

## Tisch aufstellen: Ursprung am Boden in der Mitte, lange Seite entlang X von at. ceiling: Höhe der
## Decke über dem Boden für die Ketten der Lampe, 0 = die Lampe hängt an einem eigenen Gestell.
func place(parent: Node3D, at: Transform3D, ceiling := 0.0) -> PoolView:
	if view and is_instance_valid(view):
		view.queue_free()
	view = PoolView.new(self, ceiling)
	view.transform = at
	parent.add_child(view)
	updated.emit()
	return view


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


## Anstoß oder Revanche.
func start() -> void:
	if decides():
		_do_start(me())
	else:
		_req_start.rpc_id(1)


## Andere Spielart auf den Tisch legen.
func choose(kind: StringName) -> void:
	if decides():
		_do_choose(me(), kind)
	else:
		_req_choose.rpc_id(1, kind)


## Darf dieser Spieler die Spielart wechseln? Wartet schon jemand auf den Anstoß, entscheiden die Mitspieler.
func may_choose(who: int) -> bool:
	return not game.playing() and (game.match_state.has(who) or game.humans().is_empty())


## Stoß des eigenen Spielers. Beim Gast rollt es sofort, der Host bestätigt oder schickt den alten Stand.
func shoot(angle: float, power: float) -> bool:
	var n := game.shot + 1
	if decides():
		return game.shoot(me(), n, angle, power)
	if not game.may_shoot(me()) or not _pending.is_empty():
		return false
	game.play(n, angle, power)
	_show_strike()
	_req_shot.rpc_id(1, n, angle, power)
	return true


## Wohin der eigene Spieler gerade zielt; die anderen sehen den Queue dort liegen.
func aim(angle: float, pull: float) -> void:
	aims[me()] = [angle, pull]
	if Net.is_online() and _aim_t <= 0.0:
		_aim_t = AIM_GAP
		_aim.rpc(me(), angle, pull)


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
func _req_choose(kind: StringName) -> void:
	if Net.is_host():
		_do_choose(multiplayer.get_remote_sender_id(), kind)


@rpc("any_peer", "call_remote", "reliable")
func _req_shot(number: int, angle: float, power: float) -> void:
	if not Net.is_host():
		return
	var who := multiplayer.get_remote_sender_id()
	if not near(who) or not game.shoot(who, number, angle, power):
		_state.rpc_id(who, game.to_dict())


@rpc("any_peer", "call_remote", "reliable")
func _req_state() -> void:
	if Net.is_host():
		_state.rpc_id(multiplayer.get_remote_sender_id(), game.to_dict())


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _aim(who: int, angle: float, pull: float) -> void:
	var from := multiplayer.get_remote_sender_id()
	if (from == who or from == 1 and PoolMatch.is_bot(who)) and is_finite(angle) and is_finite(pull):
		aims[who] = [angle, clampf(pull, 0.0, 1.0)]


## Steht dieser Spieler am Tisch?
func near(who: int, reach := REACH) -> bool:
	var blob: Blob = world.blobs.get(who)
	return view != null and blob != null and blob.global_position.distance_to(view.global_position) < reach


func _do_join(who: int) -> void:
	if near(who):
		game.join(who)


func _do_start(who: int) -> void:
	if near(who) and game.match_state.has(who):
		game.start()


func _do_choose(who: int, kind: StringName) -> void:
	if near(who) and may_choose(who):
		game.choose(kind)


# --- Host verteilt ------------------------------------------------------------------------------

func _on_struck(number: int, angle: float, power: float) -> void:
	_show_strike()
	if Net.is_online():
		_shot.rpc(number, angle, power)


func _on_changed() -> void:
	if view:
		view.settle_to(game.table)
	updated.emit()
	if Net.is_online() and Net.is_host():
		_state.rpc(game.to_dict())


func _on_registered(id: int) -> void:
	if Net.is_host() and id != 1:
		_state.rpc_id(id, game.to_dict())


func _on_left(id: int) -> void:
	aims.erase(id)
	if Net.is_host():
		game.leave(id)


@rpc("authority", "call_remote", "reliable")
func _shot(number: int, angle: float, power: float) -> void:
	if game.rolling and game.shot == number:
		return   # der eigene, rollt schon
	if not _pending.is_empty():
		_apply(_pending)
	if game.rolling or game.shot != number - 1:
		_req_state.rpc_id(1)
		return
	game.play(number, angle, power)
	_show_strike()


@rpc("authority", "call_remote", "reliable")
func _state(d: Dictionary) -> void:
	if game.rolling and int(d.get("shot", -1)) == game.shot:
		if d.has("rolling"):   # mitten im Stoß hat nur die Aufstellung gewechselt
			game.match_state.apply_dict(d.get("match", {}))
			updated.emit()
			return
		if not game.table.at_rest():
			_pending = d
			return
	_apply(d)


## Stand vom Host übernehmen; vorher vergleichen, wo die eigenen Kugeln liegen.
func _apply(d: Dictionary) -> void:
	_pending = {}
	if game.rolling and game.table.at_rest() and int(d.get("shot", -1)) == game.shot and d.get("end") is Dictionary:
		drift = game.table.distance_to(d.end)
	if not game.apply_dict(d):
		return
	if view:
		view.settle_to(game.table)
	updated.emit()


# --- Ablauf -------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if view == null:
		return
	_aim_t -= delta
	game.step(delta, decides())
	view.hear(game.table.hits)
	if not _pending.is_empty() and game.table.at_rest():
		_apply(_pending)
	if decides():
		_play_bots(delta)
		_watch(delta)


func _show_strike() -> void:
	aims.erase(game.current())
	if view:
		view.strike()


## Wer den Tisch weit hinter sich lässt oder weg ist, spielt nicht mehr mit.
func _watch(delta: float) -> void:
	_watch_t -= delta
	if _watch_t > 0.0:
		return
	_watch_t = 1.0
	for who in game.humans():
		if not near(who, LOST):
			game.leave(who)


## Bot am Zug: schaut (und rechnet dabei), dreht den Queue zum gewählten Stoß, holt aus.
func _play_bots(delta: float) -> void:
	var who := game.current()
	if not game.playing() or game.rolling or game.pause > 0.0 or not PoolMatch.is_bot(who) or who == 0:
		_bot = null
		return
	if _bot == null:
		_bot = PoolBot.new(game.table, game.side_of(who), BOT_SKILL, -1, game.shot == 0)
		_bot_t = 0.0
		_bot_ready = -1.0
		_bot_from = _bot.angle + randf_range(0.25, 0.7) * (1.0 if randf() < 0.5 else -1.0)
	_bot_t += delta
	if _bot_ready < 0.0:
		if _bot.think(BOT_STEPS) and _bot_t > BOT_LOOK:
			_bot_ready = _bot_t
	var angle := _bot_from + 0.08 * sin(_bot_t * 1.7)
	var pull := 0.0
	if _bot_ready >= 0.0:
		var t := _bot_t - _bot_ready
		angle = lerp_angle(angle, _bot.angle, smoothstep(0.0, BOT_TURN, t))
		pull = smoothstep(BOT_TURN + 0.2, BOT_TURN + 0.2 + BOT_PULL, t) * _bot.power
		if t > BOT_TURN + BOT_PULL + 0.35:
			var b := _bot
			_bot = null
			game.shoot(who, game.shot + 1, b.angle, b.power)
			return
	aims[who] = [angle, pull]
	if Net.is_online() and _aim_t <= 0.0:
		_aim_t = AIM_GAP
		_aim.rpc(who, angle, pull)
