class_name BoardBot
extends Node
## Malt ohne Maus: lenkt den Blick des eigenen Blobs über das Board und drückt dabei LMB oder E, also
## auf demselben Weg wie ein Spieler. Für --whiteboard (Bilder, Leistung) und den Netzwerktest.

const STAND := 1.12                ## m vor dem Board
const HOP := 3.2                   ## m/s zwischen zwei Strichen
const SHORT_S := 0.28              ## so lange dauert auch der kürzeste Strich, sonst schneidet er Kurven

signal finished

var world: Node
var board: Whiteboard
var speed := 0.9                   ## m/s beim Malen
var hold_last := false             ## am Ende nicht absetzen (Bild mitten im Strich)

var _strokes: Array[PackedVector2Array] = []
var _at := Vector2(BoardLog.SIZE) * 0.5
var _along := 0.0
var _resting := 0.0
var _down := false
var _look_at := Vector3.INF


func _init(w: Node) -> void:
	world = w
	name = "BoardBot"
	process_priority = -1              # vor der Kamera des Blobs


func hand() -> BoardHand:
	return world.boards.hand


## Vor das Board stellen, side Meter neben die Mitte.
func go(b: Whiteboard, side := 0.0, distance := STAND) -> void:
	board = b
	var blob: Blob = world.local_blob
	blob.bot = true
	var spot := b.to_global(Vector3(side, 0, distance))
	spot.y = b.global_position.y - (Whiteboard.ROLL_Y if b.rolling else 1.55) + 0.02
	blob.global_position = spot
	blob.velocity = Vector3.ZERO
	blob.reset_physics_interpolation()
	hand().bot = {"use": false, "interact": false}
	_aim(b.to_world(_at))


## Werkzeug von der Ablage nehmen (oder tauschen) und warten, bis es in der Hand liegt.
func grab(slot: int) -> bool:
	world.boards.take(board, slot)
	for i in 600:
		await get_tree().process_frame
		var tool := BoardToolData.in_hand(world.local_blob)
		if tool and BoardTray.slot_for(tool.id) == slot:
			await wait(0.15)
			return true
	return false


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## Diese Linienzüge nachfahren (Rasterpunkte).
func draw(lines: Array[PackedVector2Array]) -> void:
	_strokes = lines.duplicate()
	_along = 0.0
	await finished


## E halten, bis das Board leer ist.
func wipe_everything() -> void:
	_at = Vector2(BoardLog.SIZE) * 0.5
	_aim(board.to_world(_at))
	await wait(0.2)
	hand().bot.interact = true
	await wait(BoardHand.HOLD_S + 0.4)
	hand().bot.interact = false


func look(at: Vector2) -> void:
	_at = at
	_aim(board.to_world(at))


## Blick auf einen Punkt in der Welt.
func _aim(point: Vector3) -> void:
	_look_at = point


func _process(delta: float) -> void:
	if board == null or world.local_blob == null or hand() == null:
		return
	if not _strokes.is_empty():
		_step(delta)
	var blob: Blob = world.local_blob
	var d := _look_at - (blob.get_global_transform_interpolated().origin + Vector3.UP * Blob.EYE_HEIGHT)
	blob.look_yaw = atan2(-d.x, -d.z)
	blob.look_pitch = atan2(d.y, Vector2(d.x, d.z).length())


func _step(delta: float) -> void:
	var line := _strokes[0]
	if not _down:
		var start := line[0]
		_at = _at.move_toward(start, HOP / BoardLog.STEP * delta)
		look(_at)
		_resting = _resting + delta if _at.is_equal_approx(start) else 0.0
		if _resting > 0.045:
			_down = true
			_resting = 0.0
			_along = 0.0
			hand().bot.use = true
		return
	var length := 0.0
	for i in range(1, line.size()):
		length += line[i].distance_to(line[i - 1])
	_along += minf(speed / BoardLog.STEP, maxf(length, 1.0) / SHORT_S) * delta
	var left := _along
	var at := line[-1]
	for i in range(1, line.size()):
		var way := line[i].distance_to(line[i - 1])
		if left <= way:
			at = line[i - 1].lerp(line[i], left / maxf(way, 0.001))
			left = -1.0
			break
		left -= way
	look(at)
	if left < 0.0:
		return
	# Der Stift hinkt dem Blick etwas nach: kurz stehen lassen, dann absetzen
	_resting += delta
	if _resting < 0.09 or (hold_last and _strokes.size() == 1):
		return
	_resting = 0.0
	_down = false
	hand().bot.use = false
	_strokes.pop_front()
	if _strokes.is_empty():
		finished.emit()


# --- Vorlagen ------------------------------------------------------------------------------

## Striche eines Protokolls mit diesem Werkzeug (−1 = alle) als Linienzüge.
static func lines_of(log: BoardLog, tool := -1) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for p in log.pieces:
		if tool < 0 or p.tool == tool:
			out.append(p.at.duplicate())
	return out


## Beispielzeichnung: ein Blob mit großen Plänen. at = links oben.
static func sketch(at: Vector2, size := 1.0) -> BoardLog:
	var s := BoardScript.new(11)
	var put := func(points: Array, tool: int, soft := true) -> void:
		var line := PackedVector2Array()
		for p: Vector2 in points:
			line.append(at + p * size)
		s.stroke(BoardScript.curve(line, 7) if soft else line, tool)
	# Körper, Augen, Mund, Arme
	put.call([Vector2(150, 520), Vector2(120, 330), Vector2(190, 150), Vector2(330, 110), Vector2(470, 170), Vector2(530, 350), Vector2(500, 530), Vector2(330, 580), Vector2(150, 520)], BoardScript.BLUE)
	s.circle(at + Vector2(265, 300) * size, 42 * size, BoardScript.BLUE)
	s.circle(at + Vector2(395, 300) * size, 42 * size, BoardScript.BLUE)
	put.call([Vector2(275, 306), Vector2(282, 312)], BoardScript.BLUE, false)
	put.call([Vector2(405, 306), Vector2(412, 312)], BoardScript.BLUE, false)
	put.call([Vector2(255, 415), Vector2(330, 470), Vector2(410, 410)], BoardScript.BLUE)
	put.call([Vector2(520, 380), Vector2(610, 330), Vector2(660, 240)], BoardScript.BLUE)
	put.call([Vector2(135, 400), Vector2(60, 460), Vector2(40, 540)], BoardScript.BLUE)
	s.write("HI!", at + Vector2(640, 90) * size, 110 * size, BoardScript.BLUE)
	return s.log


## Randvolles Board für Bilder: Startbild und viele Ideen darum herum.
static func crowded(text: Callable) -> BoardLog:
	var s := BoardScript.new(3)
	s.log = BoardScript.start_picture(&"garage", text)
	for p in BoardBot.sketch(Vector2(1160, 1480), 0.82).pieces:
		s.stroke(p.at, p.tool)
	for i in 2:
		s.tick(Vector2(190, 560 + 250 * i), 105, BoardScript.GREEN)
	s.write("PIZZA = FUEL", Vector2(2130, 1650), 96, BoardScript.GREEN)
	s.arrow(Vector2(2100, 1850), Vector2(1960, 1790), BoardScript.BLACK)
	s.write("OUR CEO", Vector2(2140, 1820), 90, BoardScript.BLACK)
	s.write("WHY SO HOT?", Vector2(150, 1690), 96, BoardScript.RED)
	s.write("OPEN DOOR = COOLING", Vector2(150, 1845), 62, BoardScript.BLACK)
	s.circle(Vector2(1500, 230), 95, BoardScript.RED)
	for i in 8:
		var ray := Vector2.from_angle(TAU * i / 8.0)
		s.stroke(PackedVector2Array([Vector2(1500, 230) + ray * 125, Vector2(1500, 230) + ray * 175]), BoardScript.RED)
	return s.log
