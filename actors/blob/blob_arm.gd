class_name BlobArm
extends Node3D
## Ein Arm mit Hand (Teil „ArmL“/„ArmR“ aus blob.glb), Ursprung an der Schulter. Derselbe Arm sitzt
## am Körper der Blobs und in der Ich-Ansicht. Ohne weiteres Zutun hängt er gestreckt herab, dann
## reicht es, den ganzen Knoten zu drehen. reach() setzt die Hand an eine beliebige Stelle: Der Arm
## biegt sich dorthin wie eine Nudel und dehnt sich, wenn er zu kurz ist.

const UPPER := 0
const ELBOW := 1
const WRIST := 2
const NODES: Array[String] = ["Upper", "Elbow", "Wrist"]
const THIN := 0.82                     ## dünner wird ein gedehnter Arm nicht
## So viel Platz lassen Ellbogen, Handgelenk und Hand zum Körper (Radius in m). Der Oberarm darf in
## ihn hineinragen, er ist dort angewachsen.
const ROOM: Array[float] = [0.026, 0.056, 0.044]
const ROOM_BENT := 0.058               ## dasselbe für die Mitte des gebeugten Arms
const STILL := 0.0004                  ## kleinere Bewegungen der Hand (m) lassen die Knochen in Ruhe

var side := 1.0                        ## 1 rechts, -1 links
var mesh: MeshInstance3D
var hand := Transform3D()              ## Hand in Koordinaten dieses Knotens, im Handmaß
var hand_rest := Transform3D()         ## dieselbe bei hängendem Arm
var holder := Node3D.new()             ## sitzt in der Hand, trägt den Gegenstand
var item: Node3D                       ## was er gerade hält, sonst null
var grown := false                     ## am Körper angewachsen: weicht seinem Umriss aus
var _spots: Array[Vector4] = []        ## Stellen, die frei bleiben sollen, w = Radius
var _bones: Skeleton3D
var _ids: Array[int] = []              ## Upper, Elbow, Wrist, Hand, dann zwölf Glieder
var _rest: Array[Transform3D] = []
var _down: Vector3                     ## Richtung des hängenden Arms
var _long := 1.0
var _pose: FingerPose
var _parts: Array[Transform3D] = []    ## Knochen der Glieder in dieser Haltung, von der Hand aus
var _out := Vector3.ZERO               ## Richtung, in der der Arm die Schulter verlässt
var _straight := true


## rig: Skelett mit dem Netz, aus der Modelldatei gelöst.
func _init(rig: Skeleton3D, right: bool) -> void:
	side = 1.0 if right else -1.0
	_bones = rig
	add_child(rig)
	add_child(holder)
	mesh = ModelLib.meshes(rig)[0]
	var names := NODES + (["Hand"] as Array[String])
	for chain in HandShape.CHAINS:
		for j in HandShape.JOINTS:
			names.append("%s_%d" % [chain, j + 1])
	for n in names:
		_ids.append(rig.find_bone(n))
		_rest.append(rig.get_bone_global_rest(_ids.back()))
	_down = _rest[UPPER].basis.y.normalized()
	_long = _rest[UPPER].origin.distance_to(_rest[WRIST].origin)
	var turn := HandShape.AT_ARM if right else HandShape.MIRROR * HandShape.AT_ARM * HandShape.MIRROR
	hand_rest = Transform3D(turn.scaled(Vector3.ONE * HandShape.get_shape().scale), _rest[3].origin)
	hand = hand_rest
	holder.transform = hand
	for i in ROOM.size():
		var at := _rest[ELBOW + i].origin
		_spots.append(Vector4(at.x, at.y, at.z, ROOM[i]))
	pose_fingers(FingerPose.relaxed())


## Posen von vor dem Eintritt in den Szenenbaum kommen nicht auf der Grafikkarte an.
func _ready() -> void:
	if not _straight:
		_bend(_out)
	_set_fingers()


## Alle zwölf Glieder in diese Haltung bringen (für die rechte Hand beschrieben).
func pose_fingers(pose: FingerPose) -> void:
	if pose == _pose:
		return
	_pose = pose
	_parts.clear()
	var back := hand_rest.affine_inverse()
	var moves := HandShape.get_shape().joints(pose)
	for i in moves.size():
		_parts.append((moves[i] if side > 0.0 else HandShape.mirrored(moves[i])) * back * _rest[4 + i])
	_set_fingers()


func fingers() -> FingerPose:
	return _pose


## Gegenstand in die Hand geben (null = leer). at: seine Lage in der Hand (GripSolver.Result.item).
func hold(visual: Node3D, at := Transform3D()) -> void:
	if item and is_instance_valid(item):
		item.queue_free()
	item = visual
	if visual:
		holder.add_child(visual)
		visual.transform = at


## Den ganzen Arm an der Schulter drehen. Am Körper bleibt er dabei an dessen Seite liegen, statt
## darin zu verschwinden. Vorher die Schulter setzen (position).
func swing(turn: Vector3) -> void:
	lay(Basis.from_euler(turn))


## Dasselbe mit fertiger Drehung. In einem Zug gesetzt: Jede Änderung wandert durch alle Teile.
func lay(turn: Basis) -> void:
	basis = BlobOutline.clear(position, turn, _spots, side) if grown else turn


## Gestreckten Arm auf eine Stelle zeigen lassen (Koordinaten des Körpers).
func point(to: Vector3) -> void:
	lay(Basis(Quaternion(Vector3.DOWN, (to - position).normalized())))


## Hand nach to bringen (Koordinaten dieses Knotens, Handmaß). out: Richtung, in der der Arm die
## Schulter verlässt (Null = wie hängend).
func reach(to: Transform3D, out := Vector3.ZERO) -> void:
	if not _straight and _same(to, hand):
		return
	_straight = false
	hand = to
	_out = out.normalized() if out != Vector3.ZERO else _down
	_bend(_out)
	_set_fingers()
	holder.transform = hand


static func _same(a: Transform3D, b: Transform3D) -> bool:
	return a.origin.distance_squared_to(b.origin) < STILL * STILL and a.basis.x.distance_squared_to(b.basis.x) < 1e-5 \
			and a.basis.y.distance_squared_to(b.basis.y) < 1e-5 and a.basis.z.distance_squared_to(b.basis.z) < 1e-5


## Hand auf dem Weg vom hängenden Arm (t = 0) nach to (t = 1).
func reach_blend(to: Transform3D, t: float, out := Vector3.ZERO) -> void:
	if t <= 0.001:
		relax()
		return
	var way := to if t >= 1.0 else hand_rest.interpolate_with(to, t)
	reach(way, _down.lerp(out.normalized(), t) if out != Vector3.ZERO else out)


## Arm wieder gestreckt hängen lassen.
func relax() -> void:
	if _straight:
		return
	_straight = true
	hand = hand_rest
	for i in 3:
		_bones.set_bone_pose(_ids[i], _rest[i])
	_set_fingers()
	holder.transform = hand


## Nudel von der Schulter zum Handgelenk: drei Stützpunkte auf einer weichen Kurve.
func _bend(out: Vector3) -> void:
	var from := _rest[UPPER].origin
	var wrist := hand * HandShape.WRIST
	var into := -hand.basis.z.normalized()               # Richtung der Hand
	var pull := maxf(from.distance_to(wrist), _long * 0.6) * 0.42
	var a := from + out * pull
	var b := wrist - into * pull
	var mid := (from + (a + b) * 3.0 + wrist) / 8.0
	if grown:                                            # Ellbogen um den Körper herum statt hindurch
		mid = transform.affine_inverse() * BlobOutline.push(transform * mid, ROOM_BENT, side)
	var along := (wrist + b - a - from) * 0.75
	var stretch := clampf(along.length() / _long, 0.55, 6.0)
	var turned := hand.basis.orthonormalized() * hand_rest.basis.orthonormalized().inverse()
	var first := Basis(Quaternion(_down, out))
	var last := _aim(turned, into.lerp((wrist - mid).normalized(), 0.4).normalized())
	var middle := _aim(Basis(first.get_rotation_quaternion().slerp(last.get_rotation_quaternion(), 0.5)), along.normalized())
	_node(UPPER, first, from, 1.0, 1.0)            # die Schulterkugel bleibt rund
	_node(ELBOW, middle, mid, stretch, clampf(1.0 / sqrt(stretch), THIN, 1.12))
	_node(WRIST, last, wrist, 1.0, 1.0)


## Drehung turn so nachführen, dass der Arm in Richtung to zeigt.
func _aim(turn: Basis, to: Vector3) -> Basis:
	return Basis(Quaternion((turn * _down).normalized(), to)) * turn


func _node(i: int, turn: Basis, at: Vector3, long: float, thick: float) -> void:
	var b := turn * _rest[i].basis
	_bones.set_bone_pose(_ids[i], Transform3D(Basis(b.x * thick, b.y * long, b.z * thick), at))


func _set_fingers() -> void:
	_bones.set_bone_pose(_ids[3], hand * hand_rest.affine_inverse() * _rest[3])
	for i in _parts.size():
		_bones.set_bone_pose(_ids[4 + i], hand * _parts[i])
