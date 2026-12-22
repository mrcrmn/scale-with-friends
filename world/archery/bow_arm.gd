class_name BowArm
extends RefCounted
## Bogen in den Händen eines Blobs, von außen gesehen: seitlich in den Schuss gestellt, links der Bogen,
## rechts die Sehne vor der Wange. Wird von BlobVisual nach den Armen gerufen; die Maße gelten im
## Körper des Blobs (ohne BlobVisual.SIZE).

const TURN := 0.95                             ## so weit dreht er sich beim Zielen zur Seite (rad)
const LOW := [Vector3(-0.30, 0.50, -0.50), Vector3(-0.5, 0.35, -0.5)]
const ANCHOR := Vector3(0.30, 0.80, -0.42)     ## hier landet die Sehne beim Spannen: neben dem Gesicht, der Arm geht außen herum
const FETCH := Vector3(0.46, 0.34, 0.02)
const WRIST := -0.75                           ## Hand um den Griff gedreht, damit der Unterarm zur Schulter zeigt
const RAISE := 6.0

var rig: BowRig
var draw := 0.0                                ## Zug, den er zeigen soll
var nocked := true
var _shown := 0.0
var _up := 0.0
var _on := 1.0
var _visual: BlobVisual


func _init(of: BlobVisual) -> void:
	_visual = of


func drop() -> void:
	if is_instance_valid(rig):
		rig.queue_free()
	rig = null


## Der Schuss ist raus.
func loose() -> void:
	draw = 0.0
	_shown = 0.0
	_on = 0.0
	if is_instance_valid(rig):
		rig.twang = 0.0


func pose(dt: float) -> void:
	var model := _visual.model
	if not is_instance_valid(rig):
		rig = BowRig.new()                     # neu angelegt oder mit Farbe und Hut neu gebaut
		model.pivot.add_child(rig)
		model.set_shadow_only(_visual._first_person)
	_shown = lerpf(_shown, draw, 1.0 - exp(-dt * 16.0))
	_up = move_toward(_up, 1.0 if draw > 0.0 else 0.0, dt * RAISE * (1.0 if draw > 0.0 else 0.4))
	_on = move_toward(_on, 1.0 if nocked else 0.0, dt * (3.5 if nocked else 9.0))
	var up := smoothstep(0.0, 1.0, _up)
	var turn := TURN * up
	model.pivot.basis = Basis(Vector3.UP, -turn) * model.pivot.basis
	var at := place(up, turn, _visual.look_pitch, _shown)
	rig.transform = at
	rig.set_draw(_shown)
	_reach(model.arms[0], BowRig.left_hand(at * Transform3D(Basis(Vector3.UP, WRIST * up), Vector3.ZERO)), Vector3(-0.8, 0.0, -0.6))
	model.arms[0].pose_fingers(Grips.of_model(BowRig.FILE, &"Bow").fingers)
	var fetch := Transform3D(Basis.from_euler(Vector3(-0.6, 0.0, -0.5)).scaled(Vector3.ONE * HandShape.get_shape().scale), FETCH)
	var on := smoothstep(0.0, 1.0, _on)
	var right := fetch.interpolate_with(BowRig.right_hand(at, _shown), on)
	_reach(model.arms[1], right, Vector3(0.9, 0.1, -0.3))
	model.arms[1].pose_fingers(FingerPose.relaxed().toward(Grips.of_model(BowRig.FILE, &"Arrow").fingers, 1.0 if nocked else on))
	rig.hold_arrow(right, smoothstep(0.6, 1.0, _on), nocked)
	if model.arms[1].item:
		model.arms[1].item.visible = false


## Lage des Bogens im Körper.
static func place(up: float, turn: float, pitch: float, pull: float) -> Transform3D:
	var size := BowRig.size() * HandShape.get_shape().scale
	var turned := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, clampf(pitch, -0.6, 0.8)) * Basis(Vector3.BACK, -0.1)
	var high := Transform3D(turned.scaled(Vector3.ONE * size), Vector3.ZERO)
	high.origin = ANCHOR - high.basis * BowRig.nock_at(1.0)
	high.origin += turned * Vector3(0, 0, 0.10) * (1.0 - pull)
	var low := Transform3D(Basis.from_euler(LOW[1]).scaled(Vector3.ONE * size), LOW[0])
	return low.interpolate_with(high, up)


static func _reach(arm: BlobArm, to: Transform3D, out: Vector3) -> void:
	arm.reach(arm.transform.affine_inverse() * to, arm.basis.inverse() * out)


func muzzle() -> Vector3:
	return rig.arrow.global_position if is_instance_valid(rig) else _visual.global_position + Vector3.UP
