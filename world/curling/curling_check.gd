class_name CurlingCheck
extends Node
## --curlingtest: Host und Gast spielen „Rolling Release“. Der Host fängt allein im Koop an, der Gast
## kommt mitten im Rollen dazu und schiebt mit; danach eine Partie gegeneinander mit Vergleich der
## Stühle nach jedem Schub, Verbotenes vom Gast, Rekord, Spielstand und Aussteigen durch
## Verbindungsabbruch. Exit-Code 0/1. Dazu --curling: an die Bahn stellen und vorführen.

const TIMEOUT := 45.0                    ## s ohne Fortschritt
const WAIT := 240.0                      ## … bis der Gast da ist
const HASTE := 2.0
const SAME := 0.002                      ## so weit dürfen die Stühle vor der Korrektur auseinanderstehen (m)
const PUSHES := [[0.0, 0.0], [0.3, -0.03], [-0.35, 0.02], [0.1, 0.04], [-0.1, -0.05], [0.5, -0.06]]

var world: Node
var sync: CurlingSync
var _t := 0.0
var _over := false
var _stage := 0
var _report := {}
var _pushes := false
var _was := []
var _worst := 0.0                        ## größte Abweichung des Gasts bisher
var _rolls := 0


func _init(w: Node) -> void:
	world = w
	sync = w.curling
	name = "CurlingCheck"


# --- Vorführen ----------------------------------------------------------------------------------

## --curling [play|coop|bots|watch|place]: play spielt gegen einen Stammgast, coop allein auf Rekord,
## bots lässt vier Vereinskollegen spielen (watch dasselbe aus dem Weg heraus), place steht nur davor.
## Hinter einem Doppelpunkt steht, was der eigene Blob tut: „aim“ zielt, „push“ schiebt von selbst.
static func show(w: Node, what: String) -> void:
	var s: CurlingSync = w.curling
	var blob: Blob = w.local_blob
	if blob == null:
		return
	if Args.spawn.x == INF:
		stand_at(s, blob, Vector2(-2.3, -1.6) if what != "watch" else Vector2(2.3, 3.2), Vector2(0, 5) if what != "watch" else Vector2(0, 9.5))
	var how := what.get_slice(":", 1) if ":" in what else ""
	match what.get_slice(":", 0):
		"bots", "watch":
			if s.decides():
				s.game.start_bots(5)
			return
		"place":
			return
		"coop":
			s.choose(CurlMatch.COOP)
	s.join()
	w.get_tree().create_timer(0.4).timeout.connect(s.start)
	if how != "":
		var hand := CurlingHand.new(s, how)
		s.add_child(hand)


static func stand_at(s: CurlingSync, blob: Blob, at: Vector2, to: Vector2) -> void:
	blob.global_position = s.place.to_global(CurlingPlace.local(at, CurlingPlace.TOP + 0.03))
	var way := s.place.to_global(CurlingPlace.local(to)) - blob.global_position
	blob.look_yaw = atan2(-way.x, -way.z)
	blob.look_pitch = -0.12
	blob.rotation.y = blob.look_yaw
	blob.velocity = Vector3.ZERO
	blob.reset_physics_interpolation()


## Schiebt für den eigenen Spieler: „aim“ holt nur aus, „push“ spielt die Partie zu Ende und wischt.
class CurlingHand:
	extends Node
	var sync: CurlingSync
	var how := ""
	var _t := 0.0

	func _init(s: CurlingSync, w: String) -> void:
		sync = s
		how = w

	func _process(delta: float) -> void:
		var p := sync.player
		if not p.is_on():
			return
		if p.my_turn():
			_t += delta
			if _t < 1.2:
				return
			p.x = move_toward(p.x, 0.25, delta)
			p.angle = move_toward(p.angle, -0.02 - 0.03 * signf(sync.game.pull_of(sync.game.shot + 1)), delta * 0.1)
			if p.loading < 0.0:
				p.press()
			var want := ChairSheet.power_for(ChairSheet.HOUSE.y - 0.4)
			if how == "aim":
				p.loading = minf(p.loading, want * CurlingPlayer.LOAD_S)
			elif p.power_now() >= want:
				p.release()
		else:
			_t = 0.0
			p._use = p.my_chair() and how == "push" and CurlBot.should_sweep(sync.game.sheet, ChairSheet.HOUSE)


# --- Prüfung ------------------------------------------------------------------------------------

func _ready() -> void:
	Engine.time_scale = HASTE
	if Net.is_host():
		multiplayer.peer_connected.connect(_be_patient)
		_host.call_deferred()
	else:
		_be_patient(1)
		_guest.call_deferred()
		var tree := get_tree()
		Net.session_failed.connect(func(why: String) -> void:
			print("CURLINGTEST FEHLER: Verbindung weg (%s)" % why)
			tree.quit(1))


## Der Gast antwortet nicht, während er die Welt baut. Unter Last dauert das länger, als ENet wartet.
func _be_patient(id: int) -> void:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet and enet.get_peer(id):
		enet.get_peer(id).set_timeout(0, int(WAIT * 1000.0), int(WAIT * 1000.0))


func _process(dt: float) -> void:
	_t += dt / HASTE
	var g := sync.game
	var now := [_stage, Net.players.size(), g.shot, g.thrown, g.state.phase, g.sprint]
	if now != _was:
		_was = now
		_t = 0.0
	if _t > (TIMEOUT if Net.players.size() > 1 else WAIT) and not _over:
		_finish(false, "Zeitüberschreitung (Stufe %d, Stuhl %d, Spieler %s, dran %d)" % [_stage, g.shot, g.state.players, g.current()])
	if sync.drift >= 0.0:
		_worst = maxf(_worst, sync.drift)
		sync.drift = -1.0
		_rolls += 1
	if _pushes and g.may_push(sync.me()):
		var p: Array = PUSHES[g.shot % PUSHES.size()]
		sync.push(p[0], p[1], ChairSheet.power_for(ChairSheet.HOUSE.y - 0.3))


func _host() -> void:
	if not await _until(func() -> bool: return world.local_blob != null):
		return
	stand_at(sync, world.local_blob, Vector2(-0.6, -1.9), Vector2(0, 5))
	sync.choose(CurlMatch.COOP)
	sync.join()
	sync.start()
	# Erst wenn der Gast zuschaut, rollt der erste Stuhl: Er soll mittendrin dazukommen
	if not await _until(func() -> bool: return _stage >= 1):
		return
	sync.push(0.0, 0.0, 0.62)
	if not await _until(func() -> bool: return sync.game.sheet.steps > 60):
		return
	_look.rpc(sync.game.to_dict())             # wie ein Stand für einen gerade Beigetretenen
	_pushes = true
	if not await _until(func() -> bool: return sync.game.over()):
		return
	if sync.game.state.players.size() != 2 or sync.board.best.is_empty() and sync.game.score(0) > 0:
		_finish(false, "Koop: %s, Rekorde %s" % [sync.game.state.players, sync.board.best])
		return
	if not await _compare("Koop mit %d Punkten" % sync.game.score(0)) or not _check_save():
		return
	sync.choose(CurlMatch.VERSUS)
	sync.start()
	_tell(2)
	if not await _until(func() -> bool: return sync.game.sprint == 2 and sync.game.thrown >= 2 or sync.game.over()):
		return
	if sync.game.state.players.size() != 2 or sync.game.side_players(0).size() != 1:
		_finish(false, "Gegeneinander: falsche Seiten %s" % [sync.game.state.players])
		return
	if not await _compare("Gegeneinander %d:%d" % [sync.game.score(0), sync.game.score(1)]):
		return
	_tell(3)
	if not await _until(func() -> bool: return sync.game.state.players.size() == 1):
		return
	if not sync.game.over() or sync.game.losers().size() > 1:
		_finish(false, "nach dem Aussteigen läuft die Partie weiter")
		return
	await _wait(InternSync.SUSPENSE + 0.6)
	_finish(true, "Host: Koop, Gegeneinander, Rekord, Spielstand und Aussteigen stimmen")


## Beide vergleichen, was sie wissen, sobald nichts mehr rollt.
func _compare(what: String) -> bool:
	_pushes = false
	_ask.rpc(false)
	if not await _until(func() -> bool: return not sync.game.rolling):
		return false
	await _wait(0.8)
	_report = {}
	_ask.rpc(true)
	if not await _until(func() -> bool: return not _report.is_empty()):
		return false
	var mine := facts()
	var worst: float = _report.worst
	_report.erase("worst")
	var rolls: int = _report.rolls
	_report.erase("rolls")
	if mine != _report:
		_finish(false, "%s verschieden: %s ≠ %s" % [what, mine, _report])
		return false
	if worst > SAME or rolls < 1:
		_finish(false, "%s: Stühle beim Gast %.4f m daneben (%d verglichen)" % [what, worst, rolls])
		return false
	print("CURLINGTEST gleich: %s, größte Abweichung %.5f m bei %d Stühlen" % [what, worst, rolls])
	_pushes = true
	return true


func facts() -> Dictionary:
	var g := sync.game
	return {"mode": g.mode, "shot": g.shot, "sprint": g.sprint, "players": Array(g.state.players), "score": [g.score(0), g.score(1)],
		"chairs": g.sheet.chairs.size(), "best": sync.board.to_dict(), "kind": g.verdict.get("kind", &"")}


func _check_save() -> bool:
	var before := sync.board.to_dict()
	var d := SaveGame.decode(SaveGame.encode(world.saver.capture().merged({"version": 1})))
	sync.board.load_dict((d.get("world", {}) as Dictionary).get("curling"))
	if sync.board.to_dict() != before:
		_finish(false, "Rekorde im Spielstand anders: %s ≠ %s" % [sync.board.to_dict(), before])
		return false
	return true


func _guest() -> void:
	if not await _until(func() -> bool: return world.sync.has_snapshot and world.local_blob != null):
		return
	stand_at(sync, world.local_blob, Vector2(0.7, -2.1), Vector2(0, 5))
	if not await _until(func() -> bool: return sync.game.playing()):
		return
	# Der Host sieht den Gast vielleicht noch am alten Platz: so lange fragen, bis er mitmacht
	while not sync.game.state.has(sync.me()):
		if _over:
			return
		stand_at(sync, world.local_blob, Vector2(0.7, -2.1), Vector2(0, 5))
		sync.join()
		await _wait(0.5)
	_cheat()
	_tell(1)
	_pushes = true
	if not await _until(func() -> bool: return sync.game.rolling):
		return
	sync.sweep(true)
	if not await _until(func() -> bool: return _stage >= 2):
		return
	sync.sweep(false)
	if not await _until(func() -> bool: return _stage >= 3):
		return
	print("CURLINGTEST ok: Gast hat geschoben, gewischt und verglichen, trennt die Verbindung")
	_over = true
	get_tree().quit(0)


## Was ein veränderter Client schicken könnte: nicht dran, falsche Nummer, Unsinn.
func _cheat() -> void:
	sync._req_push.rpc_id(1, sync.game.shot + 1, {"x": 0.0, "angle": 0.0, "power": 1.0})
	sync._req_push.rpc_id(1, 77, {"x": NAN, "angle": 3.0, "power": 9.0})
	sync._req_push.rpc_id(1, sync.game.shot + 1, {})
	sync._req_choose.rpc_id(1, &"quatsch")
	sync._aim.rpc(1, 0.4, 0.0, 1.0)


@rpc("authority", "call_remote", "reliable")
func _look(d: Dictionary) -> void:
	var fresh := CurlMatch.new()
	if not fresh.apply_dict(d) or not fresh.rolling or fresh.sheet.steps < 50:
		_finish(false, "mitten im Rollen beitreten klappt nicht (%d Schritte)" % fresh.sheet.steps)


@rpc("authority", "call_remote", "reliable")
func _ask(now: bool) -> void:
	_pushes = false
	if not now:
		return
	await _until(func() -> bool: return not sync.game.rolling)
	_answer.rpc_id(1, facts().merged({"worst": _worst, "rolls": _rolls}))
	_pushes = true


@rpc("any_peer", "call_remote", "reliable")
func _answer(d: Dictionary) -> void:
	_report = d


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


func _finish(ok: bool, line: String) -> void:
	if _over:
		return
	_over = true
	print("CURLINGTEST %s: %s" % ["ok" if ok else "FEHLER", line])
	await _wait(0.4)
	get_tree().quit(0 if ok else 1)
