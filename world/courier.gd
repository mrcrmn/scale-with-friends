class_name Courier
extends Node3D
## Paketbote (nur Optik): läuft von der Straße zur Garage, klingelt, stellt das
## Paket ab und geht wieder. Bei allen gleich, über fx_all angestoßen.

const SPEED := 2.6
const COLOR := Color("f2b134")   ## gelber Blob eines Paketdienstes ohne Namen
const CAP := Color("3b4a6b")
const PARCEL := 1.6              ## Paket so breit, dass beide Hände es greifen

var _path: Array[Vector3] = []
var _wait := 0.0
var _rang := false
var _visual: BlobVisual          ## bewegt sich wie die Spieler-Blobs: Schritte, Arme, Blick
var _parcel: Node3D              ## trägt er bis zur Tür, dort steht dann die Lieferung
var _board: Node3D               ## Klemmbrett, liegt auf dem Paket und kommt danach unter den Arm


static func walk(parent: Node, to: Vector3) -> Courier:
	var c := Courier.new()
	var start := Vector3(to.x + 5.0, 0.0, Street.Z - Street.WIDTH * 0.5 - 0.6)
	var door := Vector3(to.x + 0.6, 0.0, to.z + 0.7)
	c._path = [door, Vector3(start.x - 9.0, 0.0, start.z)]
	parent.add_child(c)
	c.global_position = start
	return c


func _ready() -> void:
	name = "Courier"
	# Bewegt sich je Bild, nicht im Physiktakt
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_visual = BlobVisual.new(COLOR, self)
	_visual.carry_pose = 1.0
	add_child(_visual)
	var cap := HatData.new()
	cap.id = &"courier"
	cap.shape = &"cap"
	cap.color = CAP
	cap.accent = COLOR
	_visual.model.wear(cap)
	var body := _visual.model.pivot
	# Paket vor dem Bauch, das Klemmbrett liegt obenauf
	_parcel = ModelShelf.take(ItemVisual.FILE, &"paket")
	ItemVisual.tint(_parcel, Palette.CARDBOARD)
	_parcel.scale = Vector3.ONE * PARCEL
	body.add_child(Shapes.at(_parcel, Vector3(0, 0.48, -0.62)))
	_board = Shapes.at(Shapes.box(Vector3(0.18, 0.24, 0.02), Palette.CREAM, 0.01), Vector3(0, 0.48 + _parcel.get_aabb().end.y * PARCEL + 0.01, -0.62), Vector3(-PI * 0.5, 0.2, 0))
	body.add_child(_board)
	_visual.hold_load(_parcel, LoadGrip.new(Grips.scan(_parcel, Vector3.ZERO, 5.0, LoadGrip.STEP)))


func _process(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		return
	if _path.is_empty():
		queue_free()
		return
	var target := _path[0]
	var to := target - global_position
	to.y = 0.0
	if to.length() < 0.1:
		_path.pop_front()
		if not _rang:
			_rang = true
			_wait = 2.2
			_parcel.visible = false
			_visual.carry_pose = 0.0
			_visual.face.cheer(_wait)
			_board.position = Vector3(0.4, 0.42, -0.06)
			_board.rotation = Vector3(0, PI * 0.5, 0)
			Sfx.play("bell", global_position + Vector3.UP * 1.5, 0.0, 1.0)
		return
	var step := to.normalized() * minf(SPEED * delta, to.length())
	global_position += step
	rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), delta * 8.0)
