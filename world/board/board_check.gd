class_name BoardCheck
extends Node
## --boardtest: Host und Gast malen und wischen gleichzeitig auf demselben Board und vergleichen danach,
## was sie wissen. Der Host hat schon vor dem Beitritt gemalt, der Gast schickt auch Verbotenes, am Ende
## wird gespeichert, neu geladen, alles gewischt, und die Stifte des Gasts finden zurück.
## Mit --load: Bild aus dem Spielstand laden und seine Prüfsumme nennen. Exit-Code 0/1.

const TIMEOUT := 55.0            ## s, ohne die Ladezeit des Gasts
const LOADING := 90.0             ## s, die der Host auf den Gast wartet: Der baut seine Welt erst nach dem Beitritt auf
const CALM := 1.0

var world: Node
var bot: BoardBot
var _t := 0.0
var _alone := false                ## Host: wartet noch auf den ladenden Gast
var _over := false
var _stage := 0                    ## so weit ist die Gegenseite
var _report := []                  ## letzter Vergleich vom Gast


func _init(w: Node) -> void:
	world = w
	name = "BoardCheck"


func _ready() -> void:
	if Args.load_name != "":
		_loaded.call_deferred()
	elif Net.is_host():
		_host.call_deferred()
	else:
		_guest.call_deferred()


func _process(delta: float) -> void:
	_t += delta
	if _t > (LOADING if _alone else TIMEOUT) and not _over:
		_finish(false, "Zeitüberschreitung (Stufe %d)" % _stage)


func _board() -> Whiteboard:
	return world.boards.boards[0]


## Prüfsummen und Ablagen aller Boards.
func _state() -> Array:
	return world.boards.boards.map(func(b: Whiteboard) -> Array:
		return [b.feed.log.checksum(), b.feed.log.pieces.size(), b.feed.log.bytes, Array(b.tray.out)])


# --- Host ----------------------------------------------------------------------------------

func _host() -> void:
	await _start()
	# Bevor jemand da ist
	await bot.grab(BoardScript.GREEN)
	bot.speed = 6.0
	await bot.draw([_wave(300, 300, 2600, 60.0)])
	print("BOARDTEST Host malt allein: %d Stücke, Gäste: %d" % [_board().feed.log.pieces.size(), Net.players.size() - 1])
	_alone = true
	if not await _until(func() -> bool: return _stage >= 1):
		return
	_alone = false
	_t = 0.0
	# Beide gleichzeitig: der Host malt und wischt mitten durch die Striche des Gasts
	bot.speed = 2.0
	await bot.grab(BoardScript.BLUE)
	await bot.draw([_wave(200, 500, 1400, 120.0), _wave(200, 800, 1400, 160.0), _wave(200, 1100, 1400, 90.0)])
	await bot.grab(BoardLog.WIPE)
	await bot.draw([_wave(250, 700, 2400, 260.0), _wave(2500, 1100, -2000, 200.0)])
	world.boards.put(_board(), world.local_blob.inventory.selected_item())
	_tell(1)
	if not await _until(func() -> bool: return _stage >= 2):
		return
	await bot.wait(CALM)
	var mine := _state()
	_ask_state.rpc()
	if not await _until(func() -> bool: return not _report.is_empty()):
		return
	if not _same(mine, _report, "gleichzeitig gemalt und gewischt"):
		return
	if not _check_save():
		return
	# Gast wischt alles und malt gleich weiter
	_report = []
	_tell(2)
	if not await _until(func() -> bool: return _stage >= 3):
		return
	await bot.wait(CALM)
	mine = _state()
	_ask_state.rpc()
	if not await _until(func() -> bool: return not _report.is_empty()):
		return
	if not _same(mine, _report, "alles gewischt und weitergemalt"):
		return
	if _board().feed.log.pieces.size() > 6:
		_finish(false, "nach dem Wischen stehen noch %d Stücke da" % _board().feed.log.pieces.size())
		return
	if not await _lose_a_marker():
		return
	var out := _board().tray.out.duplicate()
	_tell(3)
	if not await _until(func() -> bool: return Net.players.size() == 1):
		return
	# Der Gast ist mit einem Stift in der Tasche gegangen
	if out.count(0) == BoardTray.SLOTS.size():
		_finish(false, "der Gast sollte noch einen Stift haben")
		return
	if not await _until(func() -> bool: return _board().tray.out.count(0) == BoardTray.SLOTS.size()):
		return
	_finish(true, "Host: gleiches Bild, Spielstand stimmt, Stifte sind zurück")


## Weggeworfener Stift: liegt als Gegenstand in der Welt, fällt aus ihr heraus und ist wieder da.
func _lose_a_marker() -> bool:
	if not await bot.grab(BoardScript.GREEN):
		_finish(false, "kein grüner Stift auf der Ablage")
		return false
	var uid: int = world.local_blob.inventory.selected_item().uid
	world.local_blob.drop()
	if not await _until(func() -> bool: return world.prop(uid) != null):
		return false
	if _board().tray.slot_of(uid) != BoardScript.GREEN:
		_finish(false, "der liegende Stift ist nicht mehr ausgeliehen")
		return false
	await bot.wait(0.3)
	var p: Prop = world.prop(uid)
	p.global_position.y = BoardSync.LOST_Y - 5.0
	if not await _until(func() -> bool: return _board().tray.is_home(BoardScript.GREEN) and world.prop(uid) == null):
		return false
	print("BOARDTEST Stift aus der Welt gefallen und zurück auf der Ablage")
	return true


## Bild und Ablage durch den echten Spielstand schicken und vergleichen.
func _check_save() -> bool:
	var before := _state()
	var text := SaveGame.encode(world.saver.capture().merged({"version": 1}))
	var d := SaveGame.decode(text)
	var saved: Dictionary = (d.get("world", {}) as Dictionary).get("boards", {})
	world.boards.apply_state(saved)
	if not _same(before, _state(), "Spielstand"):
		return false
	print("BOARDTEST Spielstand: %d Bytes für beide Boards, Bild 1 gepackt %d Bytes, Text %d Zeichen" % [
		var_to_bytes(saved).size(), before[0][2], String(saved.list[0].ink).length()])
	if Args.save_name != "":
		world.saver.enabled = true
		world.saver.save()
		print("BOARDTEST Summe %d %d" % [before[0][0], before[1][0]])
	return true


func _loaded() -> void:
	await get_tree().create_timer(0.5).timeout
	var s := _state()
	print("BOARDTEST Summe %d %d" % [s[0][0], s[1][0]])
	_finish(true, "geladen: %d Stücke" % s[0][1])


# --- Gast ----------------------------------------------------------------------------------

func _guest() -> void:
	if not await _until(func() -> bool: return world.sync.has_snapshot and world.local_blob != null):
		return
	var known := _board().feed.log.pieces.size()
	print("BOARDTEST Gast: Snapshot mit %d Stücken" % known)
	await _start()
	_tell(1)
	bot.speed = 2.0
	await bot.grab(BoardScript.RED)
	_cheat()
	await bot.draw([_wave(300, 600, 1500, 200.0), _wave(500, 900, 1500, 140.0), _wave(300, 700, 1800, 60.0), _wave(700, 1200, 1500, 180.0)])
	await bot.grab(BoardScript.BLACK)
	await bot.draw([_wave(1500, 400, 1300, 100.0), _wave(900, 1500, 1500, 90.0)])
	if not await _until(func() -> bool: return _stage >= 1 and _board().tray.is_home(BoardLog.WIPE)):
		return
	await bot.grab(BoardLog.WIPE)
	await bot.draw([_wave(1700, 500, 900, 200.0)])
	_tell(2)
	if not await _until(func() -> bool: return _stage >= 2):
		return
	await bot.wipe_everything()
	await bot.grab(BoardScript.BLUE)
	await bot.wait(Whiteboard.SWEEP_S)
	await bot.draw([_wave(500, 900, 900, 80.0)])
	_tell(3)
	if not await _until(func() -> bool: return _stage >= 3):
		return
	_finish(true, "Gast: gemalt, gewischt, verglichen")


## Was ein veränderter Client schicken könnte: falsche Farbe, Unsinn, fremdes Board.
func _cheat() -> void:
	var p := BoardLog.Piece.new()
	p.tool = BoardScript.GREEN
	p.flags = BoardLog.BEGIN | BoardLog.END
	p.at = PackedVector2Array([Vector2(100, 100), Vector2(3000, 1900)])
	p.wide = PackedByteArray([50, 50])
	world.boards._req_ink.rpc_id(1, 0, 900001, BoardLog.pack_piece(p))
	world.boards._req_ink.rpc_id(1, 1, 900002, BoardLog.pack_piece(p))
	world.boards._req_ink.rpc_id(1, 0, 900003, PackedByteArray([255, 1, 2, 3]))
	world.boards._req_ink.rpc_id(1, 7, 900004, PackedByteArray())
	world.boards._req_wipe.rpc_id(1, 0)


# --- Gemeinsames ---------------------------------------------------------------------------

func _start() -> void:
	while world.boards.hand == null:
		await get_tree().process_frame
	bot = BoardBot.new(world)
	world.add_child(bot)
	bot.go(_board(), 0.45 if Net.is_host() else -0.45)
	await bot.wait(0.3)


static func _wave(x: float, y: float, wide: float, high: float) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in 41:
		var t := i / 40.0
		line.append(Vector2(x + wide * t, y + sin(t * 17.0) * high))
	return line


func _tell(stage: int) -> void:
	_reached.rpc(stage)


@rpc("any_peer", "call_remote", "reliable")
func _reached(stage: int) -> void:
	_stage = stage


@rpc("authority", "call_remote", "reliable")
func _ask_state() -> void:
	_tell_state.rpc_id(1, _state())


@rpc("any_peer", "call_remote", "reliable")
func _tell_state(s: Array) -> void:
	_report = s


func _same(a: Array, b: Array, what: String) -> bool:
	if a == b:
		print("BOARDTEST gleich (%s): %d Stücke, %d Bytes, Summe %d" % [what, a[0][1], a[0][2], a[0][0]])
		return true
	_finish(false, "%s: %s ≠ %s" % [what, a, b])
	return false


func _until(ready: Callable) -> bool:
	while not ready.call():
		if _over:
			return false
		await get_tree().process_frame
	return not _over


func _finish(ok: bool, text: String) -> void:
	if _over:
		return
	_over = true
	print("BOARDTEST %s: %s" % ["ok" if ok else "FEHLER", text])
	await get_tree().create_timer(0.5).timeout
	get_tree().quit(0 if ok else 1)
