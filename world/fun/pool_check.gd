class_name PoolCheck
extends Node
## --pooltest: Host und Gast spielen Billard. Der Host hat schon angefangen, der Gast kommt mitten in
## einem Stoß dazu; danach eine Partie gegeneinander mit Vergleich der Endpositionen nach jedem Stoß,
## Verbotenes vom Gast, Sieg, Revanche und Aussteigen durch Verbindungsabbruch. Exit-Code 0/1.
## Dazu --pool: an den Tisch in der Bar stellen und vorführen.

const TIMEOUT := 40.0                    ## s ohne Fortschritt
const WAIT := 240.0                      ## … bis der Gast da ist
const SHOTS := [[0.02, 0.95], [2.4, 0.6], [-0.35, 0.8], [1.1, 1.0], [-2.7, 0.7], [0.5, 0.9]]
const TRIES := 6                         ## so viele Stöße hat der Gast, um in einen hineinzuplatzen
const SAME := 0.002                       ## so weit dürfen die Kugeln vor der Korrektur auseinanderliegen (m)

var world: Node
var _t := 0.0
var _over := false
var _stage := 0
var _report := {}


func _init(w: Node) -> void:
	world = w
	name = "PoolCheck"


## --pool: davorstellen; play und top spielen sofort gegen einen Stammgast, bots lässt zwei spielen.
## Hinter einem Doppelpunkt steht die Spielart, z. B. play:nine.
static func show(w: Node, what: String) -> void:
	var view: PoolView = w.pool.view
	var blob: Blob = w.local_blob
	if view == null or blob == null:
		return
	if Args.spawn.x == INF:
		stand_at(view, blob, Vector2(0.2, 1.75))
	var kind := StringName(what.get_slice(":", 1)) if ":" in what else &""
	what = what.get_slice(":", 0)
	if kind != &"" and w.pool.decides():
		if not w.pool.game.choose(kind):
			push_warning("--pool: unbekannte Spielart „%s“" % kind)
	if what == "bots":
		if w.pool.decides():
			w.pool.game.start_bots()
	elif what != "table" and what != "":
		w.pool.join()
		w.get_tree().create_timer(0.4).timeout.connect(w.pool.start)
		if what == "top":
			w.get_tree().create_timer(1.5).timeout.connect(func() -> void: view.player.look_down(true))


static func stand_at(view: PoolView, blob: Blob, at: Vector2) -> void:
	blob.global_position = view.to_global(Vector3(at.x, 0.05, at.y))
	var to := view.global_position - blob.global_position
	blob.look_yaw = atan2(-to.x, -to.z)
	blob.look_pitch = -0.4
	blob.reset_physics_interpolation()


# --- Prüfung ------------------------------------------------------------------------------------

func _ready() -> void:
	if Net.is_host():
		multiplayer.peer_connected.connect(_be_patient)
		_host.call_deferred()
	else:
		_be_patient(1)   # noch vor dem nächsten Netztakt, sonst trennt er sich nach dem Laden selbst
		_guest.call_deferred()
		# Verbindung weg: Die Welt samt diesem Node verschwindet dann, deshalb gleich beenden
		var tree := get_tree()
		Net.session_failed.connect(func(why: String) -> void:
			print("POOLTEST FEHLER: Verbindung weg (%s)" % why)
			tree.quit(1))


## Der Gast antwortet nicht, während er die Welt baut. Unter Last dauert das länger, als ENet wartet.
func _be_patient(id: int) -> void:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet and enet.get_peer(id):
		enet.get_peer(id).set_timeout(0, int(WAIT * 1000.0), int(WAIT * 1000.0))


func _process(delta: float) -> void:
	# Bis der Gast da ist, zählt nur die lange Frist: Unter Last lädt er eine Weile
	_t += delta if _stage > 0 or Net.players.size() > 1 else delta * TIMEOUT / WAIT
	if _t > TIMEOUT and not _over:
		_finish(false, "Zeitüberschreitung (Stufe %d, Stoß %d)" % [_stage, _game().shot])


func _pool() -> PoolSync:
	return world.pool


func _game() -> PoolMatch:
	return world.pool.game


func _host() -> void:
	stand_at(_pool().view, world.local_blob, Vector2(-1.79, 0.0))
	await _wait(0.2)
	_pool().join()
	_pool().start()
	if not _game().playing() or not PoolMatch.is_bot(_game().match_state.players[1]):
		_finish(false, "allein sollte ein Bot mitspielen")
		return
	print("POOLTEST Host spielt allein, Gäste: %d" % (Net.players.size() - 1))
	if not await _pass_time():
		return
	# Der Gast ist da: Sobald der Host dran ist, rollt der Stoß, in den der Gast hineinplatzt. Unter Last
	# kommt der Gast zu spät, dann gilt der nächste
	while _stage < 2:
		if _over:
			return
		if _game().over():
			_pool().start()
		elif _my_shot():
			_t = 0.0
			_pool().shoot(0.4, 0.9)
		await get_tree().process_frame
	_pool().leave()
	if _game().match_state.phase != MatchState.Phase.LOBBY:
		_finish(false, "ohne Menschen sollte der Tisch frei sein")
		return
	_pool().join()
	_tell(1)
	if not await _until(func() -> bool: return _game().humans().size() == 2):
		return
	_pool().start()
	if not await _play():
		return
	# Verbotenes hat nichts verändert, und beide Tische liegen gleich
	if not await _until(func() -> bool: return _report.has("table")):
		return
	var off := _game().table.distance_to(_report.table)
	print("POOLTEST %d Stöße, größte Abweichung vor der Korrektur %.3f mm, danach %.3f mm" % [_game().shot, float(_report.drift) * 1000.0, off * 1000.0])
	if off > 0.0 or float(_report.drift) > SAME or int(_report.shot) != _game().shot:
		_finish(false, "Tische liegen nicht gleich")
		return
	# Wer anstößt, hängt davon ab, wie viele Partien es vorher gab. Fällt die Schwarze deshalb schon in der
	# Stoßfolge, geht es mit einer neuen Partie weiter
	if _game().over():
		_pool().start()
	var first := _game().game_no
	var opener: int = _game().match_state.players[0]   # wer anstößt, steht vorn
	# Schwarz liegt vor der Tasche: Host gewinnt, der Gast will Revanche
	var me := _pool().me()
	while _game().current() != me:
		_game().match_state.next_turn()
	var goal := PoolTable.pockets()[3]
	var way := goal.normalized()
	for i in PoolRules.left(_game().table, _game().side_of(me)):
		_game().table.down[i] = 1
	_game().table.pos[_game().table.last()] = goal - way * 0.25
	_game().table.pos[PoolTable.WHITE] = goal - way * 0.55
	_game().changed.emit()
	_pool().shoot(way.angle(), 0.35)
	if not await _until(func() -> bool: return _game().over()):
		return
	if _game().match_state.winners != ([me] as Array[int]):
		_finish(false, "der Host sollte gewonnen haben: %s" % _game().verdict)
		return
	_tell(2)
	if not await _until(func() -> bool: return _game().playing() and _game().game_no > first):
		return
	if _game().current() == opener:
		_finish(false, "bei der Revanche stößt der andere an")
		return
	if _game().table.game != PoolTable.EIGHT:
		_finish(false, "der Gast hatte 8-Ball gewählt: %s" % _game().table.game)
		return
	print("POOLTEST Host gewinnt, Revanche im 8-Ball läuft (Partie %d)" % _game().game_no)
	_report = {}
	if not await _play():
		return
	if not await _until(func() -> bool: return _report.has("table")):
		return
	off = _game().table.distance_to(_report.table)
	print("POOLTEST 8-Ball: %d Stöße, größte Abweichung vor der Korrektur %.3f mm, danach %.3f mm" % [_game().shot, float(_report.drift) * 1000.0, off * 1000.0])
	if off > 0.0 or float(_report.drift) > SAME or int(_report.table.solids) != _game().table.solids:
		_finish(false, "8-Ball: Tische liegen nicht gleich")
		return
	# Auch hier kann die Acht schon gefallen sein: Dann steigt der Gast aus der nächsten Partie aus
	if _game().over():
		print("POOLTEST 8-Ball: schon nach %d Stößen vorbei (%s), nächste Partie" % [_game().shot, _game().verdict.kind])
		_pool().start()
		if not await _until(func() -> bool: return _game().playing()):
			return
	_tell(3)
	if not await _until(func() -> bool: return Net.players.size() == 1):
		return
	if not await _until(func() -> bool: return _game().over()):
		return
	if _game().match_state.winners != ([me] as Array[int]):
		_finish(false, "wer bleibt, gewinnt")
		return
	_finish(true, "Host: gleiche Positionen, Sieg, Revanche, Gast ausgestiegen")


## Gegen den Bot spielen, bis der Gast geladen hat; ohne Stöße würde die Partie nach zwei Zügen enden.
func _pass_time() -> bool:
	var n := 0
	while _stage < 1:
		if _over:
			return false
		if _game().over():
			_pool().start()
		elif _my_shot():
			n += 1
			_pool().shoot(n * 2.4, 0.3)
		await get_tree().process_frame
	if _game().over():
		_pool().start()
	return true


func _guest() -> void:
	if not await _until(func() -> bool: return world.sync.has_snapshot and world.local_blob != null and _pool().view != null):
		return
	if not _game().playing() or not _game().match_state.has(1):
		_finish(false, "der Gast kennt die laufende Partie nicht")
		return
	stand_at(_pool().view, world.local_blob, Vector2(1.79, 0.2))
	await _wait(0.4)
	_tell(1)
	# Mitten im Stoß des Hosts alles vergessen und den Stand neu holen, wie beim Beitreten
	var caught := 0
	for i in TRIES:
		_t = 0.0
		if not await _until(func() -> bool: return _game().rolling and _game().current() == 1 and _game().table.steps > 40):
			return
		var number := _game().shot
		_pool().game.apply_dict(PoolMatch.new().to_dict())
		_pool().drift = -1.0
		_pool()._req_state.rpc_id(1)
		if not await _until(func() -> bool: return _game().shot >= number):
			return
		if _game().rolling and _game().shot == number:
			caught = _game().table.steps
			break
		print("POOLTEST Gast: Stoß %d war schon vorbei, nächster Versuch" % number)
	if not await _until(func() -> bool: return not _game().rolling):
		return
	print("POOLTEST Gast: mitten im Stoß beigetreten (Schritt %d), Abweichung am Ende %.3f mm" % [caught, _pool().drift * 1000.0])
	if caught < 20 or _pool().drift < 0.0 or _pool().drift > SAME:
		_finish(false, "nach spätem Beitreten liegen die Kugeln anders")
		return
	_tell(2)
	if not await _reach(1):
		return
	_pool().join()
	if not await _until(func() -> bool: return _game().playing() and _game().match_state.has(_pool().me())):
		return
	if not _pool().view.player.is_on():
		_finish(false, "beim Anstoß sollte der Gast am Tisch stehen")
		return
	if not await _play():
		return
	if not await _reach(2):
		return
	# Beim Gast rollt der letzte Stoß noch aus, erst dann gilt der Stand des Hosts
	if not await _until(func() -> bool: return _game().over()):
		return
	await _wait(0.2)
	# Der Gast wählt 8-Ball und will Revanche; Unsinn und ein Wechsel mitten in der Partie ändern nichts
	_pool()._req_choose.rpc_id(1, &"snooker")
	_pool().choose(PoolTable.EIGHT)
	if not await _until(func() -> bool: return _game().table.game == PoolTable.EIGHT and _pool().view.balls.size() == 16):
		return
	_pool().start()
	if not await _until(func() -> bool: return _game().playing()):
		return
	_pool().choose(PoolTable.NINE)
	if not await _play():
		return
	if not await _reach(3):
		return
	_finish(true, "Gast: beigetreten, gespielt, Revanche im 8-Ball")


## Beide stoßen abwechselnd nach SHOTS. Der Gast merkt sich, wie weit sein Endstand vom Host abweicht.
func _play() -> bool:
	var worst := 0.0
	var back := false
	for i in SHOTS.size():
		var number := i + 1
		_t = 0.0
		if not await _until(func() -> bool: return _game().shot >= number or _my_shot() and _game().shot == number - 1):
			return false
		if _my_shot() and _game().shot == number - 1:
			if not await _strike(SHOTS[i][0], SHOTS[i][1], i < 4):
				return false
		elif not Net.is_host():
			_cheat()
		if not await _until(func() -> bool: return _game().shot > number or _game().shot == number and not _game().rolling):
			return false
		if not Net.is_host():
			if _pool().drift < 0.0:
				_finish(false, "Stoß %d wurde nicht verglichen" % number)
				return false
			worst = maxf(worst, _pool().drift)
			_pool().drift = -1.0
		if number == 4 and not Net.is_host():
			_pool().view.player.leave()   # zurücktreten: Die Partie darf ihn nicht wieder heranholen
			back = true
		if _game().over():
			break
	if not Net.is_host():
		await _wait(0.2)
		if back and _pool().view.player.is_on():
			_finish(false, "nach dem Zurücktreten steht der Gast wieder am Tisch")
			return false
		_result.rpc_id(1, {"table": _game().table.to_dict(), "drift": worst, "shot": _game().shot})
	return true


func _my_shot() -> bool:
	return _game().may_shoot(_pool().me()) and _game().pause <= 0.0


## Stoßen, wie es ein Spieler täte (Maustaste halten und loslassen), oder direkt.
func _strike(angle: float, power: float, by_hand: bool) -> bool:
	var number := _game().shot + 1
	var player := _pool().view.player
	if by_hand and player.is_on():
		await get_tree().process_frame
		player.angle = angle
		player.press()
		await _wait(PoolPlayer.LOAD_S * power)
		player.release()
	else:
		_pool().shoot(angle, power)
	if _game().shot != number:
		_finish(false, "Stoß %d kam nicht zustande" % number)
		return false
	return true


## Was ein veränderter Client schicken könnte: nicht dran, falsche Nummer, Unsinn, fremder Queue.
func _cheat() -> void:
	var p := _pool()
	p._req_shot.rpc_id(1, _game().shot + 1, 1.0, 1.0)
	p._req_shot.rpc_id(1, 900, 1.0, 1.0)
	p._req_shot.rpc_id(1, _game().shot + 1, NAN, 5.0)
	p._aim.rpc_id(1, 1, INF, 1.0)
	p._req_start.rpc_id(1)


func _reach(stage: int) -> bool:
	return await _until(func() -> bool: return _stage >= stage)


func _tell(stage: int) -> void:
	_reached.rpc(stage)


@rpc("any_peer", "call_remote", "reliable")
func _reached(stage: int) -> void:
	_t = 0.0
	_stage = stage


@rpc("any_peer", "call_remote", "reliable")
func _result(r: Dictionary) -> void:
	_report = r


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## Auf eine Bedingung warten; false, wenn die Prüfung inzwischen vorbei ist.
func _until(what: Callable) -> bool:
	while not _over:
		if what.call():
			return true
		await get_tree().process_frame
	return false


func _finish(ok: bool, text: String) -> void:
	if _over:
		return
	_over = true
	print("POOLTEST %s: %s" % ["OK" if ok else "FEHLER", text])
	await _wait(0.3)
	get_tree().quit(0 if ok else 1)
