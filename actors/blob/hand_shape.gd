class_name HandShape
extends RefCounted
## Bau der Blob-Hand für die Rechnung: Gelenke und Dicke der drei Finger und des Daumens sowie der
## Handteller, alles als Kapseln. Kommt aus dem Skelett in blob.glb (tools/blender/build_blob.py).
## Beschrieben ist die rechte Hand im „Handmaß“: Ursprung im Handteller, Finger nach −z, Handfläche
## nach −y, Daumen nach −x. Die linke ist ihr Spiegelbild in x.

const CHAINS: Array[String] = ["Finger1", "Finger2", "Finger3", "Thumb"]   ## Zeigefinger zuerst
const THUMB := 3
const JOINTS := 3
const WRIST := Vector3(0, 0, 0.058)        ## Mitte des Schweißbands
## Hand in Ruhe am rechten Arm: Finger nach unten, Daumen nach vorn, Handfläche zum Körper
const AT_ARM := Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))
const MIRROR := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))

static var _shape: HandShape

var scale := 1.0                           ## Handmaß → Körpermaß des Blobs
var roots: PackedVector3Array              ## Ansatz je Finger
var dirs: PackedVector3Array               ## Richtung des gestreckten Fingers im Modell
var lengths: Array[PackedFloat32Array] = []
var radii: Array[PackedFloat32Array] = []
var palm: Array[Array] = []                ## Kapseln des Handtellers: [von, bis, Radius, Radius]


static func get_shape() -> HandShape:
	if _shape == null:
		var src := ModelLib.scene(BlobModel.FILE)
		_shape = HandShape.new(src.find_child("ArmR", true, false))
		src.free()
	return _shape


func _init(arm: MeshInstance3D) -> void:
	var bones := arm.get_parent() as Skeleton3D
	var extras: Dictionary = arm.get_meta("extras")
	scale = extras.hand_scale
	var hand := bones.get_bone_global_rest(bones.find_bone("Hand")).origin
	var to_hand := Transform3D(AT_ARM.scaled(Vector3.ONE * scale), hand).affine_inverse()
	for k in CHAINS.size():
		var at: Array[Vector3] = []
		for part: String in ["_1", "_2", "_3", "_Tip"]:
			at.append(to_hand * bones.get_bone_global_rest(bones.find_bone(CHAINS[k] + part)).origin)
		roots.append(at[0])
		dirs.append((at[3] - at[0]).normalized())
		var long := PackedFloat32Array()
		var thick := PackedFloat32Array()
		for j in JOINTS:
			long.append(at[j].distance_to(at[j + 1]))
			thick.append(extras.radii[k * JOINTS + j])
		lengths.append(long)
		radii.append(thick)
	var p: Array = extras.palm
	for i in range(0, p.size(), 8):
		palm.append([Vector3(p[i], p[i + 1], p[i + 2]), Vector3(p[i + 3], p[i + 4], p[i + 5]), p[i + 6], p[i + 7]])


## Gelenkpunkte eines Fingers in dieser Haltung (Ansatz, zwei Gelenke, Spitze).
func points(pose: FingerPose, k: int) -> PackedVector3Array:
	var out := PackedVector3Array([roots[k]])
	var angle := 0.0
	for j in JOINTS:
		angle += pose.angles[k][j]
		out.append(out[j] + pose.dirs[k].rotated(pose.bends[k], angle) * lengths[k][j])
	return out


## Bewegung der zwölf Glieder aus der Ruhelage des Modells in diese Haltung (Finger1_1 … Thumb_3).
func joints(pose: FingerPose) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for k in CHAINS.size():
		var turn := Basis(Quaternion(dirs[k], pose.dirs[k]))
		var rest := roots[k]
		var at := roots[k]
		var angle := 0.0
		for j in JOINTS:
			angle += pose.angles[k][j]
			var b := Basis(pose.bends[k], angle) * turn
			out.append(Transform3D(b, at - b * rest))
			rest += dirs[k] * lengths[k][j]
			at += b * dirs[k] * lengths[k][j]
	return out


## Dasselbe für die linke Hand (Spiegelbild).
static func mirrored(xf: Transform3D) -> Transform3D:
	return Transform3D(MIRROR * xf.basis * MIRROR, MIRROR * xf.origin)
