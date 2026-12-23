class_name PitchCheck
extends Node
## --pitchtest: Partie über das Netz (check.sh). Beim Host malt der Bot schon, wenn der Gast beitritt. Der
## Gast steigt mitten im Zug ein, rät, malt selbst und merkt sich dabei jedes Paket. Geprüft wird: Der
## Begriff kommt vor der Auflösung nur beim Zeichner an, alle sehen dasselbe Bild, und am Ende hängt das
## alte wieder da, auch beim Gast und im Spielstand. Exit-Code 0/1.

const S := PitchRound.Stage
const TIMEOUT := 110.0            ## s, ohne die Ladezeit des Gasts
const LOADING := 90.0             ## s, die der Host auf den Gast wartet: Der baut seine Welt erst nach dem Beitritt auf
const LIMIT := LOADING + TIMEOUT + 10.0       ## danach ist in jedem Fall Schluss

var world: Node
var table: PitchTable
var _t := 0.0
var _alone := false                ## Host: wartet noch auf den ladenden Gast
var _over := false
var _step := 0                     ## so weit ist die Gegenseite
var _heard: Array = []             ## Gast: [Zug, Stufe, Zeichner, Begriff oder ""] je Nachricht
var _sum := 0                      ## vom Host genannte Prüfsumme


func _init(w: Node) -> void:
	world = w
	table = w.pitch
	name = "PitchCheck"


func _ready() -> void:
	if Net.is_host():
		_host.call_deferred()
	else:
		_guest.call_deferred()


## Zeitsperre außerhalb der Welt: Ein Gast, der nie eine Welt bekommt oder sie mit dem Host verliert, hat
## keinen PitchCheck mehr und bliebe sonst für immer stehen.
static func guard(tree: SceneTree) -> void:
	tree.create_timer(LIMIT).timeout.connect(func() -> void:
		print("PITCHTEST FEHLER: nach %d s abgebrochen, die Gegenseite fehlt" % LIMIT)
		tree.quit(1))


func _process(delta: float) -> void:
	_t += delta
	if _t > (LOADING if _alone else TIMEOUT) and not _over:
		_finish(false, "Zeitüberschreitung (Stufe %d, Partie %s)" % [_step, table.seen])


func _board() -> Whiteboard:
	return world.boards.boards[0]


func _ink() -> int:
	return _board().feed.log.checksum()


# --- Host ---------------------------------------------------------------------------------------

func _host() -> void:
	if not await _until(func() -> bool: return world.local_blob != null and world.boards.hand != null):
		return
	var before := _ink()
	var bot := PitchBot.new(world, PitchBot.PEER)
	bot.skill = 0.0
	world.add_child(bot)
	bot.open(_board())
	if not await _until(func() -> bool: return table.stage() == S.DRAW and _board().feed.log.pieces.size() > 3):
		return
	var r := table.match_round
	r.rounds = 1
	print("PITCHTEST Host: Bot malt „%s“, %d Stücke, warte auf den Gast" % [r.word, _board().feed.log.pieces.size()])
	if (world.saver.capture().world.boards.list[0].ink as String) != table._before or before != _sum_of(table._before):
		return _finish(false, "der Spielstand mitten in der Partie enthält nicht das alte Bild")
	# Ohne Gast läuft die Zeit nicht weg
	_alone = true
	while Net.players.size() < 2 or _step < 1:
		r.game.time_left = maxf(r.game.time_left, 60.0)
		if _over:
			return
		await get_tree().process_frame
	_alone = false
	_t = 0.0
	var guest: int = Net.players.keys().filter(func(p: int) -> bool: return p != 1)[0]
	if not await _until(func() -> bool: return r.game.has(guest)):
		return
	print("PITCHTEST Host: Gast ist mitten im Zug dabei, Rest %d s" % ceili(r.game.time_left))
	# Ein veränderter Client wischt und malt dazwischen: Das Board gehört dem Zeichner
	var pieces := _board().feed.log.pieces.size()
	if not await _until(func() -> bool: return _step >= 2):
		return
	if _board().feed.log.pieces.size() < pieces:
		return _finish(false, "der Gast konnte dem Zeichner das Bild wegwischen")
	# Der Host rät richtig, malt danach selbst nichts, dann ist der Gast dran. Wartezeiten werden kurz
	table.guess(r.options.find(r.word))
	while not (r.stage == S.READY and r.drawer == guest or r.stage == S.OVER):
		if _over:
			return
		if r.stage == S.DRAW:
			r.game.time_left = minf(r.game.time_left, 2.0)
		await get_tree().process_frame
	if r.stage == S.OVER:
		return _finish(false, "der Gast kam nie zum Malen")
	if not await _until(func() -> bool: return _step >= 3):
		return
	await get_tree().create_timer(0.8).timeout
	_compare.rpc_id(guest, _ink())
	if not await _until(func() -> bool: return _step >= 4):
		return
	table.guess(r.options.find(r.word))
	r.leave(PitchBot.PEER)
	if not await _until(func() -> bool: return r.stage == S.OVER):
		return
	var last := r.view(1)
	print("PITCHTEST Host: Endstand %s, Sieger %s" % [last.scores, last.winners])
	if last.scores.get(guest, 0) <= 0:
		return _finish(false, "der Gast hat keine Punkte: %s" % last.scores)
	r.close()
	table._publish()
	if _ink() != before:
		return _finish(false, "nach dem Spiel hängt nicht das alte Bild am Board")
	_compare.rpc_id(guest, before)
	if not await _until(func() -> bool: return _step >= 5 and Net.players.size() == 1):
		return
	_finish(true, "Host: Partie gespielt, altes Bild ist zurück")


static func _sum_of(ink: String) -> int:
	var log := BoardLog.new()
	log.from_text(ink)
	return log.checksum()


# --- Gast ---------------------------------------------------------------------------------------

## Jede Nachricht über die Partie läuft hier vorbei, bevor irgendetwas sie auswertet.
func note(view: Dictionary) -> void:
	_heard.append([view.turn, view.stage, view.drawer, view.get("word", "")])


func _guest() -> void:
	var me := Net.my_id()
	if not await _until(func() -> bool: return world.sync.has_snapshot and world.local_blob != null and world.boards.hand != null):
		return
	if table.stage() != S.DRAW or table.seen.has("word"):
		return _finish(false, "der Snapshot zeigt keine laufende Runde oder verrät den Begriff: %s" % table.seen)
	print("PITCHTEST Gast: Snapshot mit laufender Runde, Rest %d s, %d Stücke am Board" % [ceili(table.clock), _board().feed.log.pieces.size()])
	table.watcher = note
	_step_to(-0.6, 1.9)
	_tell(1)
	await get_tree().create_timer(0.6).timeout      # der Host muss die Position kennen
	table.use(_board())
	if not await _until(func() -> bool: return table.may_guess()):
		return
	world.boards._req_wipe.rpc_id(1, 0)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_3
	key.pressed = true
	var slot: int = world.local_blob.inventory.selected
	Input.parse_input_event(key)
	if not await _until(func() -> bool: return table.last_guess == 2):
		return
	if world.local_blob.inventory.selected != slot:
		return _finish(false, "die 3 hat beim Raten auch die Hotbar umgeschaltet")
	_tell(2)
	if not await _until(func() -> bool: return table.stage() == S.REVEAL):
		return
	print("PITCHTEST Gast: aufgelöst, es war „%s“" % table.seen.word)
	# Selbst malen
	if not await _until(func() -> bool: return table.draws(me) and table.stage() == S.READY):
		return
	var bot := BoardBot.new(world)
	bot.speed = 4.0
	world.add_child(bot)
	bot.go(_board(), 0.2)
	if not await _until(func() -> bool: return table.stage() == S.DRAW and BoardToolData.in_hand(world.local_blob) != null):
		return
	print("PITCHTEST Gast: malt „%s“, der Stift kam von selbst" % table.seen.word)
	await bot.draw(BoardBot.lines_of(PitchSketches.of("Cloud"), BoardScript.BLUE))
	_tell(3)
	if not await _until(func() -> bool: return _sum != 0):
		return
	if _board().feed.log.pieces.is_empty() or _sum != _ink():
		return _finish(false, "Bild beim Malen ungleich: %d ≠ %d (%d Stücke)" % [_sum, _ink(), _board().feed.log.pieces.size()])
	_sum = 0
	_tell(4)
	if not await _until(func() -> bool: return _sum != 0):
		return
	await get_tree().create_timer(0.3).timeout
	if _sum != _ink() or _board().artist != -1 or table.board != -1:
		return _finish(false, "altes Bild fehlt beim Gast: %d ≠ %d, Board %d" % [_sum, _ink(), table.board])
	var secret := 0
	for h: Array in _heard:
		if h[1] in [S.READY, S.DRAW]:
			secret += 1
			if (h[3] != "") != (h[2] == me):
				return _finish(false, "Begriff bei jemandem, der ihn nicht haben darf (oder fehlt beim Zeichner): %s" % [h])
	print("PITCHTEST Gast: %d Nachrichten geprüft, %d davon vor einer Auflösung" % [_heard.size(), secret])
	_tell(5)
	_finish(secret > 3, "Gast: mitten drin eingestiegen, geraten, gemalt, nichts verraten")


func _step_to(side: float, distance: float) -> void:
	var blob: Blob = world.local_blob
	var spot := _board().to_global(Vector3(side, 0, distance))
	spot.y = _board().global_position.y - 1.53
	blob.global_position = spot
	blob.velocity = Vector3.ZERO


# --- Gemeinsames --------------------------------------------------------------------------------

func _tell(step: int) -> void:
	_reached.rpc(step)


@rpc("any_peer", "call_remote", "reliable")
func _reached(step: int) -> void:
	_step = step


@rpc("authority", "call_remote", "reliable")
func _compare(sum: int) -> void:
	_sum = sum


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
	print("PITCHTEST %s: %s" % ["ok" if ok else "FEHLER", text])
	await get_tree().create_timer(0.5).timeout
	get_tree().quit(0 if ok else 1)
