class_name PoolArms
extends Node
## Hände am Queue: Wer gerade zielt, greift ihn hinten mit rechts, die linke Hand liegt als Brücke auf
## dem Tuch. Gilt für den eigenen Blob, Mitspieler und die Figuren der Bots. Läuft nach BlobVisual und
## überschreibt dessen Arme für dieses Bild. Stellt auch die Figuren an den Tisch.

const GRIP_Z := Vector2(0.8, 1.27)        ## hier greift die rechte Hand, je nachdem, wo der Körper steht
const CUE_R := 0.0178                     ## Dicke des Queues an der Wicklung
const PALM := 0.0225                      ## Hautdicke unter der Handmitte (Handmaß, m)
const BRIDGE_SIDE := 0.055                ## Brückenhand liegt so weit links (Handmaß, m)
const LEAN := 0.26                        ## Vorbeugen über den Tisch (rad)
const OPEN_BACK := 0.42                   ## eigener Körper ausgeblendet: Schultern so weit weg vom Tisch (m), aus dem Bild
const OPEN_UP := 0.1                      ## und mindestens so hoch über der Bande (m)

static var _grip: GripSolver.Result       ## Queue in der rechten Hand, einmal gerechnet
static var _job := -1

var view: PoolView
var regulars := {}                        ## Bot → PoolRegular


func _init(v: PoolView) -> void:
	view = v
	name = "Hände"
	process_priority = 20


func _ready() -> void:
	if Args.is_headless():
		return
	if _grip == null and _job < 0:
		var size := BlobVisual.SIZE * HandShape.get_shape().scale
		var shape := HandShape.get_shape()
		_job = WorkerThreadPool.add_task(func() -> void: _grip = solve(shape, size))


## Griff um den runden Queue (Achse Z, Spitze nach −Z), gerechnet im Handmaß.
static func solve(shape: HandShape, hand_size: float) -> GripSolver.Result:
	var points := PackedVector3Array()
	var r := CUE_R / hand_size
	for k in 24:
		for j in 45:
			points.append(Vector3(cos(k * TAU / 24.0) * r, sin(k * TAU / 24.0) * r, (j - 22) * 0.0045))
	var grip := GripData.new()
	grip.thumb = Vector3.FORWARD
	grip.palm = Vector3(0.55, 0.83, 0.0)
	return GripSolver.solve(points, grip, shape)


func _exit_tree() -> void:
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1


func _process(delta: float) -> void:
	_keep_regulars(delta)
	if _job >= 0:
		if not WorkerThreadPool.is_task_completed(_job):
			return
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1
	var who := view.holder()
	if who == 0 or _grip == null:
		return
	var side := maxi(view.sync.game.side_of(who), 0)
	var visual := visual_of(who)
	if visual and visual.model and not visual.ragdoll:
		var open := who == view.sync.me() and view.player.is_on()
		pose(visual, view.global_transform * view.cues[side].transform, view.to_global(view.white()), view.lifted(side),
				view.global_position.y + PoolView.RAIL + OPEN_UP if open else -INF)


## Körper eines Spielers oder Bots, null wenn er nicht zu sehen ist.
func visual_of(who: int) -> BlobVisual:
	if PoolMatch.is_bot(who):
		return (regulars[who] as PoolRegular).visual if regulars.has(who) else null
	var blob: Blob = view.sync.world.blobs.get(who)
	return blob.visual if blob and is_instance_valid(blob) and blob.vehicle == null else null


## Beide Hände an den Queue (cue in der Welt, Spitze im Ursprung; ball: die Weiße), k = 0 hängend … 1 gegriffen.
## over: Der eigene Körper ist ausgeblendet. Die Schultern bleiben über dieser Höhe und weiter hinten, sonst
## schauten sie aus den Taschen oder endeten frei in der Luft.
static func pose(visual: BlobVisual, cue: Transform3D, ball: Vector3, k: float, over := -INF) -> void:
	if k <= 0.0:
		return
	var pivot := visual.model.pivot
	pivot.transform = Transform3D(Basis(Vector3.RIGHT, -LEAN * k), Vector3.ZERO) * pivot.transform
	var size := pivot.global_basis.get_scale().y * HandShape.get_shape().scale
	var back := cue.basis.z.normalized()
	var body := visual.global_position + Vector3.UP * 1.0
	var at := clampf((body - cue.origin).dot(back) - 0.1, GRIP_Z.x, GRIP_Z.y)
	var right := visual.model.arms[1]
	var left := visual.model.arms[0]
	if right.item:
		right.item.visible = k < 0.3
	# Rechts: Gegenstand → Hand ist gerechnet, hier andersherum
	var seat := Transform3D(cue.basis.orthonormalized(), cue.origin + back * at)
	var hold := seat * Transform3D(Basis().scaled(Vector3.ONE * size), Vector3.ZERO) * _grip.item.affine_inverse()
	_reach(visual, right, 1, hold, k, Vector3(0.75, -0.35, -0.2), over, back)
	right.pose_fingers(FingerPose.relaxed().toward(_grip.fingers, k))
	# Links: flach auf Tuch oder Bande, der Queue liegt auf der Mulde am Daumen
	_reach(visual, left, 0, _bridge(cue, back, ball, size), k, Vector3(-0.5, 0.1, -0.85), over, back)
	left.pose_fingers(FingerPose.relaxed().toward(FingerPose.flat(), k))


## Brückenhand unter dem Queue. Sie bleibt beim Ausholen und Stoßen liegen, gemessen von der Weißen aus.
static func _bridge(cue: Transform3D, back: Vector3, ball: Vector3, size: float) -> Transform3D:
	var flat := Vector3(back.x, 0.0, back.z).normalized()
	var fore := -flat
	var side := fore.cross(Vector3.UP).normalized()                  # rechts vom Queue
	var from := maxf(PoolView.BRIDGE + PoolTable.R - (cue.origin - ball).dot(back), 0.03)
	var at := cue.origin + back * from
	var fingers := fore.rotated(Vector3.UP, -0.32)
	var hand := Basis(Vector3.UP.cross(-fingers), Vector3.UP, -fingers).orthonormalized().scaled(Vector3.ONE * size)
	return Transform3D(hand, at - side * BRIDGE_SIDE * size - Vector3.UP * (PoolArms.CUE_R * 0.5 + PALM * size * 0.8))


static func _reach(visual: BlobVisual, arm: BlobArm, i: int, to: Transform3D, k: float, out: Vector3,
		over: float, back: Vector3) -> void:
	arm.position = visual._shoulder(i, BlobVisual.LOAD_TURN * k)
	if over > -INF:
		var p := arm.global_position + Vector3(back.x, 0.0, back.z).normalized() * OPEN_BACK
		arm.global_position = Vector3(p.x, maxf(p.y, over), p.z)
	arm.basis = Basis()
	arm.reach_blend(arm.global_transform.affine_inverse() * to, k, out)


# --- Figuren der Bots ----------------------------------------------------------------------------

func _keep_regulars(delta: float) -> void:
	var game := view.sync.game
	var want: Array = [] if game.match_state.phase == MatchState.Phase.LOBBY else game.match_state.players.filter(PoolMatch.is_bot)
	for id: int in regulars.keys():
		if id not in want:
			(regulars[id] as PoolRegular).go()
			regulars.erase(id)
	for id: int in want:
		if not regulars.has(id):
			var r := PoolRegular.new(view, id)
			regulars[id] = r
			view.add_child(r)
		(regulars[id] as PoolRegular).step(delta)
