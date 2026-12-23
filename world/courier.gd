class_name Courier
extends Node3D
## Paketbote zu Fuß (nur Optik, auf jedem Rechner gleich): läuft den Weg ab, den der Host ihm vorgibt
## (courier_service.gd), trägt dabei die Ware sichtbar vor sich her, klingelt und jubelt an der Tür.
## Im Hauptmenü (menu_stage.gd) läuft damit auch der eigene Blob, dann ohne Dienstkleidung (uniform).

const VAN := &"postvan"          ## sein Auto (data/cars/postvan.tres)
const SPEED := 2.6
const HURRY := 0.35              ## so viel schneller höchstens, wenn er dem Host hinterherläuft
const LOST := 3.0                ## ab diesem Abstand zum Host springt er an die richtige Stelle (m)
const COLOR := Color("f2b134")   ## gelber Blob eines Paketdienstes ohne Namen
const CAP := Color("3b4a6b")
const REACH := 0.55              ## Abstand vom Boten zur nahen Seite der Ware (m)
const STEP_UP := 0.6             ## höher steigt er nicht (m)

signal arrived

var path := PackedVector3Array()   ## Eckpunkte, die noch vor ihm liegen
var load_id := &""
var color := COLOR
var uniform := true              ## Mütze und Klemmbrett
var _speed := SPEED
var _look := Vector3.ZERO        ## dorthin dreht er sich im Stehen
var _ground := NAN
var _visual: BlobVisual          ## bewegt sich wie die Spieler-Blobs: Schritte, Arme, Blick
var _load: Node3D
var _board: Node3D               ## Klemmbrett unter dem Arm
var _body := CourierBody.new()


## Bote in Dienstkleidung, auch am Steuer seines Vans
static func in_uniform() -> BlobModel:
	var model := BlobModel.new(COLOR)
	model.wear(cap())
	return model


static func cap() -> HatData:
	var hat := HatData.new()
	hat.id = &"courier"
	hat.shape = &"cap"
	hat.color = CAP
	hat.accent = COLOR
	return hat


func _ready() -> void:
	# Bewegt sich je Bild, nicht im Physiktakt
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_visual = BlobVisual.new(color, self)
	add_child(_visual)
	if uniform:
		_visual.model.wear(cap())
		_board = Shapes.at(Shapes.box(Vector3(0.18, 0.24, 0.02), Palette.CREAM, 0.01), Vector3(0.4, 0.42, -0.06), Vector3(0, PI * 0.5, 0))
		_visual.model.pivot.add_child(_board)
	_body.position = global_position
	add_child(_body)


## Neuer Weg, ersetzt den laufenden. Der erste Punkt ist, wo der Bote beim Host gerade steht.
func walk(points: PackedVector3Array, item_id: StringName) -> void:
	carry(item_id)
	if points.is_empty():
		path = points
		return
	var behind := _flat(global_position).distance_to(_flat(points[0]))
	if behind > LOST:
		global_position = Vector3(points[0].x, global_position.y, points[0].z)
		behind = 0.0
	_speed = SPEED * (1.0 + minf(behind * 0.2, HURRY))
	path = points.slice(1)
	_look = Vector3.ZERO


func is_walking() -> bool:
	return not path.is_empty()


## Im Stehen zu diesem Punkt drehen.
func face_to(at: Vector3) -> void:
	_look = at


## Ware in die Hände nehmen, &"" = Hände leer.
func carry(item_id: StringName) -> void:
	if item_id == load_id:
		return
	load_id = item_id
	if _load:
		_load.queue_free()
		_load = null
	var data := ItemDB.get_item(item_id) if item_id != &"" else null
	if _board:
		_board.visible = data == null
	_visual.carry_pose = 1.0 if data else 0.0
	_visual.carry_strain = clampf(data.weight_kg / 60.0, 0.0, 1.0) if data else 0.0
	if data == null:
		_visual.hold_load(null, null)
		return
	_load = ItemVisual.build(data)
	_load.position = hold_at(data.size)
	add_child(_load)
	_visual.hold_load(_load, LoadGrip.of(data))


## Andere Farbe, anderer Hut (id aus data/hats/), nur ohne Dienstkleidung.
func restyle(c: Color, hat: StringName) -> void:
	color = c
	if _visual and not uniform:
		_visual.restyle(c, hat)


func cheer(seconds: float) -> void:
	_visual.face.cheer(seconds)


## Mitte der Ware vor dem Boten
static func hold_at(size: Vector3) -> Vector3:
	return Vector3(0.0, maxf(0.78, size.y * 0.5 + 0.15), -(REACH + size.z * 0.5))


## Ware steht: Hände leer, klingeln, freuen.
func ring(seconds: float, bell: bool) -> void:
	carry(&"")
	_visual.face.cheer(seconds)
	if bell:
		Sfx.play("bell", global_position + Vector3.UP * 1.5, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	# Boden unter den Füßen: Gelände, Hof und Rampen sind verschieden hoch
	var from := global_position + Vector3.UP * (STEP_UP if not is_nan(_ground) else 3.0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 6.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		_ground = hit.position.y
	var here: Array[Vector3] = []
	for b: Blob in get_tree().get_nodes_in_group("blobs"):
		if b.local:
			here.append(b.ragdoll_body.torso.global_position if b.is_ragdoll() and b.ragdoll_body else b.global_position)
	_body.follow(global_position, here, delta)


func _process(delta: float) -> void:
	if not is_nan(_ground):
		global_position.y = lerpf(global_position.y, _ground, 1.0 - exp(-delta * 14.0))
	var left := _speed * delta
	while left > 0.0 and not path.is_empty():
		var to := path[0] - global_position
		to.y = 0.0
		var d := to.length()
		if d > 0.01:
			var step := minf(left, d)
			global_position += to / d * step
			left -= step
			_turn(to, delta)
		if d <= left + 0.02:
			path.remove_at(0)
			if path.is_empty():
				arrived.emit()
	if path.is_empty() and _look != Vector3.ZERO:
		_turn(_look - global_position, delta)


func _turn(to: Vector3, delta: float) -> void:
	if Vector2(to.x, to.z).length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-delta * 9.0))


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)
