class_name BoatTrouble
extends RefCounted
## Boot befreien, ohne Nodes: merkt, wenn es aufgelaufen, gekentert oder eingeklemmt ist, und sucht das nächste
## freie Stück Wasser. Ob dort etwas im Weg ist, sagt der Aufrufer.

const STUCK_S := 2.5             ## so lange muss es klemmen, bevor der Hinweis kommt
const CRAWL := 0.35              ## m/s: langsamer gilt als festgefahren
const TILT := 0.45               ## Hochachse · oben: darunter liegt es auf der Seite
const ROOM := 0.35               ## m Wasser unter dem Kiel, das der neue Platz haben muss
const RINGS := 26                ## so viele Kreise um das Boot werden abgesucht …
const STEP := 3.0                ## … in diesem Abstand (m)

var stuck := false
var over := false                ## gekentert
var _t := 0.0
var _over_t := 0.0


## Jeden Physikschritt: pace m/s, up_y = Hochachse · oben, aground = Kiel am Grund, gas 0–1.
func step(dt: float, pace: float, up_y: float, aground: bool, gas: float) -> bool:
	_over_t = _over_t + dt if up_y < TILT else 0.0
	over = _over_t > 0.7
	var jammed := up_y < TILT or absf(gas) > 0.4 or (aground and pace < 0.1)
	if pace > CRAWL * (4.0 if stuck else 1.0) and up_y > TILT or not (jammed or stuck):
		_t = 0.0
		stuck = false
	elif jammed:
		_t += dt
		stuck = stuck or _t >= STUCK_S
	return stuck


func reset() -> void:
	_t = 0.0
	_over_t = 0.0
	stuck = false
	over = false


## Nächster Platz mit genug Wasser, Bug zum tieferen Wasser. depth(x, z) -> m Wasser, free(Transform3D) -> bool.
static func spot(from: Transform3D, need: float, length: float, depth: Callable, free: Callable) -> Transform3D:
	var level := from.origin
	for ring in RINGS:
		var n := 1 if ring == 0 else mini(8 + ring * 2, 28)
		for k in n:
			var a := TAU * k / n + ring * 0.6
			var p := Vector3(from.origin.x + cos(a) * ring * STEP, 0.0, from.origin.z + sin(a) * ring * STEP)
			var yaw := _to_deep(p, length, need + ROOM, depth)
			if is_nan(yaw):
				continue
			var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, ValleyLayout.WATER_LEVEL + 0.1, p.z))
			if free.call(xf):
				return xf
	level.y = maxf(level.y, ValleyLayout.WATER_LEVEL + 0.3)
	return Transform3D(Basis(Vector3.UP, from.basis.get_euler().y), level)


## Blickrichtung zum tiefsten Wasser ringsum; NAN, wenn es an diesem Platz nicht reicht.
static func _to_deep(p: Vector3, length: float, need: float, depth: Callable) -> float:
	if depth.call(p.x, p.z) < need:
		return NAN
	var best := -INF
	var yaw := 0.0
	for k in 8:
		var a := TAU * k / 8.0
		var ahead := Vector3(-sin(a), 0, -cos(a))
		var near: float = depth.call(p.x + ahead.x * length * 0.6, p.z + ahead.z * length * 0.6)
		if near < need:
			return NAN
		var far: float = near + float(depth.call(p.x + ahead.x * length * 3.0, p.z + ahead.z * length * 3.0))
		if far > best:
			best = far
			yaw = a
	return yaw
