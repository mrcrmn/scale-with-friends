class_name NavRoute
extends RefCounted
## Zielführung für das Navi im Van, ohne Nodes: Weg über die Straßen (RoadRoutes) als Linie, wie
## weit man auf ihr schon ist und wo man als Nächstes abbiegt. Plant neu, sobald sich das Ziel
## verschiebt oder man vom Weg abkommt.

const OFF_ROUTE := 20.0        ## m neben dem Weg: neu planen
const GOAL_MOVED := 6.0        ## m: das Ziel ist ein anderes
const ARRIVED := 28.0          ## m bis zum Ende des Wegs: angekommen
const STOP_REACH := 60.0       ## m: So nah am Ziel gilt der Haltepunkt des Orts (RoadRoutes.STOPS) als Ende
const REPLAN_S := 1.0          ## höchstens so oft neu planen
const TURN_MIN := 0.5          ## rad: weniger ist kein Abbiegen, nur eine Kurve
const TURN_REACH := 12.0       ## m vor und hinter der Kreuzung, aus denen der Winkel entsteht
const PASSED := 4.0            ## m hinter der Kreuzung gilt sie als abgebogen
const BACKWARDS := -0.5        ## Kosinus: So weit zeigt der Van vom Weg weg, dann soll er wenden

var routes: RoadRoutes
var goal := Vector2.INF
## Weg als Linie (Welt x/z), leer ohne Ziel, und die Bogenlänge je Punkt
var line := PackedVector2Array()
## Abbiegestellen: [{at (Bogenlänge), angle (rad, positiv = rechts), road (Name)}]
var turns: Array[Dictionary] = []
var at := Vector2.INF          ## Van beim letzten Schritt
var done := 0.0                ## schon gefahrener Teil des Wegs in m
var length := 0.0
var _s := PackedFloat32Array()
var _wait := 0.0


func _init(network: RoadNetwork) -> void:
	routes = RoadRoutes.new(network)


## Schritt: Van bei van (auf Höhe y), Ziel to (Vector2.INF = keins).
func update(dt: float, van: Vector2, y: float, to: Vector2) -> void:
	at = van
	_wait = maxf(_wait - dt, 0.0)
	if to == Vector2.INF:
		clear()
		return
	var moved := goal == Vector2.INF or goal.distance_to(to) > GOAL_MOVED
	if not moved and not line.is_empty():
		var hit := _nearest(at)
		if hit.x <= OFF_ROUTE:
			done = hit.y
			return
	if moved or _wait <= 0.0:
		plan(y, to)


func clear() -> void:
	goal = Vector2.INF
	line.clear()
	_s.clear()
	turns.clear()
	done = 0.0
	length = 0.0


func plan(y: float, to: Vector2) -> void:
	clear()
	goal = to
	_wait = REPLAN_S
	var a := _on_road(at, y)
	var b := _on_road(_stop_near(to))
	if a == Vector2.INF or b == Vector2.INF:
		return
	var legs := routes.find(a, b)
	for i in legs.size():
		var part := _leg_line(legs[i])
		if i > 0:
			_add_turn(_length_of(line), line, part, routes.net.roads[legs[i].road].name)
		for p in part:
			if line.is_empty() or line[-1].distance_to(p) > 0.05:
				line.append(p)
	if line.is_empty():
		line.append(a)
	_s.append(0.0)
	for i in range(1, line.size()):
		_s.append(_s[i - 1] + line[i].distance_to(line[i - 1]))
	length = _s[-1]


# --- Abfragen ---------------------------------------------------------------------------------

func active() -> bool:
	return not line.is_empty()


## Meter bis zum Ende des Wegs
func left() -> float:
	return maxf(length - done, 0.0)


func arrived() -> bool:
	return active() and (left() < ARRIVED or at.distance_to(goal) < ARRIVED)


## Nächste Abbiegestelle: {left (m), angle, road}, leer = bis zum Ziel geradeaus.
func next_turn() -> Dictionary:
	for t in turns:
		if t.at > done - PASSED:
			return {"left": maxf(t.at - done, 0.0), "angle": t.angle, "road": t.road}
	return {}


## Zeigt der Van (Blickrichtung heading) gegen den Weg?
func wrong_way(heading: Vector2) -> bool:
	if line.size() < 2 or arrived():
		return false
	var way := (_point(done + 6.0) - _point(done)).normalized()
	return way.dot(heading.normalized()) < BACKWARDS


## Rest des Wegs ab dem Van
func ahead() -> PackedVector2Array:
	var out := PackedVector2Array()
	if line.is_empty():
		return out
	out.append(_point(done))
	for i in line.size():
		if _s[i] > done + 0.05:
			out.append(line[i])
	return out


# --- Intern -----------------------------------------------------------------------------------

## Haltepunkt des Orts, an dem das Ziel liegt (Einfahrt statt Seitenstraße), sonst das Ziel selbst.
static func _stop_near(to: Vector2) -> Vector2:
	var best := to
	var reach := STOP_REACH
	for p: Vector2 in RoadRoutes.STOPS.values():
		if p.distance_to(to) < reach:
			reach = p.distance_to(to)
			best = p
	return best


## Nächster Punkt auf einer Straße, auch weitab vom Raster des Straßennetzes.
func _on_road(p: Vector2, y := INF) -> Vector2:
	var net := routes.net
	var hit := net.nearest(p.x, p.y, y)
	if hit.road < 0:
		for ri in net.roads.size():
			var near := net.nearest_on(ri, p)
			if near.dist < hit.dist:
				hit = {"road": ri, "dist": near.dist, "s": near.s}
	return net.point_at(hit.road, hit.s) if hit.road >= 0 else Vector2.INF


## Mittellinie einer Etappe in Fahrtrichtung
func _leg_line(leg: Dictionary) -> PackedVector2Array:
	var net := routes.net
	var r: Dictionary = net.roads[leg.road]
	var ss: PackedFloat32Array = r.s
	var lo := minf(leg.from, leg.to)
	var hi := maxf(leg.from, leg.to)
	var out := PackedVector2Array([net.point_at(leg.road, lo)])
	for i in ss.size():
		if ss[i] > lo and ss[i] < hi:
			out.append(r.line[i])
	out.append(net.point_at(leg.road, hi))
	if leg.from > leg.to:
		out.reverse()
	return out


func _add_turn(at: float, before: PackedVector2Array, after: PackedVector2Array, road: String) -> void:
	var back := before.duplicate()
	back.reverse()
	var came := before[-1] - _walk(back, TURN_REACH)
	var goes := _walk(after, TURN_REACH) - after[0]
	var angle := came.angle_to(goes)
	if absf(angle) >= TURN_MIN:
		turns.append({"at": at, "angle": angle, "road": road})


## Punkt nach dist Metern auf einer Linie
static func _walk(pts: PackedVector2Array, dist: float) -> Vector2:
	for i in range(1, pts.size()):
		var d := pts[i].distance_to(pts[i - 1])
		if d >= dist and d > 0.0:
			return pts[i - 1].lerp(pts[i], dist / d)
		dist -= d
	return pts[-1]


static func _length_of(pts: PackedVector2Array) -> float:
	var sum := 0.0
	for i in range(1, pts.size()):
		sum += pts[i].distance_to(pts[i - 1])
	return sum


func _point(s: float) -> Vector2:
	if line.size() < 2:
		return line[0]
	var i := clampi(_s.bsearch(s) - 1, 0, line.size() - 2)
	var seg := _s[i + 1] - _s[i]
	return line[i].lerp(line[i + 1], clampf((s - _s[i]) / seg, 0.0, 1.0) if seg > 0.0 else 0.0)


## Abstand zum Weg und Bogenlänge dort. Läuft der Weg zweimal nah vorbei (Serpentinen), zählt das
## Stück, auf dem man gerade ist.
func _nearest(p: Vector2) -> Vector2:
	var best := Vector2(p.distance_to(line[0]), 0.0)
	var score := best.x + absf(done) * 0.05
	for i in line.size() - 1:
		var on := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
		var s := _s[i] + on.distance_to(line[i])
		var d := on.distance_to(p)
		if d + absf(s - done) * 0.05 < score:
			score = d + absf(s - done) * 0.05
			best = Vector2(d, s)
	return best
