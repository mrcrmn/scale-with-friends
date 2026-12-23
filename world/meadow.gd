class_name Meadow
extends Node3D
## Gras, Blumen und Pilze rund um die Kamera, die gerade zeigt: füllt die Felder des MeadowPlan
## nach und nach und räumt weit entfernte wieder ab. Was wo wächst, rechnet ein Hintergrund-Thread
## aus (rund 2 ms je Feld), damit die Fahrt nicht ruckelt. Reine Optik ohne Schatten und
## Kollision. Der Shader lässt die Halme im Wind wippen und am Rand des Kreises
## in den Boden schrumpfen, so ploppt nichts auf.

const RADIUS := 2                ## Felder in jede Richtung
const FADE := Vector2(44.0, 62.0)   ## ab hier schrumpfen die Halme, dort sind sie weg
const SHIMMER := 0.35            ## so viel heller wird Gras, das eine Böe umlegt: So sieht man sie laufen

var plan: MeadowPlan
var _cells := {}                 ## Vector2i → Node3D
var _mats := {}                  ## Windwerte → Material: Jede Art geht anders mit dem Wind, Pilze gar nicht
var _task := -1                  ## laufende Berechnung im WorkerThreadPool
var _task_cell := Vector2i.ZERO
var _task_items: Array[Dictionary] = []


func _init(meadow: MeadowPlan) -> void:
	plan = meadow
	name = "Wiese"


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := MeadowPlan.cell_of(cam.global_position.x, cam.global_position.z)
	for k: Vector2i in _cells.keys():
		if maxi(absi(k.x - at.x), absi(k.y - at.y)) > RADIUS + 1:
			_cells[k].queue_free()
			_cells.erase(k)
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		_finish_task()
		_cells[_task_cell] = _plant(_task_cell, _task_items)
	var next := _next_missing(at)
	if next != Vector2i.MAX:
		_task_cell = next
		_task = WorkerThreadPool.add_task(func() -> void: _task_items = plan.items(next))


func _exit_tree() -> void:
	if _task >= 0:
		_finish_task()


func _finish_task() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1


## Nächstes leeres Feld, von der Mitte nach außen (Vector2i.MAX = alles gefüllt).
func _next_missing(at: Vector2i) -> Vector2i:
	for ring in RADIUS + 1:
		for dz in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dz)) == ring and not _cells.has(at + Vector2i(dx, dz)):
					return at + Vector2i(dx, dz)
	return Vector2i.MAX


func _plant(cell: Vector2i, items: Array[Dictionary]) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3((cell.x + 0.5) * MeadowPlan.CELL, 0.0, (cell.y + 0.5) * MeadowPlan.CELL)
	var by_piece := {}
	for it in items:
		if not by_piece.has(it.piece):
			by_piece[it.piece] = []
		by_piece[it.piece].append(it)
	for piece: StringName in by_piece:
		var mmi := Instances.batch(piece, by_piece[piece], root.position, _material(piece))
		if mmi:
			mmi.position = Vector3.ZERO
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.layers = PuddlePlane.LAYER_SKIP         # fehlt in Pfützen niemandem
			Instances.limit(mmi, FADE.y + MeadowPlan.CELL * 0.75)    # dahinter ist jeder Halm geschrumpft
			root.add_child(mmi)
	add_child(root)
	return root


func _material(piece: StringName) -> ShaderMaterial:
	var wind := PlantWind.material_args(piece)
	if not _mats.has(wind):
		var m := Instances.material.callv(wind).duplicate() as ShaderMaterial
		m.set_shader_parameter("fade_begin", FADE.x)
		m.set_shader_parameter("fade_end", FADE.y)
		m.set_shader_parameter("upright", 0.75)
		m.set_shader_parameter("shimmer", SHIMMER if wind[0] > 0.0 else 0.0)
		_mats[wind] = m
	return _mats[wind]
