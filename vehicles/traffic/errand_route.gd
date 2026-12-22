class_name ErrandRoute
extends RefCounted
## Fahrt mit Ziel im Straßenverkehr (Paketbote), ohne Szene: wo am Straßenrand er vor einem Haus
## hält und auf welchem Weg er dort hinkommt. Der übrige Verkehr würfelt an jeder Kreuzung neu,
## hier steht der ganze Weg vom Auftauchen bis zum Halt vorher fest.

const REACH := 9.0             ## so nah führt die Straße an der Adresse vorbei
const ALONG := 26.0            ## so weit neben der Adresse darf er noch halten
const STEP := 0.5
const FROM_BEND := 14.0        ## gern so weit weg von der Kreuzung hinter ihm …
const TO_BEND := 25.0          ## … und von der vor ihm
const MARGIN := 0.4            ## Abstand zur frei gehaltenen Einfahrt
const NEAR := 120.0            ## so weit weg vom Ziel taucht er frühestens auf
const FAR := 420.0
const LIKED := 200.0           ## am liebsten so weit
const SPOT := 18.0             ## Abstand der Startplätze auf einer Spur

## Platz am Straßenrand
class Stop:
	var lane := -1
	var s := 0.0               ## Vorderachse
	var cost := INF

## Ein Weg zum Halt
class Trip:
	var lane := 0
	var s := 0.0
	var pos := Vector3.ZERO
	var distance := 0.0        ## Fahrstrecke bis zum Halt
	var route := PackedInt32Array()    ## alle Spuren nach der ersten, die letzte ist die mit dem Halt


## Bester Halt für jemanden, der zu Fuß nach door will. street = Punkt der Straße vor dem Haus.
## Nur auf der Seite des Hauses (rechts ist der Gehweg) und nie in einer Einfahrt.
static func stop_near(g: LaneGraph, street: Vector3, door: Vector3, data: CarData) -> Stop:
	var best := Stop.new()
	for e: Array in g.passing(street, REACH):
		var lane := g.lanes[e[0]]
		var there: float = e[1]
		var side := lane.heading(there).cross(Vector3.UP)
		if lane.approach or lane.dead_end or lane.width < data.min_road_width or (door - lane.at(there)).dot(side) < 0.0:
			continue
		var x := maxf(data.tail() + 1.0, there - ALONG)
		while x < minf(lane.length - data.nose() - 1.0, there + ALONG):
			if is_free(lane, x, data):
				var cost := lane.at(x).distance_to(door) \
					+ maxf(0.0, FROM_BEND - (x - data.tail())) + maxf(0.0, TO_BEND - (lane.length - x - data.nose()))
				if cost < best.cost:
					best.lane = lane.id
					best.s = x
					best.cost = cost
			x += STEP
	return best


## Steht das Auto dort weder in einer Einfahrt noch auf einem Überweg oder im Tunnel?
static func is_free(lane: LaneGraph.Lane, x: float, data: CarData) -> bool:
	for z in lane.clear + lane.zebras + lane.dark:
		if x + data.nose() + MARGIN > z.x and x - data.tail() - MARGIN < z.y:
			return false
	return true


## Startplätze mit fertigem Weg, die besten zuerst: rückwärts vom Halt durch das Spurnetz.
static func trips(g: LaneGraph, stop: Stop, data: CarData) -> Array[Trip]:
	var out: Array[Trip] = []
	if stop.lane < 0:
		return out
	var before := {}                       # Spur → Spuren, die in sie münden
	for lane in g.lanes:
		for n in lane.next:
			if not before.has(n):
				before[n] = PackedInt32Array()
			before[n].append(lane.id)
	# Kürzeste Wege: je Spur die Strecke von ihrem Ende bis zum Halt und die Spur danach
	var rest := {stop.lane: stop.s - g.lanes[stop.lane].length}
	var after := {}
	var open: Array[int] = [stop.lane]
	while not open.is_empty():
		var at := 0
		for i in open.size():
			if rest[open[i]] < rest[open[at]]:
				at = i
		var id: int = open[at]
		open.remove_at(at)
		var lane := g.lanes[id]
		if not lane.turn and not lane.approach:
			_starts(g, lane, rest[id], after, out)
		var on: float = rest[id] + lane.length
		if on > FAR:
			continue
		for p: int in before.get(id, PackedInt32Array()):
			if not _can_use(g.lanes[p], data) or (rest.has(p) and rest[p] <= on):
				continue
			rest[p] = on
			after[p] = id
			if p not in open:
				open.append(p)
	out.sort_custom(func(a: Trip, b: Trip) -> bool: return absf(a.distance - LIKED) < absf(b.distance - LIKED))
	return out


static func _can_use(lane: LaneGraph.Lane, data: CarData) -> bool:
	return not lane.uturn and not lane.dead_end and (lane.turn or lane.width >= data.min_road_width)


static func _starts(g: LaneGraph, lane: LaneGraph.Lane, rest: float, after: Dictionary, out: Array[Trip]) -> void:
	var x := lane.length - 14.0
	while x > 6.0:
		var d := rest + lane.length - x
		if d > FAR:
			return
		if d >= NEAR and _is_open(lane, x):
			var t := Trip.new()
			t.lane = lane.id
			t.s = x
			t.pos = lane.at(x)
			t.distance = d
			t.route = _follow(lane.id, after)
			out.append(t)
		x -= SPOT


static func _is_open(lane: LaneGraph.Lane, x: float) -> bool:
	for z in lane.clear:
		if x > z.x - 8.0 and x < z.y + 8.0:
			return false
	return true


static func _follow(id: int, after: Dictionary) -> PackedInt32Array:
	var out := PackedInt32Array()
	while after.has(id):
		id = after[id]
		out.append(id)
	return out


## Neuer Weg von einer Spur zum Halt, ohne die gesperrte nächste Spur (−1 = keine gesperrt).
## Leer = es gibt keinen.
static func detour(g: LaneGraph, from: int, stop_lane: int, data: CarData, shut := -1) -> PackedInt32Array:
	var cost := {from: 0.0}
	var came := {}
	var open: Array[int] = [from]
	while not open.is_empty():
		var at := 0
		for i in open.size():
			if cost[open[i]] < cost[open[at]]:
				at = i
		var id: int = open[at]
		open.remove_at(at)
		if id == stop_lane and id != from:
			break
		for n in g.lanes[id].next:
			if (id == from and n == shut) or not _can_use(g.lanes[n], data):
				continue
			var d: float = cost[id] + g.lanes[n].length
			if d > FAR * 2.0 or (cost.has(n) and cost[n] <= d):
				continue
			cost[n] = d
			came[n] = id
			if n not in open:
				open.append(n)
	var out := PackedInt32Array()
	if not came.has(stop_lane):
		return out
	var id := stop_lane
	while id != from:
		out.insert(0, id)
		id = came[id]
	return out
