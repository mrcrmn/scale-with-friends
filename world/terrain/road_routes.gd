class_name RoadRoutes
extends RefCounted
## Wege durch das Straßennetz: schnellster Weg zwischen zwei Punkten, seine Länge und die
## geschätzte Fahrzeit eines Kastenwagens. Damit ist die Karte ausgewogen (Tabelle in
## docs/WELT.md, Soll-Zeiten in GOALS), und die Messfahrt (tools/drive_test.gd) fährt dieselben Wege.
##
## Weg: Array aus Etappen {road, from, to} (Bogenlängen, from > to = gegen die Straßenrichtung).

const CRUISE := {              ## Reisetempo je Straßenart in m/s
	RoadNetwork.TOWN: 13.0, RoadNetwork.COUNTRY: 17.5, RoadNetwork.GRAVEL: 12.0,
}
const SIDE_GRIP := 3.4         ## Querbeschleunigung, bei der die Ladung stehen bleibt (m/s²)
const PULL := 2.2              ## Anfahren (m/s²), bergauf weniger
const BRAKE := 3.5
const SAMPLE := 4.0
const TURN := 2.0              ## Abbiegen kostet beim Suchen so viele Sekunden
const AVOID := 5.0             ## so sehr meidet der zweite Weg die Stücke des ersten

## Haltepunkte an der Straße vor den wichtigen Orten
const STOPS := {
	&"garage": Vector2(1, 19.5), &"shop": Vector2(-300, 19.5), &"hall": Vector2(-345, 19.5), &"old_town": Vector2(-6, 200),
	&"industry": Vector2(-545, -520), &"datacenter": Vector2(-448, -468), &"harbor": Vector2(530, 672), &"logistics": Vector2(560, 672),
	&"lakeside": Vector2(296, 470), &"campus": Vector2(650, -706),
	&"lighthouse": Vector2(648, 566),
}
## Soll-Fahrzeit ab der Garage in Sekunden (von, bis)
const GOALS := {
	&"shop": Vector2(25, 50), &"hall": Vector2(30, 50), &"industry": Vector2(60, 90), &"datacenter": Vector2(60, 95),
	&"harbor": Vector2(80, 110), &"logistics": Vector2(80, 110), &"campus": Vector2(90, 140), &"lakeside": Vector2(50, 80), &"old_town": Vector2(20, 50),
}

var net: RoadNetwork
var _cuts := {}                ## Straße → sortierte Bogenlängen, an denen man abbiegen kann
var _links: Array = []         ## je Kreuzung: [[Straße, s], …]
var _times := {}               ## Stück → Fahrzeit im Fluss (Sekunden)


func _init(network: RoadNetwork) -> void:
	net = network
	for ri in net.roads.size():
		_cuts[ri] = []
	for j: Dictionary in net.junctions:
		var stops := []
		for ri: int in j.roads:
			var s: float = net.nearest_on(ri, j.pos).s
			stops.append([ri, s])
			_cuts[ri].append(s)
		_links.append(stops)
	for ri in net.roads.size():
		_cuts[ri].sort()


## Schnellster Weg von a nach b (Punkte neben oder auf der Straße), leer ohne Verbindung.
## slower: Stück zwischen zwei Kreuzungen (Name aus piece()) → Faktor auf die Fahrzeit, INF = gesperrt.
func find(a: Vector2, b: Vector2, slower := {}) -> Array[Dictionary]:
	var start := net.nearest(a.x, a.y)
	var goal := net.nearest(b.x, b.y)
	if start.road < 0 or goal.road < 0:
		return []
	# Knoten = [Straße, s]; der Graph ist klein genug für eine einfache Suche
	var goal_key := _key(goal.road, goal.s)
	var first := _key(start.road, start.s)
	var cost := {first: 0.0}
	var from := {}
	var open := {first: [start.road, float(start.s)]}
	var done := {}
	while not open.is_empty():
		var key := &""
		for k: StringName in open:
			if key == &"" or cost[k] < cost[key]:
				key = k
		var here: Array = open[key]
		open.erase(key)
		done[key] = true
		if key == goal_key:
			break
		for step: Array in _steps(here[0], here[1], goal):
			var k := _key(step[0], step[1])
			if done.has(k):
				continue
			var c := 0.0
			if step[0] == here[0]:
				var name := piece(here[0], here[1], step[1])
				if slower.get(name, 1.0) == INF:
					continue
				c = _piece_time(name, here[0], here[1], step[1]) * float(slower.get(name, 1.0))
			else:
				c = TURN
			if cost[key] + c < cost.get(k, INF):
				cost[k] = cost[key] + c
				from[k] = [key, here, step]
				open[k] = step
	if not done.has(goal_key):
		return []
	var legs: Array[Dictionary] = []
	var at := goal_key
	while from.has(at):
		var e: Array = from[at]
		if e[1][0] == e[2][0] and not is_equal_approx(e[1][1], e[2][1]):
			if not legs.is_empty() and legs[0].road == e[1][0] and is_equal_approx(legs[0].from, e[2][1]):
				legs[0].from = e[1][1]
			else:
				legs.push_front({"road": e[1][0], "from": e[1][1], "to": e[2][1]})
		at = e[0]
	return legs


## Zweiter sinnvoller Weg: meidet die Stücke des ersten, so gut es geht.
func alternative(a: Vector2, b: Vector2) -> Array[Dictionary]:
	var slower := {}
	for p in pieces(find(a, b)):
		slower[p] = AVOID
	return find(a, b, slower)


## Weg über die ganze Länge einer bestimmten Straße, in der günstigeren Richtung und ohne zu wenden.
func via(a: Vector2, b: Vector2, road: StringName) -> Array[Dictionary]:
	var ri := net.road_index(road)
	var ends: Array[float] = [_cuts[ri][0], _cuts[ri][-1]]
	var closed := {}
	for p in pieces([{"road": ri, "from": ends[0], "to": ends[1]}] as Array[Dictionary]):
		closed[p] = INF
	var best: Array[Dictionary] = []
	for way: Array in [[ends[0], ends[1]], [ends[1], ends[0]]]:
		var out := find(a, net.point_at(ri, way[0]), closed)
		out.append({"road": ri, "from": way[0], "to": way[1]})
		out.append_array(find(net.point_at(ri, way[1]), b, closed))
		if best.is_empty() or time(out) < time(best):
			best = out
	return best


## Alle Stücke zwischen Kreuzungen, die ein Weg benutzt, in Fahrtrichtung.
func pieces(legs: Array[Dictionary]) -> Array[StringName]:
	var out: Array[StringName] = []
	for leg in legs:
		var stops := [leg.from]
		var cuts: Array = _cuts[leg.road].duplicate()
		if leg.from > leg.to:
			cuts.reverse()
		for c: float in cuts:
			if c > minf(leg.from, leg.to) + 0.6 and c < maxf(leg.from, leg.to) - 0.6:
				stops.append(c)
		stops.append(leg.to)
		for i in stops.size() - 1:
			out.append(piece(leg.road, stops[i], stops[i + 1]))
	return out


## Name des Stücks zwischen zwei Kreuzungen, in dem die Mitte von s0 und s1 liegt.
func piece(ri: int, s0: float, s1: float) -> StringName:
	var mid := (s0 + s1) * 0.5
	var i := 0
	for c: float in _cuts[ri]:
		if c < mid:
			i += 1
	return StringName("%s/%d" % [net.roads[ri].id, i])


func length(legs: Array[Dictionary]) -> float:
	var sum := 0.0
	for leg in legs:
		sum += absf(leg.to - leg.from)
	return sum


## Punkte eines Wegs alle SAMPLE Meter: {pos (Vector3 auf der Fahrbahn), v (Tempo in m/s)},
## Tempo nach Straßenart und Kurven.
func _corners(legs: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for leg in legs:
		var r: Dictionary = net.roads[leg.road]
		var n := maxi(1, int(absf(leg.to - leg.from) / SAMPLE))
		var cruise: float = CRUISE[RoadNetwork.GRAVEL if r.surface == RoadNetwork.GRAVEL else r.kind]
		for k in n + 1:
			if k == 0 and not out.is_empty():
				continue
			var s := lerpf(leg.from, leg.to, float(k) / n)
			var p := net.point_at(leg.road, s)
			out.append({"pos": Vector3(p.x, net.height_on(leg.road, s), p.y), "v": cruise})
	var last := out.size() - 1
	for i in range(1, last):
		var a: Vector3 = out[maxi(0, i - 2)].pos
		var b: Vector3 = out[i].pos
		var c: Vector3 = out[mini(last, i + 2)].pos
		var d0 := Vector2(b.x - a.x, b.z - a.z)
		var d1 := Vector2(c.x - b.x, c.z - b.z)
		var bend := absf(d0.angle_to(d1)) / maxf((d0.length() + d1.length()) * 0.5, 0.1)
		if bend > 0.001:
			out[i].v = minf(out[i].v, maxf(3.5, sqrt(SIDE_GRIP / bend)))
	return out


## Wie _corners, dazu Anfahren (bergauf langsamer) und Bremsweg; am Ende steht der Van.
func drive(legs: Array[Dictionary]) -> Array[Dictionary]:
	var out := _corners(legs)
	var last := out.size() - 1
	if last < 0:
		return out
	out[0].v = 0.0
	out[last].v = 0.0
	for i in range(last - 1, -1, -1):
		var d: float = out[i].pos.distance_to(out[i + 1].pos)
		out[i].v = minf(out[i].v, sqrt(out[i + 1].v ** 2 + 2.0 * BRAKE * d))
	for i in range(1, last + 1):
		var d: float = out[i].pos.distance_to(out[i - 1].pos)
		var climb: float = (out[i].pos.y - out[i - 1].pos.y) / maxf(d, 0.1)
		var pull := maxf(0.4, PULL * (1.0 - out[i - 1].v / 34.0) - 9.8 * maxf(climb, 0.0) * 0.6)
		out[i].v = minf(out[i].v, sqrt(out[i - 1].v ** 2 + 2.0 * pull * d))
	return out


## Geschätzte Fahrzeit in Sekunden, vom Stand bis zum Stand.
func time(legs: Array[Dictionary]) -> float:
	var pts := drive(legs)
	var t := 0.0
	for i in range(1, pts.size()):
		t += pts[i].pos.distance_to(pts[i - 1].pos) / maxf((pts[i].v + pts[i - 1].v) * 0.5, 0.8)
	return t


## Fahrzeit eines Stücks im Fluss: Reisetempo, in Kurven langsamer.
func _piece_time(name: StringName, ri: int, s0: float, s1: float) -> float:
	var key := "%s|%d" % [name, roundi(absf(s1 - s0))]
	if not _times.has(key):
		var pts := _corners([{"road": ri, "from": s0, "to": s1}] as Array[Dictionary])
		var t := 0.0
		for i in range(1, pts.size()):
			t += pts[i].pos.distance_to(pts[i - 1].pos) / pts[i].v
		_times[key] = t
	return _times[key]


static func _key(ri: int, s: float) -> StringName:
	return StringName("%d:%d" % [ri, roundi(s)])


## Nachbarn: nächste Kreuzung vor und zurück, Ziel auf demselben Stück, Straßenwechsel hier.
func _steps(ri: int, s: float, goal: Dictionary) -> Array:
	var out := []
	var lo := -INF
	var hi := INF
	for c: float in _cuts[ri]:
		if c < s - 0.6:
			lo = maxf(lo, c)
		elif c > s + 0.6:
			hi = minf(hi, c)
	if goal.road == ri and float(goal.s) > lo and float(goal.s) < hi:
		out.append([ri, float(goal.s)])
	if lo != -INF:
		out.append([ri, lo])
	if hi != INF:
		out.append([ri, hi])
	for stops: Array in _links:
		for stop: Array in stops:
			if stop[0] == ri and absf(stop[1] - s) < 0.6:
				for other: Array in stops:
					if other[0] != ri:
						out.append(other)
	return out
