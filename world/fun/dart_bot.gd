class_name DartBot
extends Node
## Wirft ohne Maus: lenkt den Blick des eigenen Blobs auf die Scheibe und drückt dabei LMB und RMB, also
## auf demselben Weg wie ein Spieler. Für --bar darts (Bilder) und den Netzwerktest --bartest.

const STEADY_S := 0.55             ## so lange zielt er mit angehaltenem Atem, bevor er ausholt
const LATE_S := 2.2                ## länger wartet er nicht auf den ruhigen Moment

signal thrown

var world: Node
var skill := 1.0                   ## 0 zielt grob, 1 trifft genau
var goal := Vector2.INF            ## fester Zielpunkt, INF = der günstigste zum Stand
var on := true                     ## wirft, sobald er dran ist
var hold := false                  ## zielt nur und lässt nicht los (Bilder)

var _t := 0.0
var _miss := Vector2.ZERO
var _count := 0


func _init(w: Node) -> void:
	world = w
	name = "DartBot"
	process_priority = -1              # vor der Kamera des Blobs


func hand() -> DartHand:
	return world.darts.hand


## Hinter die Linie stellen, side Meter neben die Mitte.
func go(side := 0.0, behind := 0.3) -> void:
	var blob: Blob = world.local_blob
	blob.bot = true
	blob.global_position = world.darts.corner.board.global_transform * Vector3(side, Bar.FLOOR_Y + 0.02 - Bar.DARTS.origin.y, DartLane.LINE + behind)
	blob.velocity = Vector3.ZERO
	blob.reset_physics_interpolation()
	if hand():
		hand().bot = {"use": false, "aim": false}


func _process(delta: float) -> void:
	var h := hand()
	if h == null or world.local_blob == null:
		return
	if h.bot.is_empty():
		h.bot = {"use": false, "aim": false}
	var to := goal if goal.is_finite() else DartBoard.advice(world.darts.shown.state.score(world.darts.me()))
	_look(to + _miss - h.aim.offset)
	if not on or not h.aiming():
		_t = 0.0
		h.bot.use = false
		h.bot.aim = false
		return
	_t += delta
	h.bot.aim = true
	var calm := h.point().distance_to(to + _miss) < 0.012
	if h.bot.use:
		if not hold and h.aim.pull >= 1.0 and (calm or _t > LATE_S):
			h.bot.use = false
			h.bot.aim = false
			_t = -0.3
			_count += 1
			_miss = Vector2.from_angle(_count * 2.4) * lerpf(0.11, 0.0, skill)
			thrown.emit()
	elif _t > STEADY_S:
		h.bot.use = true


func _look(at: Vector2) -> void:
	var blob: Blob = world.local_blob
	var d: Vector3 = world.darts.corner.to_world(at) - (blob.get_global_transform_interpolated().origin + Vector3.UP * Blob.EYE_HEIGHT)
	blob.look_yaw = atan2(-d.x, -d.z)
	blob.look_pitch = atan2(d.y, Vector2(d.x, d.z).length())
