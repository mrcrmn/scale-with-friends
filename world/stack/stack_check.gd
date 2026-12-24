class_name StackCheck
extends Node
## --stacktest: Host und Gast spielen „Full Stack“. Der Host stapelt schon, der Gast kommt mittendrin
## dazu und lässt selbst Lagen fallen (mit seiner eigenen Uhr); danach ein Duell mit Rütteln bis zum
## Einsturz, Verbotenes vom Gast, Rekord, Spielstand und Aussteigen durch Verbindungsabbruch.
## Exit-Code 0/1. Dazu --stack: ans Pult stellen und vorführen.

const TIMEOUT := 45.0                    ## s ohne Fortschritt
const WAIT := 240.0                      ## … bis der Gast da ist
const HASTE := 2.0
const LAYERS := 12                       ## so hoch wird der gemeinsame Turm

var world: Node
var sync: StackSync
var _t := 0.0
var _over := false
var _stage := 0
var _report := {}
var _hand: StackHand
var _was := []


func _init(w: Node) -> void:
	world = w
	sync = w.stack
	name = "StackCheck"


# --- Vorführen ----------------------------------------------------------------------------------

## --stack [play|versus|bots|watch|place|tower][:<Können>]: play baut allein, versus gegen einen
## Stammgast, bots lässt drei Stammgäste spielen (watch dasselbe von der Seite), place steht nur davor,
## tower stellt einen fertigen Turm hin. Mit Können (0–1) spielt der eigene Blob von selbst, „top“ statt
## des Könnens schaut dabei von oben zu.
static func show(w: Node, what: String) -> void:
	var s: StackSync = w.stack
	var blob: Blob = w.local_blob
	if blob == null:
		return
	if Args.spawn.x == INF:
		stand_at(s, blob, Vector3(2.0, 0, 2.6) if what != "watch" else Vector3(-1.9, 0, 4.6))
	var top := what.ends_with(":top")
	var skill := 0.9 if top else (clampf(float(what.get_slice(":", 1)), 0.0, 1.0) if ":" in what else 0.0)
	match what.get_slice(":", 0):
		"bots", "watch":
			if s.decides():
				if skill > 0.0:
					s.bot_skill = skill
				s.game.start_bots(5)
			return
		"place":
			return
		"tower":
			if s.decides():
				build(s.game, 24)
				s._show(true)
			return
		"versus":
			s.choose(StackMatch.VERSUS)
	s.join()
	w.get_tree().create_timer(0.4).timeout.connect(s.start)
	if skill > 0.0:
		var hand := StackHand.new(s, skill)
		hand.top = top
		s.add_child(hand)


## Fertiger Turm, fast gerade (für Bilder und zum Testen des Spielstands).
static func build(game: StackMatch, many: int, salt := 3) -> void:
	game.tower.clear()
	for n in many:
		var at := Vector2(sin(n * 1.7), cos(n * 2.3)) * 0.05
		game.tower.drop(StackLayer.pick(salt, n + 1), at + Vector2(0.03, 0.03) - game.tower.top() * 0.8, n * 1.3)
	game.tower.amp = StackTower.BASE


static func stand_at(s: StackSync, blob: Blob, at: Vector3) -> void:
	blob.global_position = s.place.to_global(s.place.ground(at)) + Vector3.UP * (0.17 if Vector2(at.x, at.z).length() < 2.55 else 0.05)
	var way := s.place.global_position - blob.global_position
	blob.look_yaw = atan2(-way.x, -way.z)
	blob.look_pitch = 0.0
	blob.rotation.y = blob.look_yaw
	blob.velocity = Vector3.ZERO
	blob.reset_physics_interpolation()


## Spielt für den eigenen Spieler: sucht wie ein Bot den passenden Moment.
class StackHand:
	extends Node
	var sync: StackSync
	var bot: StackBot
	var top := false
	var _for := -1

	func _init(s: StackSync, skill: float) -> void:
		sync = s
		bot = StackBot.new(skill, 4)

	func _process(_delta: float) -> void:
		var g := sync.game
		if top:
			sync.player.peek = true
		if not g.may_drop(sync.me()) or sync.place.tower.busy():
			_for = -1
			return
		if _for != g.number:
			_for = g.number
			bot.plan(g)
		if g.clock >= bot.release:
			sync.drop()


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
			print("STACKTEST FEHLER: Verbindung weg (%s)" % why)
			tree.quit(1))


## Der Gast antwortet nicht, während er die Welt baut. Unter Last dauert das länger, als ENet wartet.
func _be_patient(id: int) -> void:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet and enet.get_peer(id):
		enet.get_peer(id).set_timeout(0, int(WAIT * 1000.0), int(WAIT * 1000.0))


func _process(dt: float) -> void:
	_t += dt / HASTE
	var g := sync.game
	var now := [_stage, Net.players.size(), g.number, g.state.phase, g.game_no]
	if now != _was:
		_was = now
		_t = 0.0
	if _t > (TIMEOUT if Net.players.size() > 1 else WAIT) and not _over:
		_finish(false, "Zeitüberschreitung (Stufe %d, Lage %d, Spieler %s, dran %d)" % [_stage, g.number, g.state.players, g.current()])


func _play(skill: float) -> void:
	if _hand:
		_hand.queue_free()
		_hand = null
	if skill > 0.0:
		_hand = StackHand.new(sync, skill)
		add_child(_hand)


func _host() -> void:
	if not await _until(func() -> bool: return world.local_blob != null):
		return
	stand_at(sync, world.local_blob, Vector3(2.0, 0, 1.4))
	# Erst wenn der Gast da ist, sonst läuft die Uhr leer; er kommt mitten in der Partie dazu
	if not await _until(func() -> bool: return _stage >= 1):
		return
	sync.join()
	sync.start()
	_play(1.0)
	if not await _until(func() -> bool: return sync.game.number >= 3):
		return
	_tell(1)
	if not await _until(func() -> bool: return sync.game.state.players.size() == 2 and sync.game.number >= LAYERS):
		return
	if not await _compare("%d Lagen gemeinsam" % sync.game.tower.size()):
		return
	if sync.game.tower.size() < LAYERS - 3:
		_finish(false, "der Gast trifft nicht: nur %d von %d Lagen liegen" % [sync.game.tower.size(), sync.game.number])
		return
	if not _check_save():
		return
	# Schluss mit dem gemeinsamen Turm: Wer nicht trifft, verliert die Herzen
	_play(0.0)
	_tell(2)
	while sync.game.playing():
		if _over:
			return
		if sync.game.may_drop(sync.me()):
			sync.game.drop(sync.me(), sync.game.number + 1, 0.0)
		await get_tree().process_frame
	if sync.board.top() < LAYERS - 3:
		_finish(false, "Rekord fehlt: %s" % sync.board.to_dict())
		return
	await _wait(1.6)
	sync.choose(StackMatch.VERSUS)
	sync.start()
	_play(0.95)
	_tell(3)
	if not await _until(func() -> bool: return sync.game.number >= 6 and not sync.game.shakes.is_empty()):
		return
	# Schief bauen, bis der nächste Stoß ihn umwirft
	for k in 40:
		if not sync.game.fallen.is_empty():
			break
		sync.game.tower.kick(0.09)
		sync.game.shakes.clear()
		sync.game.shake(sync.game.state.players.filter(func(p: int) -> bool: return p != sync.game.current())[0])
		if sync.game.fallen.is_empty() and not sync.game.tower.layers.is_empty():
			(sync.game.tower.layers.back() as StackTower.Layer).at += Vector2(0.09, 0)
		if not await _until(func() -> bool: return sync.game.pause <= 0.0 or sync.game.over()):
			return
	if sync.game.fallen.is_empty() or sync.game.losers().size() != 1:
		_finish(false, "der Turm fällt nicht um")
		return
	if not await _compare("Duell, Turm ab Lage %d eingestürzt" % int(sync.game.fallen.index)):
		return
	sync.start()
	_tell(4)
	if not await _until(func() -> bool: return sync.game.state.players.size() == 1):
		return
	if not sync.game.over():
		_finish(false, "nach dem Aussteigen läuft das Duell weiter")
		return
	await _wait(InternSync.SUSPENSE + 0.6)
	if not world.intern.wears(sync.game.state.players[0]) and world.intern.roster.left.size() > 1:
		_finish(false, "Hut sitzt falsch: %s" % world.intern.roster.left)
		return
	_finish(true, "Host: Koop, Duell, Einsturz, Rekord, Spielstand und Aussteigen stimmen")


func _compare(what: String) -> bool:
	var skill := _hand.bot.skill if _hand else 0.0
	_play(0.0)
	_ask.rpc(false)
	await _wait(1.4)
	_report = {}
	_ask.rpc(true)
	if not await _until(func() -> bool: return not _report.is_empty()):
		return false
	var mine := facts()
	if mine != _report:
		_finish(false, "%s verschieden: %s ≠ %s" % [what, mine, _report])
		return false
	print("STACKTEST gleich: %s, Bestwert %d" % [what, sync.game.best])
	_play(skill)
	return true


func facts() -> Dictionary:
	var g := sync.game
	return {"mode": g.mode, "number": g.number, "players": Array(g.state.players), "layers": g.tower.to_dict().layers, "hearts": g.hearts.duplicate(),
		"best": g.best, "fallen": g.fallen.get("index", -1), "winners": Array(g.state.winners), "board": sync.board.to_dict(), "shown": sync.place.tower._layers.size()}


func _check_save() -> bool:
	var before := sync.to_save()
	var d := SaveGame.decode(SaveGame.encode(world.saver.capture().merged({"version": 1})))
	var got: Dictionary = (d.get("world", {}) as Dictionary).get("stack", {})
	var tower := StackTower.new()
	if not tower.apply_dict(got.get("tower")) or tower.size() != sync.game.tower.size() or got.board != before.board:
		_finish(false, "Turm im Spielstand anders: %s" % got)
		return false
	return true


func _guest() -> void:
	if not await _until(func() -> bool: return world.sync.has_snapshot and world.local_blob != null):
		return
	stand_at(sync, world.local_blob, Vector3(1.0, 0, 1.9))
	_tell(1)
	if not await _until(func() -> bool: return _stage >= 1):
		return
	if sync.place.tower._layers.is_empty():
		_finish(false, "der Turm steht beim Gast noch nicht")
		return
	while not sync.game.state.has(sync.me()):
		if _over:
			return
		stand_at(sync, world.local_blob, Vector3(1.0, 0, 1.9))
		sync.join()
		await _wait(0.5)
	_cheat()
	_play(1.0)
	if not await _until(func() -> bool: return _stage >= 2):
		return
	_play(0.0)
	while _stage < 3:
		if _over:
			return
		if sync.game.may_drop(sync.me()) and not sync.place.tower.busy():
			sync._req_drop.rpc_id(1, sync.game.number + 1, 0.0)
		await _wait(0.3)
	_play(0.95)
	while sync.game.shakes.is_empty():
		if _over:
			return
		sync.shake()
		await _wait(0.2)
	if not await _until(func() -> bool: return _stage >= 4):
		return
	print("STACKTEST ok: Gast hat gestapelt, gerüttelt und verglichen, trennt die Verbindung")
	_over = true
	get_tree().quit(0)


## Was ein veränderter Client schicken könnte: nicht dran, falsche Nummer, Unsinn.
func _cheat() -> void:
	sync._req_drop.rpc_id(1, 77, 0.5)
	sync._req_drop.rpc_id(1, sync.game.number + 1, NAN)
	sync._req_shake.rpc_id(1)
	sync._req_choose.rpc_id(1, &"quatsch")
	sync._req_start.rpc_id(1)


@rpc("authority", "call_remote", "reliable")
func _ask(now: bool) -> void:
	var skill := _hand.bot.skill if _hand else 0.0
	if not now:
		_play(0.0)
		set_meta("skill", skill)
		return
	await _until(func() -> bool: return not sync.place.tower.busy())
	await _wait(0.2)
	_answer.rpc_id(1, facts())
	_play(float(get_meta("skill", 0.0)))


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
	print("STACKTEST %s: %s" % ["ok" if ok else "FEHLER", line])
	await _wait(0.4)
	get_tree().quit(0 if ok else 1)
