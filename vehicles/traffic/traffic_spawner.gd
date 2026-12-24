class_name TrafficSpawner
extends RefCounted
## Wo Autos auftauchen und verschwinden (Host, ohne Szene): in einem Ring um jeden Spieler, aber nie
## dort, wo ein Spieler es sehen könnte. Die Dichte hängt von der Uhrzeit ab.

const RING := 400.0            ## so weit um einen Spieler fahren Autos
const FAR := 340.0             ## ab hier verschluckt der Dunst ein auftauchendes Auto
const BEHIND := 130.0          ## im Rücken reicht dieser Abstand
const BEHIND_DOT := 0.15       ## Blickrichtung · Richtung zum Auto: darunter gilt es als im Rücken
const GONE := 460.0
const SPOT_STEP := 20.0
const LANE_PER_CAR := 110.0    ## Meter Spur je Auto bei Dichte 1
const MAX_CARS := 32           ## bei Dichte 1, auch auf dichten Straßennetzen; bei Dichte 2 passt alles gerade in ein Netzpaket
const ROOM := 32.0             ## Abstand zu anderen Autos beim Auftauchen
const QUIET := 60.0            ## beim Start bleibt es rund um den Spieler zunächst leer
const CELL := 100.0
const RECENT := 5

## Blickpunkt eines Spielers
class Viewer:
	var pos := Vector3.ZERO
	var look := Vector3.FORWARD

	func _init(p := Vector3.ZERO, dir := Vector3.FORWARD) -> void:
		pos = p
		look = dir

var sim: TrafficSim
var density := 1.0
var hour := 12.0
var viewers: Array[Viewer] = []
var _cells := {}               ## Rasterzelle → Array von [Spur, s, Ort]
var _recent_looks := []
var _recent_types := []


func _init(s: TrafficSim, factor := 1.0) -> void:
	sim = s
	density = factor
	for lane in sim.graph.lanes:
		if lane.turn or lane.approach or lane.length < 12.0:
			continue
		var n := maxi(1, int(lane.length / SPOT_STEP))
		for i in n:
			var x := (i + 0.5) * lane.length / n
			var p := lane.at(x)
			var key := Vector2i(int(floor(p.x / CELL)), int(floor(p.z / CELL)))
			if not _cells.has(key):
				_cells[key] = []
			_cells[key].append([lane.id, x, p])


## Verkehr nach Uhrzeit: Berufsverkehr morgens und abends, nachts nur einzelne Autos.
static func rush(h: float) -> float:
	const HOURS := [[0.0, 0.3], [5.0, 0.3], [7.5, 1.15], [10.0, 1.0], [16.0, 1.0], [17.5, 1.2], [20.0, 0.75], [23.0, 0.35], [24.0, 0.3]]
	for i in range(1, HOURS.size()):
		if h <= HOURS[i][0]:
			return lerpf(HOURS[i - 1][1], HOURS[i][1], inverse_lerp(HOURS[i - 1][0], HOURS[i][0], h))
	return HOURS[0][1]


## Kann kein Spieler ein Auto an dieser Stelle auftauchen oder verschwinden sehen?
static func unseen(p: Vector3, from: Array[Viewer]) -> bool:
	for w in from:
		var rel := p - w.pos
		var d := rel.length()
		if d < BEHIND or (d < FAR and rel.dot(w.look) > BEHIND_DOT * d):
			return false
	return true


## Stellen im Ring um die Spieler.
func spots() -> Array:
	var out := []
	var seen := {}
	var reach := int(ceil(RING / CELL))
	for w in viewers:
		var mid := Vector2i(int(floor(w.pos.x / CELL)), int(floor(w.pos.z / CELL)))
		for dx in range(-reach, reach + 1):
			for dz in range(-reach, reach + 1):
				var key := mid + Vector2i(dx, dz)
				if seen.has(key) or not _cells.has(key):
					continue
				seen[key] = true
				for e: Array in _cells[key]:
					if (e[2] as Vector3).distance_squared_to(w.pos) < RING * RING:
						out.append(e)
	return out


func wanted(spot_count: int) -> int:
	return mini(int(round(spot_count * SPOT_STEP / LANE_PER_CAR * density * rush(hour))), int(MAX_CARS * maxf(1.0, density)))


## Schickt ein Auto mit Auftrag los (Paketbote): ungesehen, in der Nähe seines Ziels und mit Platz
## ringsum. null = gerade geht das nirgends, gleich noch einmal versuchen. trips: ErrandRoute.trips().
func send(type: int, trips: Array[ErrandRoute.Trip], stop: ErrandRoute.Stop, look_seed := 0) -> TrafficCar:
	for t in trips:
		if unseen(t.pos, viewers) and _has_room(sim.graph.lanes[t.lane], t.s, t.pos):
			return sim.send(type, look_seed, t, stop)
	return null


## Beim Start: alle Autos auf einmal, nur nicht direkt um die Spieler und in freien Einfahrten.
func fill() -> void:
	var all := spots()
	var target := wanted(all.size())
	for _try in target * 12:
		if sim.cars.size() >= target:
			break
		var e: Array = all[sim.rng.randi() % all.size()]
		var near := false
		for w in viewers:
			near = near or w.pos.distance_to(e[2]) < QUIET
		if not near:
			_try_spawn(e)


## Regelmäßig (mehrmals je Sekunde): ein Auto dazu, überflüssige weg.
func tick() -> void:
	if viewers.is_empty():
		return
	var all := spots()
	var target := wanted(all.size())
	for i in range(sim.cars.size() - 1, -1, -1):
		var c := sim.cars[i]
		if _on_duty(c):
			continue
		if _gone(c) or (sim.cars.size() > target + 2 and unseen(c.pos, viewers)):
			sim.remove(c)
	if sim.cars.size() >= target or all.is_empty():
		return
	for _try in 10:
		var e: Array = all[sim.rng.randi() % all.size()]
		if unseen(e[2], viewers) and _try_spawn(e):
			return


## Der Paketbote verschwindet nie, solange er noch etwas zuzustellen hat.
static func _on_duty(c: TrafficCar) -> bool:
	return c.errand == TrafficCar.Errand.COMING or c.errand == TrafficCar.Errand.STOPPED


func _gone(c: TrafficCar) -> bool:
	var nearest := INF
	for w in viewers:
		nearest = minf(nearest, w.pos.distance_to(c.pos))
	if nearest > GONE:
		return true
	var lane := sim.graph.lanes[c.lane]
	var done := c.errand == TrafficCar.Errand.LEAVING or c.still > 60.0 or lane.uturn or (lane.dead_end and lane.length - c.s < 40.0)
	return done and unseen(c.pos, viewers)


func _try_spawn(e: Array) -> bool:
	var lane: LaneGraph.Lane = sim.graph.lanes[e[0]]
	for z in lane.clear:
		if e[1] > z.x - 8.0 and e[1] < z.y + 8.0:
			return false
	if not _has_room(lane, e[1], e[2]):
		return false
	var driving := {}
	for c in sim.cars:
		driving[c.type] = driving.get(c.type, 0) + 1
	var type := CarLooks.pick_car(sim.rng, lane.width, hour, _recent_types, driving)
	if type < 0 or lane.length < CarLooks.car(type).length() * 1.5:
		return false
	# Nicht wie die letzten Autos und nicht wie eins desselben Typs, das noch unterwegs ist
	var taken := _recent_looks.duplicate()
	for c in sim.cars:
		if c.type == type:
			taken.append(CarLooks.look(type, c.look_seed).key())
	var look_seed := CarLooks.pick_seed(sim.rng, type, taken)
	_recent_types = [type]
	_recent_looks.append(CarLooks.look(type, look_seed).key())
	if _recent_looks.size() > RECENT:
		_recent_looks.pop_front()
	sim.add(type, look_seed, lane.id, e[1])
	return true


## Kein Auto derselben Richtung und kein Hindernis in der Nähe?
func _has_room(lane: LaneGraph.Lane, s: float, at: Vector3) -> bool:
	for c in sim.cars:
		if c.pos.distance_squared_to(at) < ROOM * ROOM and (c.lane == lane.id or c.fwd.dot(lane.heading(s)) > 0.0):
			return false
	for o in sim.obstacles:
		if o.pos.distance_squared_to(at) < 400.0:
			return false
	return true
