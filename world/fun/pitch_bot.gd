class_name PitchBot
extends Node
## --pitch: ein Mitspieler für Pitch & Guess, damit man es allein ausprobieren kann. Er steht als
## Test-Blob neben dem Board, malt eine seiner Skizzen Strich für Strich und rät mit etwas Glück.
## Läuft nur auf dem Host und nimmt dieselben Wege wie ein Mitspieler am Netz. auto: Auch der eigene
## Blob malt und rät von selbst (Bilder).

const PEER := 99                   ## Nummer des Test-Blobs
const SPEED := 1.5                 ## m/s beim Malen
const PAUSE := 0.28                ## s zwischen zwei Strichen
const SKILL := 0.65                ## so oft liegt er mit einer Antwort richtig
const THINK := Vector2(9.0, 24.0)  ## s bis zur ersten Antwort
const AT_WORK := Vector2(1.02, 0.62)   ## Platz beim Malen: m neben und vor der Mitte des Boards
const AT_REST := Vector2(1.25, 2.1)    ## und beim Raten
const WALK := 2.2                  ## m/s

var world: Node
var table: PitchTable
var auto := false
var skill := SKILL
var first := 0                     ## wer zuerst malt: PEER oder der eigene Blob

var _strokes: Array[BoardLog.Piece] = []
var _done := 0                     ## Punkte des laufenden Strichs, die schon stehen
var _along := 0.0
var _rest := 1.2
var _turn := -1
var _think := 0.0
var _sid := 0
var _pilot: BoardBot
var _blob: Blob


func _init(w: Node, draws_first: int) -> void:
	world = w
	table = w.pitch
	first = draws_first
	name = "PitchBot"


## An dieses Board stellen, den Tisch aufmachen und loslegen.
func open(b: Whiteboard) -> void:
	_blob = world.spawn_blob(PEER, false, Transform3D(Basis(), _spot(b, AT_REST)))
	_blob.set_meta("dummy", true)
	_blob.set_look(Palette.blob(2), &"")
	_blob.visual.set_name_tag(tr("Practice Bot"))
	_stand(b)
	table.names[PEER] = [tr("Practice Bot"), Palette.blob(2)]
	for peer: int in ([PEER, table.me()] if first == PEER else [table.me(), PEER]):
		table._host_wish(peer, b.index, PitchTable.Wish.JOIN)
	# Der Bot kennt nur ein paar Begriffe; für Bilder malt auch der eigene Blob einen davon
	table.match_round.known[PEER] = PitchSketches.words()
	if auto:
		table.match_round.known[table.me()] = PitchSketches.words()
	await get_tree().create_timer(1.0).timeout
	table._host_wish(table.me(), b.index, PitchTable.Wish.START)
	if auto:
		table.match_round.rounds = 1


## Den eigenen Blob so vor das Board stellen, dass er es ganz sieht.
func _stand(b: Whiteboard) -> void:
	var me: Blob = world.local_blob
	me.global_position = _spot(b, Vector2(-0.35, 2.35))
	me.reset_physics_interpolation()
	var d := b.global_position - (me.global_position + Vector3.UP * Blob.EYE_HEIGHT)
	me.look_yaw = atan2(-d.x, -d.z)
	me.look_pitch = atan2(d.y, Vector2(d.x, d.z).length())


## Punkt am Boden: x Meter neben, y Meter vor der Mitte des Boards.
func _spot(b: Whiteboard, at: Vector2) -> Vector3:
	var p := b.to_global(Vector3(at.x, 0, at.y))
	p.y = b.global_position.y - (Whiteboard.ROLL_Y if b.rolling else 1.55) + 0.02
	return p


## Zum Malen ans Board, zum Raten einen Schritt zurück, immer mit Blick aufs Bild.
func _walk(delta: float) -> void:
	var b := table.place()
	var goal := _spot(b, AT_WORK if table.match_round.drawer == PEER and table.match_round.live() else AT_REST)
	var pos := _blob.global_position.move_toward(goal, WALK * delta)
	_blob.velocity = (pos - _blob.global_position) / delta
	_blob.global_position = pos
	var look := b.global_position - pos
	if pos.distance_to(goal) > 0.05:
		look = goal - pos
	_blob.look_yaw = atan2(-look.x, -look.z)
	_blob.rotation.y = lerp_angle(_blob.rotation.y, _blob.look_yaw, 1.0 - exp(-9.0 * delta))


func _process(delta: float) -> void:
	var r := table.match_round
	if r and table.place():
		_walk(delta)
	if r == null or r.stage != PitchRound.Stage.DRAW:
		_strokes.clear()
		return
	if r.turn_no != _turn:
		_turn = r.turn_no
		_think = randf_range(THINK.x, THINK.y)
		if r.drawer == PEER:
			_start(r.word)
		elif auto and r.drawer == table.me():
			_steer(r.word)
	if r.drawer == PEER:
		_draw(delta)
	elif r.may_guess(PEER):
		_guess(delta, r)
	if auto and r.may_guess(table.me()):
		_own_guess(r)


func _start(word: String) -> void:
	var sketch := PitchSketches.of(word)
	_strokes = sketch.pieces.duplicate() if sketch else [] as Array[BoardLog.Piece]
	_done = 0
	_along = 0.0
	_rest = 0.8


## Weiter auf dem laufenden Strich, neue Punkte gehen an alle.
func _draw(delta: float) -> void:
	if _strokes.is_empty() or table.place().sweeping():
		return
	_rest -= delta
	if _rest > 0.0:
		return
	var line := _strokes[0]
	_along += SPEED / BoardLog.STEP * delta
	var p := BoardLog.Piece.new()
	p.tool = line.tool
	while _done < line.at.size() and p.at.size() < BoardLog.MAX_POINTS:
		var way := line.at[_done].distance_to(line.at[_done - 1]) if _done > 0 else 0.0
		if way > _along:
			break
		_along -= way
		p.at.append(line.at[_done])
		p.wide.append(line.wide[_done])
		_done += 1
	if p.at.is_empty():
		return
	var b := table.place()
	if _done == p.at.size():
		p.flags |= BoardLog.BEGIN
		_blob.visual.hold_item(world.make_item(BoardTray.SLOTS[line.tool]))
		_sid = b.feed.log.next_sid
	p.sid = _sid
	if _done == line.at.size():
		p.flags |= BoardLog.END
		_strokes.pop_front()
		_done = 0
		_along = 0.0
		_rest = PAUSE
	if Net.is_online():
		world.boards._ink.rpc(b.index, PEER, 0, BoardLog.pack_piece(p))
	world.boards._apply_ink(b, PEER, 0, [p] as Array[BoardLog.Piece])


func _guess(delta: float, r: PitchRound) -> void:
	_think -= delta
	if _think > 0.0:
		return
	_think = randf_range(3.0, 7.0)
	var pick := r.options.find(r.word)
	if randf() > skill:
		pick = randi() % r.options.size()
	table._host_guess(PEER, r.turn_no, pick)


## Für Bilder: erst daneben, später richtig.
func _own_guess(r: PitchRound) -> void:
	var missed: int = r.wrong[table.me()].size() if r.wrong.has(table.me()) else 0
	var right := r.options.find(r.word)
	if missed == 0 and r.game.time_left < PitchRound.DRAW_S - 9.0:
		table.guess((right + 2) % r.options.size())
	elif r.game.time_left < PitchRound.DRAW_S - 22.0:
		table.guess(right)


## Den eigenen Blob ans Board stellen und malen lassen wie bei --whiteboard.
func _steer(word: String) -> void:
	if _pilot == null:
		_pilot = BoardBot.new(world)
		world.add_child(_pilot)
	_pilot.speed = 1.6
	_pilot.go(table.place(), 0.12)
	var ink := PitchSketches.of(word)
	for tool: int in [BoardScript.BLUE, BoardScript.BLACK, BoardScript.RED, BoardScript.GREEN]:
		var lines := BoardBot.lines_of(ink, tool)
		if not lines.is_empty() and await _pilot.grab(tool):
			await _pilot.draw(lines)


## --pitch guess|draw|hall: Tisch mit Bot am Board in der Garage oder in der Halle. Für ein Bild
## (--screenshot) spielt auch der eigene Blob von selbst.
static func demo(w: Node, what: String) -> void:
	var b: Whiteboard = w.boards.boards[0]
	if what.contains("hall"):
		b = w.boards.boards[1]
		(w.hall.find_child("Einrichtung", true, false) as HallDecor)._apply(HallPlan.Stage.TEAM)
	var bot := PitchBot.new(w, w.local_blob.peer_id if what.contains("draw") else PEER)
	bot.auto = Args.screenshot_path != ""
	w.add_child(bot)
	bot.open(b)
