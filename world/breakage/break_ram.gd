class_name BreakRam
extends Node
## --ram <modell>: stellt den Van mit Anlauf vor das nächste Stück dieses Modells und fährt es um, zum Prüfen
## und für Bilder. Als Modell geht auch eine Art aus data/breakage/ (holz, blech, laterne …). Mit --drive
## bestimmt man das Gas danach, sonst rollt er aus.

const RUN := 24.0                ## m Anlauf
const SPEED := 13.0              ## m/s
const LEAD := 2.0                ## s nach dem Einsteigen geht es los

var world: Node
var what: StringName
var target: BreakPiece
var _from := Transform3D()
var _t := 0.0
var _going := false


func _init(w: Node, model: StringName) -> void:
	world = w
	what = model
	name = "Ram"


func _ready() -> void:
	world.wreck.van_struck.connect(func(point: Vector3, direction: Vector3, strength: float) -> void:
		print("RAM getroffen t=%.2f Ort=%s Richtung=%s Wucht=%.2f Tempo=%.1f" % [_t, point.snappedf(0.01), direction.snappedf(0.01), strength, world.van.linear_velocity.length()]))


## Van an den Anlauf stellen (sobald er diesem Rechner gehört).
func _aim() -> void:
	var list: Array[BreakPiece] = world.wreck.index.pieces.filter(func(p: BreakPiece) -> bool:
		return p.host == null and p.state == BreakPiece.State.WHOLE and (p.id == what or p.kind.id == what))
	var home: Vector3 = world.van.global_position
	list.sort_custom(func(a: BreakPiece, b: BreakPiece) -> bool: return a.foot().distance_squared_to(home) < b.foot().distance_squared_to(home))
	for p: BreakPiece in list.slice(0, 40):
		for i in 16:
			var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0)
			if _is_free(p, dir):
				target = p
				var at := p.frame * p.low_box().get_center() - dir * RUN
				at.y = world.valley.height(at.x, at.z) + 0.45
				_from = Transform3D(Basis.looking_at(dir), at)
				return


## Freie, ebene Bahn bis kurz vor das Stück?
func _is_free(p: BreakPiece, dir: Vector3) -> bool:
	var end := p.frame * p.low_box().get_center()
	var low := INF
	var high := -INF
	for d in range(0, int(RUN) + 12, 2):
		var at := end - dir * (RUN - d)
		var y: float = world.valley.height(at.x, at.z)
		low = minf(low, y)
		high = maxf(high, y)
	if high - low > 1.2:
		return false
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	var length := RUN + 2.0 - p.low_box().size.length() * 0.5
	box.size = Vector3(2.4, 1.0, length)
	q.shape = box
	q.collision_mask = 1 | 8
	q.exclude = [world.van.get_rid()]
	var mid := end - dir * (RUN + 3.0 - length * 0.5)
	mid.y = high + 1.1
	q.transform = Transform3D(Basis.looking_at(dir), mid)
	return space.intersect_shape(q, 1).is_empty()


func _physics_process(dt: float) -> void:
	var van: Van = world.van
	if not van or not van.simulating or world.local_blob == null or world.local_blob.vehicle != van:
		return
	if target == null:
		_aim()
		if target == null:
			print("RAM kein freies Stück: ", what)
			set_physics_process(false)
			return
		van.place(_from)
		print("RAM Ziel %s (%s) bei %s" % [target.id, target.kind.id, target.foot().snappedf(0.1)])
	_t += dt
	if not _going and _t > LEAD:
		_going = true
		van.linear_velocity = -van.global_basis.z * SPEED
	if _going:
		van.auto_input = {"throttle": Args.drive, "steer": 0.0} if Args.drive > 0.0 else {"throttle": 0.0, "steer": 0.0, "brake": 0.25 if _t > LEAD + 2.6 and van.speed > 1.0 else 0.0}
