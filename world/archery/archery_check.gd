class_name ArcheryCheck
extends Node
## --archerytest: Host und Gast schießen eine Partie „Moving Targets“ gegeneinander und vergleichen, was
## sie wissen. Der Host hat schon vor dem Beitritt geübt (die Pfeile kleben beim Gast), der Gast schickt
## auch Verbotenes und geht am Ende mitten in der Revanche. Exit-Code 0/1.

const TIMEOUT := 60.0              ## s ohne jeden Fortschritt
const ALONE := 200.0               ## s, die der Host auf den Gast wartet (auf einem vollen Rechner lädt der lange)
const HASTE := 3.0                 ## so viel schneller läuft die Zeit im Test
const PORTION := 0.8               ## s, die ein Netzpaket höchstens braucht

var world: Node
var sync: ArcherySync
var bot: ArcheryBot
var _t := 0.0
var _was := []                     ## Stand, an dem man Fortschritt erkennt
var _over := false
var _stage := 0                    ## so weit ist die Gegenseite
var _report := {}
var _shoots := false
var _fresh := false


func _init(w: Node) -> void:
	world = w
	sync = w.archery
	name = "ArcheryCheck"


func _ready() -> void:
	Engine.time_scale = HASTE
	if Net.is_host():
		_host.call_deferred()
	else:
		_guest.call_deferred()


func _process(dt: float) -> void:
	_t += dt / HASTE
	var now := [_stage, Net.players.size(), sync.play.state.round_no, sync.play.state.turn, sync.play.arrows]
	if now != _was:
		_was = now
		_t = 0.0
	if _t > (TIMEOUT if Net.players.size() > 1 else ALONE) and not _over:
		_finish(false, "Zeitüberschreitung (Stufe %d, Runde %d, am Stand %s, Entfernungen %s)" % [_stage, sync.play.state.round_no, sync.play.state.players, _far()])
	if _shoots and bot:
		bot.aim_and_shoot()


# --- Host ---------------------------------------------------------------------------------------

func _host() -> void:
	if not await _start():
		return
	_shoots = true
	if not await _until(func() -> bool: return sync.play.stuck.size() >= 3):
		return
	_shoots = false
	print("ARCHERYTEST Host übt allein: %d Pfeile kleben, Gäste: %d" % [sync.play.stuck.size(), Net.players.size() - 1])
	if not await _until(func() -> bool: return _stage >= 1 and sync.play.state.players.size() == 2):
		return
	await _wait(PORTION)
	sync.ask_start()
	_shoots = true
	if not await _until(func() -> bool: return sync.play.state.phase == MatchState.Phase.OVER):
		return
	_shoots = false
	await _wait(PORTION)
	_ask.rpc()
	if not await _until(func() -> bool: return not _report.is_empty()):
		return
	var mine := _facts()
	if mine != _report:
		_finish(false, "verschieden: %s ≠ %s" % [mine, _report])
		return
	var s := sync.play.state
	if s.score(s.players[0]) + s.score(s.players[1]) <= 0 or sync.book.best.is_empty():
		_finish(false, "niemand hat getroffen")
		return
	print("ARCHERYTEST gleich: %s, Rekorde %d" % [mine, sync.book.best.size()])
	if not _check_save():
		return
	sync.ask_start()
	_tell(2)
	if not await _until(func() -> bool: return sync.play.state.players.size() == 1):
		return
	if sync.play.state.current() != Net.my_id():
		_finish(false, "nach dem Aussteigen ist niemand dran")
		return
	_finish(true, "Host: Partie, Rekorde und Aussteigen stimmen")


func _check_save() -> bool:
	var before := sync.book.to_dict()
	var d := SaveGame.decode(SaveGame.encode(world.saver.capture().merged({"version": 1})))
	sync.apply_book((d.get("world", {}) as Dictionary).get("archery"))
	if sync.book.to_dict() != before:
		_finish(false, "Rekorde im Spielstand anders: %s ≠ %s" % [sync.book.to_dict(), before])
		return false
	return true


# --- Gast ---------------------------------------------------------------------------------------

func _guest() -> void:
	if not await _until(func() -> bool: return world.sync.has_snapshot and world.local_blob != null):
		return
	print("ARCHERYTEST Gast: %d Pfeile kleben schon beim Beitritt" % sync.place.stuck_count())
	if not await _until(func() -> bool: return sync.place.stuck_count() >= 3):
		return
	# Noch einmal wie frisch beigetreten: alles weg und nur aus dem Zustand des Hosts aufbauen
	await _wait(PORTION)
	sync.place.clear_arrows()
	_want_snapshot.rpc_id(1)
	if not await _until(func() -> bool: return _fresh):
		return
	if sync.place.stuck_count() < 3:
		_finish(false, "die Pfeile von vorher fehlen")
		return
	if not await _start():
		return
	_tell(1)
	if not await _until(func() -> bool: return sync.play.playing()):
		return
	_cheat()
	_shoots = true
	if not await _until(func() -> bool: return _stage >= 2):
		return
	_shoots = false
	await _wait(PORTION)
	sync.ask_leave()
	if not await _until(func() -> bool: return not sync.hand.holds()):
		return
	await _wait(PORTION)
	_finish(true, "Gast: mitgeschossen, verglichen, ausgestiegen")


## Was ein veränderter Client schicken könnte: nicht dran, unmögliche Stelle, Unsinn.
func _cheat() -> void:
	var good := {"from": Vector3(0, 1.4, 0), "dir": Vector3.FORWARD, "draw": 1.0, "clock": sync.play.clock}
	sync._req_shot.rpc_id(1, good, 900001)
	sync._req_shot.rpc_id(1, good.merged({"from": Vector3(0, 1.4, -11)}, true), 900002)
	sync._req_shot.rpc_id(1, good.merged({"dir": Vector3(NAN, 0, 0)}, true), 900003)
	sync._req_shot.rpc_id(1, {}, 900004)


# --- Gemeinsames --------------------------------------------------------------------------------

func _start() -> bool:
	if not await _until(func() -> bool: return sync.hand != null):
		return false
	bot = ArcheryBot.new(world, "test")
	bot.brain = ArcherBot.new(0.95, 5 if Net.is_host() else 6)
	add_child(bot)
	return await _until(func() -> bool: return sync.hand.holds())


## Woran sich beide messen: Punkte, Sieger, Rekorde und wo die letzten Pfeile kleben.
func _facts() -> Dictionary:
	var s := sync.play.state
	return {"scores": s.scores.duplicate(), "winners": Array(s.winners), "best": sync.book.to_dict(), "stuck": sync.place.stuck_count()}


@rpc("any_peer", "call_remote", "reliable")
func _want_snapshot() -> void:
	_take_snapshot.rpc_id(multiplayer.get_remote_sender_id(), sync.snapshot())


@rpc("authority", "call_remote", "reliable")
func _take_snapshot(d: Dictionary) -> void:
	sync.apply_snapshot(d)
	_fresh = true


@rpc("authority", "call_remote", "reliable")
func _ask() -> void:
	_answer.rpc_id(1, _facts())


@rpc("any_peer", "call_remote", "reliable")
func _answer(facts: Dictionary) -> void:
	_report = facts


func _tell(stage: int) -> void:
	_reached.rpc(stage)


@rpc("any_peer", "call_remote", "reliable")
func _reached(stage: int) -> void:
	_stage = stage


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _until(ready: Callable) -> bool:
	while not ready.call():
		if _over:
			return false
		await get_tree().process_frame
	return not _over


## Wie weit jeder nach Ansicht dieses Rechners vom Stand weg ist.
func _far() -> Dictionary:
	var out := {}
	for peer: int in Net.players:
		var b := sync.blob_of(peer)
		out[peer] = snappedf(b.global_position.distance_to(sync.place.global_position), 0.1) if b else -1.0
	return out


func _finish(ok: bool, text: String) -> void:
	if _over:
		return
	_over = true
	print("ARCHERYTEST %s: %s" % ["ok" if ok else "FEHLER", text])
	await _wait(0.5)
	if ok and Net.is_host():                       # der Gast meldet sich zuerst ab, sonst endet er mit „Host weg“
		for k in 50:
			if Net.players.size() < 2:
				break
			await _wait(0.2)
	get_tree().quit(0 if ok else 1)
