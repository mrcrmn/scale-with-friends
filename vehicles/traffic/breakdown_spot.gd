class_name BreakdownSpot
extends RefCounted
## Wo ein Robotaxi stehen bleiben darf, ohne Szene: am Rand einer langsamen, geraden Straße, weit weg von
## Kreuzungen, Einfahrten, Tunneln und vom Halt des Postvans. Der übrige Verkehr kommt dort gut vorbei, auch
## wenn ein Ring aus Pylonen um das Auto steht.

const NEAR := 35.0               ## Luftlinie von dem Punkt, bei dem gesucht wird …
const FAR := 210.0               ## … und höchstens so weit
const STEP := 5.0
const JUNCTION := 34.0           ## Abstand zur nächsten Kreuzung …
const LEAVING := 24.0            ## … zur vorigen und zu Einfahrten, Überwegen und Tunneln
const SPEED := 13.0              ## Tempo 50 und weniger
const STRAIGHT := 0.985          ## Kosinus zwischen den Richtungen 12 m davor und dahinter
const FLAT := 0.07               ## Steigung
const KEEP := 45.0               ## Abstand zu dem, was frei bleiben soll


## Alle Plätze rund um at. avoid: Punkte, an denen niemand stehen soll (Paketplätze, Halt des Postvans).
static func all(g: LaneGraph, at: Vector3, data: CarData, avoid: PackedVector3Array = []) -> Array[ErrandRoute.Stop]:
	var out: Array[ErrandRoute.Stop] = []
	for lane in g.lanes:
		if lane.turn or lane.approach or lane.dead_end or lane.uturn or lane.ring or lane.road < 0:
			continue
		if g.net.roads[lane.road].get("surface", &"asphalt") != &"asphalt":
			continue
		var x := LEAVING + data.tail()
		while x < lane.length - JUNCTION:
			var p := lane.at(x)
			var d := Vector2(p.x - at.x, p.z - at.z).length()
			if d >= NEAR and d <= FAR and fits(lane, x, data) and _is_clear(p, avoid):
				var s := ErrandRoute.Stop.new()
				s.lane = lane.id
				s.s = x
				s.cost = d
				out.append(s)
			x += STEP
	return out


static func fits(lane: LaneGraph.Lane, x: float, data: CarData) -> bool:
	if lane.speed(x) > SPEED:
		return false
	for z in lane.clear + lane.dark + lane.zebras:
		if x + data.nose() + LEAVING > z.x and x - data.tail() - LEAVING < z.y:
			return false
	var a := lane.heading(maxf(x - 12.0, 0.0))
	var b := lane.heading(minf(x + 12.0, lane.length))
	return a.dot(b) > STRAIGHT and absf(lane.heading(x).y) < FLAT


static func _is_clear(p: Vector3, avoid: PackedVector3Array) -> bool:
	for a in avoid:
		if Vector2(p.x - a.x, p.z - a.z).length() < KEEP:
			return false
	return true


## Lage des haltenden Autos (Mitte zwischen den Achsen wie TrafficVisual.pose), am rechten Rand
static func pose(lane: LaneGraph.Lane, x: float, data: CarData) -> Transform3D:
	var fwd := lane.heading(x)
	var right := fwd.cross(Vector3.UP).normalized()
	var off := maxf(0.0, lane.width * 0.5 - lane.offset - data.width * 0.5 - 0.05)
	var front := lane.at(x) + right * off
	return Transform3D(Basis(right, right.cross(fwd), -fwd), front + fwd * data.front_z)
