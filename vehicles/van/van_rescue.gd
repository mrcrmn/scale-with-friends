class_name VanRescue
extends RefCounted
## Van befreien: merkt, wenn er festhängt, und sucht den nächsten freien Platz auf einer Straße.
## Ohne Nodes; ob ein Platz frei ist, sagt der Aufrufer.

const STUCK_S := 2.0          ## so lange muss es klemmen, bevor der Hinweis kommt
const CRAWL := 0.6            ## m/s: langsamer gilt als stehend
const TILT := 0.85            ## Hochachse · oben: darunter liegt er schief (gut 30°)
const LIFT := 0.3             ## m über der Fahrbahn absetzen, dann federt er ein
const MIN_WIDTH := 5.0        ## m: schmalere Wege sind nichts für den Van
const END_GAP := 7.0          ## m Abstand zum Straßenende
const LEVEL := 2.5            ## ein Meter Höhe zählt wie so viele Meter zur Seite
const TRIES: Array[float] = [0.0, 8.0, -8.0, 16.0, -16.0, 24.0, -24.0, 34.0, -34.0, 46.0, -46.0, 60.0, -60.0]

var stuck := false
var _t := 0.0


## Jeden Physikschritt: gas und brake 0–1, grounded = Räder am Boden, up_y = Hochachse · oben.
func step(dt: float, pace: float, up_y: float, grounded: int, gas: float, brake: float) -> bool:
	var jammed := up_y < TILT or grounded < 3 or (gas > 0.5 and brake < 0.2)
	if pace > CRAWL * (3.0 if stuck else 1.0) or not (jammed or stuck):
		_t = 0.0
		stuck = false
	elif jammed:
		_t += dt
		stuck = stuck or _t >= STUCK_S
	return stuck


func reset() -> void:
	_t = 0.0
	stuck = false


## Nächster freier Platz auf der rechten Spur, Blickrichtung wie bisher. free(Transform3D) -> bool.
## Ist nirgends frei, der nächste Platz überhaupt; ohne Straße die alte Stelle.
static func spot(net: RoadNetwork, from: Transform3D, free: Callable) -> Transform3D:
	var at := _nearest(net, from.origin)
	if at.road < 0:
		return from
	var ri: int = at.road
	var length: float = net.roads[ri].length
	var gap := minf(END_GAP, length * 0.5)
	var ahead := Vector2(-from.basis.z.x, -from.basis.z.z)
	var side := 1.0 if ahead.dot(net.direction_at(ri, at.s)) >= 0.0 else -1.0
	var first := _pose(net, ri, clampf(at.s, gap, length - gap), side)
	for shift in TRIES:
		var s: float = at.s + shift
		if shift != 0.0 and (s < gap or s > length - gap):
			continue
		var xf := _pose(net, ri, clampf(s, gap, length - gap), side)
		if free.call(xf):
			return xf
	return first


## Nächste Straße im Raum: Die Höhe zählt mit, damit er unter der Brücke nicht oben landet.
static func _nearest(net: RoadNetwork, p: Vector3) -> Dictionary:
	var best := {"road": -1, "s": 0.0}
	var least := INF
	for ri in net.roads.size():
		if float(net.roads[ri].width) < MIN_WIDTH:
			continue
		var hit := net.nearest_on(ri, Vector2(p.x, p.z))
		var far := Vector2(hit.dist, (net.height_on(ri, hit.s) - p.y) * LEVEL).length()
		if far < least:
			least = far
			best = {"road": ri, "s": hit.s}
	return best


## Lage auf der rechten Spur; side = 1 mit, -1 gegen die Zählrichtung der Straße.
static func _pose(net: RoadNetwork, ri: int, s: float, side: float) -> Transform3D:
	var d := net.direction_at(ri, s) * side
	var mid := net.point_at(ri, s)
	var p := mid + Vector2(-d.y, d.x) * float(net.roads[ri].half) * 0.48
	var rise := (net.height_on(ri, s + 2.0 * side) - net.height_on(ri, s - 2.0 * side)) / 4.0
	return Transform3D(Basis.looking_at(Vector3(d.x, rise, d.y).normalized(), Vector3.UP),
		Vector3(p.x, net.height_on(ri, s) + LIFT, p.y))
