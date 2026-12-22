class_name BoardArm
extends RefCounted
## Malarm eines Blobs, wie ihn die anderen sehen: Beim Malen und Wischen streckt sich die rechte Hand
## mit Stift oder Schwamm bis zum Strich. Den Gegenstand hält sie ohnehin (BlobVisual.hold_item).
## Hängt sich nach _pose_arms() in BlobVisual ein.

const FOLLOW := 16.0               ## 1/s; wie schnell die Hand dem Strich folgt
const FOLLOW_SWEEP := 40.0         ## dasselbe beim Alles-Wischen
const HOLD_S := 0.45               ## so lange nach dem letzten Punkt bleibt sie am Board
const FOREARM := 0.61              ## Neigung des Unterarms wie in der Ich-Ansicht (BoardHand)
const OUT := Vector3(0.75, -0.55, -0.35)   ## so verlässt der Arm die Schulter, wenn er etwas hält

var _visual: BlobVisual
var _board: Whiteboard
var _goal := Vector2.ZERO
var _at := Vector2.ZERO
var _left := 0.0                   ## s, bis der Arm wieder sinkt
var _sweeps := false
var _amount := 0.0                 ## 0 Ruhe, 1 am Board


func _init(v: BlobVisual) -> void:
	_visual = v


## Hier malt oder wischt der Blob gerade; bis lift_off() bleibt die Hand am Board.
func aim(b: Whiteboard, at: Vector2) -> void:
	if _left <= 0.0 and _amount < 0.1 or _board != b:
		_at = at
	_board = b
	_goal = at
	_left = INF


## Strich zu Ende: Kommt nicht gleich der nächste, sinkt der Arm.
func lift_off() -> void:
	_left = minf(_left, HOLD_S)


## Alles wischen: Die Hand fährt mit dem Schwamm des Boards mit.
func sweep(b: Whiteboard) -> void:
	aim(b, Vector2(BoardLog.SIZE) * 0.5)
	lift_off()
	_sweeps = true


func pose(delta: float) -> void:
	var it := _visual.held()
	var tool := it.data as BoardToolData if it else null
	if tool == null or not is_instance_valid(_board):
		_left = 0.0
		_amount = 0.0
		return
	_sweeps = _sweeps and _board.sweeping()
	if _sweeps:
		_goal = _board.sweep_at()
		_left = HOLD_S
	_left = maxf(0.0, _left - delta)
	_amount = move_toward(_amount, 1.0 if _left > 0.0 else 0.0, delta / 0.16)
	_at = _at.lerp(_goal, 1.0 - exp(-(FOLLOW_SWEEP if _sweeps else FOLLOW) * delta))
	if _amount > 0.0:
		_stretch(tool, smoothstep(0.0, 1.0, _amount))
	if not tool.is_wipe():
		BoardToolData.place_cap(_visual.model.arms[1].item, 1.0 if _amount > 0.4 else 0.0)


## Hand so weit hinausschieben, dass die Spitze den Punkt berührt. Alles in Koordinaten des Körpers.
func _stretch(tool: BoardToolData, k: float) -> void:
	var arm := _visual.model.arms[1]
	var into := _visual.model.pivot.global_transform.affine_inverse()
	var tip := into * _board.to_world(_at)
	var normal := (into.basis * _board.global_basis.z).normalized()
	var forearm := (arm.position - tip).slide(normal).normalized() * FOREARM
	var held := _visual.held_pose()
	var turn := tool.hand_basis(held, normal, forearm).scaled(Vector3.ONE * HandShape.get_shape().scale)
	var goal := Transform3D(turn, tip - turn * (held * tool.contact()))
	var way := (arm.transform * arm.hand).interpolate_with(goal, k)
	arm.reach(arm.transform.affine_inverse() * way, arm.basis.inverse() * OUT.lerp((tip - arm.position).normalized(), 0.5 * k))
