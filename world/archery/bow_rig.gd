class_name BowRig
extends Node3D
## Der Bogen mit Sehne und Pfeil. Beim Spannen biegen sich die Wurfarme so weit, dass die Sehne ihre
## Länge behält. Ursprung im Griff, geschossen wird nach −Z. Wo der Bogen steht und wie die Hände ihn
## halten, rechnet pose(): dieselbe Rechnung für die Ich-Ansicht (BowView) und die Körper (BowArm).

const FILE := "archery.glb"
const REST := Vector3(-0.026, 0.062, -0.012)   ## hier liegt der Schaft am Mittelstück an
const NOCK_Y := 0.052                          ## Höhe des Pfeils an der Sehne
const PULL := 0.50                             ## m, um die die Sehne nach hinten geht
const LONG := 0.762                            ## Pfeil vom Saugnapf bis zur Kerbe
const STRING := Color("f2ead8")

var arrow: MeshInstance3D
var draw := 0.0
var fine := 1.0                ## Dicke der Sehne
var twang := 0.0               ## s seit dem Loslassen: Die Sehne schwingt nach
var _limbs: Array[Node3D] = []
var _cords: Array[MeshInstance3D] = []
var _tip: Vector3
var _pocket := 0.165


func _init() -> void:
	name = "Bow"
	var bow := ModelShelf.take(FILE, &"Bow")
	add_child(bow)
	var extras: Dictionary = bow.get_meta("extras", {})
	_tip = Vector3(extras.tip[0], extras.tip[1], extras.tip[2])
	_pocket = extras.pocket
	_limbs = [bow.get_node("LimbUp"), bow.get_node("LimbDown")]
	arrow = ModelShelf.take(FILE, &"Arrow")
	add_child(arrow)
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0024
	mesh.bottom_radius = 0.0024
	mesh.height = 1.0
	mesh.radial_segments = 6
	mesh.rings = 0
	for i in 2:
		var c := MeshInstance3D.new()
		c.mesh = mesh
		c.material_override = Palette.mat(STRING)
		add_child(c)
		_cords.append(c)
	twang = 1.0
	set_draw(0.0)


## Wo die Sehne bei diesem Zug den Pfeil hält.
static func nock_at(pull: float) -> Vector3:
	return Vector3(0.0, NOCK_Y, 0.19 + PULL * pull)


## Lage des aufgelegten Pfeils (Ursprung im Saugnapf, Schaft nach +Z).
static func nocked(pull: float) -> Transform3D:
	var nock := nock_at(pull)
	var back := (nock - REST).normalized()
	return Transform3D(Basis.looking_at(-back, Vector3.UP), nock - back * LONG)


func set_draw(pull: float) -> void:
	draw = pull
	var nock := nock_at(pull)
	if pull <= 0.0 and twang < 0.5:
		nock.z += sin(twang * 90.0) * 0.035 * exp(-twang * 11.0)
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		var bend := limb_angle(nock, s)
		_limbs[i].rotation.x = bend * s
		var at := tip_at(bend, s)
		_string(_cords[i], at, nock, fine)


## Spitze des oberen (s = 1) oder unteren Wurfarms bei dieser Biegung.
func tip_at(bend: float, s: float) -> Vector3:
	return Vector3(0.0, s * _pocket, 0.0) + Basis(Vector3.RIGHT, bend * s) * Vector3(0.0, s * (_tip.y - _pocket), _tip.z)


## Länge der Sehne von der Spitze bis zum Pfeil; der liegt etwas über der Mitte.
func cord(s: float) -> float:
	return _tip.y - s * NOCK_Y


## Biegung, bei der die Sehne genau bis zu diesem Punkt reicht.
func limb_angle(nock: Vector3, s: float) -> float:
	var low := -0.15
	var high := 1.3
	for i in 18:
		var mid := (low + high) * 0.5
		if tip_at(mid, s).distance_to(nock) > cord(s):
			low = mid
		else:
			high = mid
	return (low + high) * 0.5


static func _string(c: MeshInstance3D, a: Vector3, b: Vector3, wide: float) -> void:
	var way := b - a
	var up := way.normalized()
	var x := up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	c.transform = Transform3D(Basis(x * wide, way, x.cross(up) * wide), (a + b) * 0.5)


func _process(dt: float) -> void:
	if twang < 0.5:
		twang += dt
		set_draw(draw)


# --- Hände --------------------------------------------------------------------------------------

## Linke Hand am Griff, wenn der Bogen bei at steht (at mit Maßstab).
static func left_hand(at: Transform3D) -> Transform3D:
	return at * HandShape.mirrored(Grips.of_model(FILE, &"Bow").item).affine_inverse()


## Rechte Hand an der Kerbe des aufgelegten Pfeils.
static func right_hand(at: Transform3D, pull: float) -> Transform3D:
	return at * nocked(pull) * Grips.of_model(FILE, &"Arrow").item.affine_inverse()


static func size() -> float:
	return Grips.of_model(FILE, &"Bow").item.basis.get_scale().x


## Pfeil an die Hand (Koordinaten von at) oder auf die Sehne legen. on: 0 = in der Hand, 1 = auf der Sehne.
func hold_arrow(hand: Transform3D, on: float, shown: bool) -> void:
	arrow.visible = shown
	if not shown:
		return
	var there := transform.affine_inverse() * hand * Grips.of_model(FILE, &"Arrow").item
	arrow.transform = there.interpolate_with(nocked(draw), on) if on < 1.0 else nocked(draw)
