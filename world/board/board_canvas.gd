class_name BoardCanvas
extends SubViewport
## Leinwand eines Whiteboards: eine Textur, in die nur das Neue gezeichnet wird. Der Rest bleibt
## stehen (kein Leeren zwischen den Bildern), deshalb kostet ein volles Board nicht mehr als ein leeres,
## und in Ruhe passiert gar nichts. Muss alles neu gezeichnet werden, rechnet ein Thread die Dreiecke.

signal redrawn                     ## Neuaufbau ist auf der Leinwand

const PIXELS := Vector2i(2048, 1280)
const SHADER := preload("res://world/board/board_ink.gdshader")

var _ink: BoardInk
var _inks := PackedColorArray()
var _trails := {}
var _item: RID
var _mat: ShaderMaterial
var _sent := -1                    ## Bild, in dem zuletzt etwas an die Grafikkarte ging
var _task := -1
var _built: Array[BoardInk] = []
var _built_trails := {}
var _since: Array[BoardLog.Piece] = []     ## kam während des Neuaufbaus dazu
var _known := {}
var _off := false                  ## ohne Fenster gibt es nichts zu zeichnen


func _init() -> void:
	name = "Leinwand"
	size = PIXELS
	disable_3d = true
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	process_priority = 100         # nach allem, was in diesem Bild noch Striche bringt
	for c in BoardToolData.INKS:
		_inks.append(Palette.natural(c))
	_ink = BoardInk.new(_inks)
	_ink.fill()


func _ready() -> void:
	_off = DisplayServer.get_name() == "headless"
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_item = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(_item, find_world_2d().canvas)
	RenderingServer.canvas_item_set_material(_item, _mat.get_rid())
	RenderingServer.canvas_item_set_transform(_item, Transform2D(0.0, Vector2(PIXELS) / Vector2(BoardLog.SIZE), 0.0, Vector2.ZERO))
	set_process(true)              # einmal weiß füllen, danach nur bei Bedarf


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	if _item.is_valid():
		RenderingServer.free_rid(_item)
		_item = RID()


## Stück eines Strichs dazumalen.
func add(p: BoardLog.Piece) -> void:
	if _off:
		return
	if _task >= 0:
		_since.append(p)
	_ink.add(p, _trails)
	set_process(true)


func wipe_all() -> void:
	drop_rebuild()
	_ink.reset()
	_ink.fill()
	_trails.clear()
	set_process(true)


## Laufenden Neuaufbau verwerfen.
func drop_rebuild() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	_built = []
	_since.clear()


func busy() -> bool:
	return _task >= 0


## Alles neu zeichnen: erst das Protokoll, dann die eigenen unbestätigten Stücke. Bis der Thread
## fertig ist, bleibt das alte Bild stehen. known: vorläufige → bestätigte Strichnummern.
func rebuild(data: PackedByteArray, pending: Array[BoardLog.Piece], known := {}) -> void:
	if _off or _task >= 0:
		return
	_since = pending
	_known = known.duplicate()
	_built_trails = {}
	_built = []
	var trails := _built_trails
	var inks := _inks
	var into := _built
	_task = WorkerThreadPool.add_task(func() -> void: into.assign(BoardInk.build(data, inks, trails)), false, "Whiteboard zeichnen")
	set_process(true)


func _process(_delta: float) -> void:
	if _off:
		set_process(false)
		return
	# Was noch nicht auf dem Schirm war, darf nicht verloren gehen (z. B. Fenster minimiert)
	if _sent == Engine.get_frames_drawn():
		return
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_swap()
		return
	if _ink.is_empty():
		if _task < 0:
			RenderingServer.canvas_item_clear(_item)
			set_process(false)
		return
	RenderingServer.canvas_item_clear(_item)
	_flush()


## Neues Bild steht: weiß füllen und in einem Zug zeichnen, samt allem, was inzwischen dazukam.
func _swap() -> void:
	RenderingServer.canvas_item_clear(_item)
	for ink in _built:
		_send(ink)
	_built = []
	_trails = _built_trails
	for local: int in _known:
		if _trails.has(_known[local]):
			_trails[local] = _trails[_known[local]]
	for t: BoardInk.Trail in _trails.values():
		t.batch = -1
	_ink.reset()
	for p in _since:
		_ink.add(p, _trails)
	_since = []
	_flush()
	redrawn.emit()


func _flush() -> void:
	_send(_ink)
	_ink.reset()
	render_target_update_mode = SubViewport.UPDATE_ONCE
	_sent = Engine.get_frames_drawn()


func _send(ink: BoardInk) -> void:
	if not ink.is_empty():
		RenderingServer.canvas_item_add_triangle_array(_item, ink.indices, ink.points, ink.colors, ink.uvs)
