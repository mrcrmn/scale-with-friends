class_name BreakRam
extends Node
## --ram <modell>: stellt den Van mit Anlauf vor das nächste Stück dieses Modells und fährt es um, zum Prüfen
## und für Bilder. Als Modell geht auch eine Art aus data/breakage/ (holz, blech, laterne …), mehrere mit
## Komma: Dann kommt alle paar Sekunden das nächste.
## Jede Änderung am Bruchstand schreibt er mit; „--ram zusehen“ macht nur das (zweiter Spieler). Mit --drive
## bestimmt man das Gas danach, sonst rollt er aus. Mit --screenshot und ohne --carcam schaut eine Kamera
## von der Seite zu.

const RUN := 24.0                ## m Anlauf
const SPEED := 13.0              ## m/s
const WATCH := &"zusehen"
const LEAD := 2.0                ## s nach dem Einsteigen geht es los
const EACH := 7.0                ## s je Ziel, wenn es mehrere sind

var world: Node
var what: StringName
var _more: PackedStringArray       ## was danach noch kommt
var _cam: Camera3D
var target: BreakPiece
var _from := Transform3D()
var _t := 0.0
var _going := false
var _seen := ""
var _slowest := 0.0
var _since := 0.0
var _frames := 0
var _speed := 0.0


func _init(w: Node, model: StringName) -> void:
	world = w
	_more = str(model).split(",", false)
	what = StringName(_more[0]) if not _more.is_empty() else &""
	_more = _more.slice(1)
	name = "Ram"


func _ready() -> void:
	world.wreck.van_struck.connect(func(point: Vector3, direction: Vector3, strength: float) -> void:
		print("RAM getroffen t=%.2f Ort=%s Richtung=%s Wucht=%.2f Tempo=%.1f" % [_t, point.snappedf(0.01), direction.snappedf(0.01), strength, world.van.linear_velocity.length()]))


## Van an den Anlauf stellen (sobald er diesem Rechner gehört).
func _aim() -> void:
	var list: Array[BreakPiece] = world.wreck.index.pieces.filter(func(p: BreakPiece) -> bool:
		return p.host == null and not p.absent and p.state == BreakPiece.State.WHOLE and (p.id == what or p.kind.id == what))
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


## Kamera schräg vor dem Ziel, neben der Bahn, wo der Blick frei ist.
func _watch() -> void:
	var fwd := -_from.basis.z
	var end := target.foot() + Vector3.UP * 0.9
	var best := Vector3.ZERO
	var far := 0.0
	for side: float in [1.0, -1.0]:
		for ahead: float in [4.5, 2.0, -3.0]:
			var eye := end + _from.basis.x * side * 6.5 + fwd * ahead + Vector3.UP * 1.3
			var ray := PhysicsRayQueryParameters3D.create(end + Vector3.UP * 0.6, eye, 1)
			var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(ray)
			var d := end.distance_to(hit.position) if hit else end.distance_to(eye) + 1.0
			if d > far:
				far = d
				best = eye
	if _cam == null:
		_cam = Camera3D.new()
		_cam.fov = 60.0
		add_child(_cam)
	_cam.look_at_from_position(best, end + fwd * 1.0)
	_cam.make_current()


## Was gerade kaputt ist, sobald sich daran etwas ändert; im Fenster dazu je halbe Sekunde Zeichenaufrufe
## und das längste Bild, damit ein Ruckler beim Aufprall auffällt.
func _process(delta: float) -> void:
	if not Args.is_headless() and _going:
		_slowest = maxf(_slowest, delta)
		_frames += 1
		_since += delta
		if _since >= 0.5:
			print("RAM Bild t=%.1f: %d Zeichenaufrufe, im Mittel %.1f ms, längstes %.1f ms" % [_t, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), _since / _frames * 1000.0, _slowest * 1000.0])
			_since = 0.0
			_frames = 0
			_slowest = 0.0
	if Engine.get_process_frames() % 15 != 0:
		return
	var out := PackedStringArray()
	for p: BreakPiece in world.wreck.index.pieces:
		if p.state != BreakPiece.State.WHOLE:
			out.append("%s%s%s" % [p.id, p.foot().snappedf(0.1), "" if p.lean == Vector2.ZERO else " schief %d Grad" % roundi(rad_to_deg(p.lean.length()))])
	out.sort()
	var now := "%d: %s" % [out.size(), "; ".join(out)]
	if now != _seen and world.wreck._sway.is_empty():
		_seen = now
		print("RAM Stand ", now)


## Was den Van hart aufhält, beim Namen nennen: Das hätte brechen sollen, oder es hält zu Recht.
func _tell_stop(van: Van) -> void:
	var speed := van.linear_velocity.length()
	if _going and _speed - speed > 3.0:
		var q := PhysicsShapeQueryParameters3D.new()
		var box := BoxShape3D.new()
		box.size = BreakSync.HALF * 2.0 + Vector3(0.6, 0.0, 0.6)
		q.shape = box
		q.transform = van.global_transform.translated_local(Vector3.UP * 1.1)
		q.exclude = [van.get_rid()]
		for hit in world.get_world_3d().direct_space_state.intersect_shape(q, 8):
			print("RAM hält auf (%.1f auf %.1f): %s, Form %d" % [_speed, speed, world.get_path_to(hit.collider), hit.shape])
	_speed = speed


func _physics_process(dt: float) -> void:
	var van: Van = world.van
	if what == WATCH or not van or not van.simulating or world.local_blob == null or world.local_blob.vehicle != van:
		return
	if target == null:
		_aim()
		if target == null:
			print("RAM kein freies Stück: ", what)
			set_physics_process(false)
			return
		van.place(_from)
		if Args.screenshot_path != "" and not Args.car_cam:
			_watch()
		print("RAM Ziel %s (%s) bei %s" % [target.id, target.kind.id, target.foot().snappedf(0.1)])
	_t += dt
	_tell_stop(van)
	if _t > EACH and not _more.is_empty():
		what = StringName(_more[0])
		_more = _more.slice(1)
		target = null
		_going = false
		_t = LEAD - 0.5
		van.linear_velocity = Vector3.ZERO
		return
	if not _going and _t > LEAD:
		_going = true
		van.linear_velocity = -van.global_basis.z * SPEED
	if _going:
		van.auto_input = {"throttle": Args.drive, "steer": 0.0} if Args.drive > 0.0 else {"throttle": 0.0, "steer": 0.0, "brake": 0.25 if _t > LEAD + 2.6 and van.speed > 1.0 else 0.0}
