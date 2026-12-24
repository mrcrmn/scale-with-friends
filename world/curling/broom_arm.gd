class_name BroomArm
extends RefCounted
## Besen in den Händen eines Blobs: ruhend steht er rechts neben ihm, beim Wischen schrubbt er mit beiden
## Händen vor sich hin und her. Wird von BlobVisual nach den Armen gerufen; Maße im Körpermaß des Blobs.

const FILE := "curling.glb"
const LONG := 1.045                            ## Griffmitte bis Borsten (Modell, m)
const REST := [Vector3(0.50, 0.0, -0.34), Vector3(0.47, 0.80, -0.26)]     ## Borsten, Griff
const SWEEP := [Vector3(0.05, 0.0, -0.95), Vector3(0.33, 0.62, -0.36)]
const STROKE := 0.17                           ## so weit geht ein Strich vor und zurück
const RATE := 19.0                             ## rad/s
const LEAN := 0.20                             ## Vorbeugen beim Wischen (rad)
const LEFT_GRIP := "res://data/grips/Broom_links.tres"

static var _left: GripSolver.Result

var sweeping := false
var broom: MeshInstance3D
var _k := 0.0                                  ## 0 = steht, 1 = wischt
var _phase := 0.0
var _visual: BlobVisual


func _init(of: BlobVisual) -> void:
	_visual = of


func drop() -> void:
	if is_instance_valid(broom):
		broom.queue_free()
	broom = null


## Nach den Armen des Blobs: Besen hinstellen und Hände daranlegen.
func pose(dt: float) -> void:
	var model := _visual.model
	if not is_instance_valid(broom):               # neu angelegt oder mit Farbe und Hut neu gebaut
		broom = ModelShelf.take(FILE, &"Broom")
		model.pivot.add_child(broom)
		model.set_shadow_only(_visual._first_person)
	_k = move_toward(_k, 1.0 if sweeping else 0.0, dt * 5.0)
	_phase = fmod(_phase + dt * RATE, TAU)
	var k := smoothstep(0.0, 1.0, _k)
	var stroke := sin(_phase) * k
	model.pivot.transform = Transform3D(Basis(Vector3.RIGHT, -LEAN * k), Vector3.ZERO) * model.pivot.transform
	var foot := (REST[0] as Vector3).lerp(SWEEP[0], k) + Vector3(0, 0, -STROKE * stroke)
	var hand := (REST[1] as Vector3).lerp(SWEEP[1], k) + Vector3(0, 0, -STROKE * 0.35 * stroke)
	var right := Grips.of_model(FILE, &"Broom")
	var size := right.item.basis.get_scale().x * HandShape.get_shape().scale
	var up := (hand - foot).normalized()
	var x := (Vector3.RIGHT - up * up.x).normalized()
	var at := Transform3D(Basis(x, up, x.cross(up)).scaled(Vector3.ONE * size), foot + up * LONG * size)
	at = model.pivot.transform.affine_inverse() * at
	broom.transform = at
	var arm := model.arms[1]
	_reach(arm, at * right.item.affine_inverse(), 1.0, Vector3(0.8, -0.3, -0.5))
	arm.pose_fingers(right.fingers)
	if arm.item:
		arm.item.visible = false
	var left := left_grip()
	arm = model.arms[0]
	_reach(arm, at * HandShape.mirrored(left.item).affine_inverse(), k, Vector3(-0.5, -0.3, -0.8))
	arm.pose_fingers(FingerPose.relaxed().toward(left.fingers, k))


static func _reach(arm: BlobArm, to: Transform3D, k: float, out: Vector3) -> void:
	if k > 0.0:
		arm.reach_blend(arm.transform.affine_inverse() * to, k, arm.basis.inverse() * out)


static func left_grip() -> GripSolver.Result:
	if _left == null:
		var grip: GripData = load(LEFT_GRIP)
		var model := ModelShelf.take(FILE, &"Broom")
		_left = GripSolver.solve(Grips.scan(model, grip.at, GripSolver.REACH / grip.scale, Grips.STEP / grip.scale), grip, HandShape.get_shape())
		model.free()
	return _left
