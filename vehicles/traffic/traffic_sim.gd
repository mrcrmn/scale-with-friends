class_name TrafficSim
extends RefCounted
## Straßenverkehr ohne Szene (läuft beim Host): Tempo und Abstand (IDM), Vorfahrt an Kreuzungen,
## Bremsen, Hupen und Ausweichen vor Hindernissen. Die Autos kleben an den Spuren von LaneGraph,
## sie können also weder ins Gelände noch durch eine Brücke geraten.

const ACCEL_EXP := 4.0
const BRAKE := 2.6             ## bequemes Bremsen (m/s²)
const BRAKE_HARD := 9.0
const HEADWAY := 1.3           ## s Abstand zum Vordermann
const GAP := 2.0               ## m im Stand
const OBSTACLE_GAP := 3.2      ## vor Hindernissen mehr: Platz zum Ausscheren
const SIDE_ROOM := 0.35        ## seitlicher Abstand zu Hindernissen
const LOOK := 46.0             ## so weit voraus zählen Hindernisse
const PROBE := 1.5
const HONK_AFTER := 2.0
const PASS_AFTER := 5.0
const PASS_ANYWAY := 8.0       ## auch vor Kreuzungen und bei stehendem Gegenverkehr
const PASS_CLEAR := 65.0       ## so weit muss die Gegenspur frei sein …
const PASS_CLEAR_LATE := 28.0  ## … und so weit, wenn er schon lange steht (Entgegenkommende bremsen für ihn)
const YIELD_MAX := 6.0         ## so lange wartet ein Auto höchstens auf Vorfahrt
const REROUTE_AFTER := 14.0    ## dann biegt er eben anders ab
const LOOK_AROUND := 0.7       ## s: so lange steht jeder an einer Ampel ohne Strom, bevor er losfährt
const YELLOW_BRAKE := 3.0      ## bei Gelb hält, wer so sanft noch zum Stehen kommt
const ZEBRA_PATIENCE := 9.0    ## so lange wartet er auf jemanden, der am Überweg nur herumsteht
const LOOP_WAIT := 20.0        ## lange Autos am Straßenende: warten, dann doch wenden
const BRAKE_LIGHT := -0.7
const WORK_SPEED := 13.0       ## Arbeitshalte nur im Ort (Tempo 50 und weniger)
const WORK_BEFORE := 45.0      ## m Abstand zur nächsten Kreuzung …
const WORK_AFTER := 30.0       ## … zur vorigen und zu Einfahrten und Tunneln
const PULL_OVER := 24.0        ## so weit vor seinem Halt zieht der Paketbote an den Rand
const PASS_PARKED := 1.5       ## an einem haltenden Paketboten fahren alle schnell vorbei
const STOP_EARLY := 4.0        ## s vor einem Hindernis kurz vor dem Ziel: dann hält er eben hier

## Hindernis auf oder neben der Straße
class Obstacle:
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var radius := 0.5
	var vehicle := false       ## Fahrzeug eines Spielers: bekommt an Einmündungen Vorfahrt
	var walker := false        ## Blob: darf am Überweg hinüber
	var parked := false        ## Teil eines haltenden Paketboten

	func _init(p := Vector3.ZERO, r := 0.5, velocity := Vector3.ZERO, is_vehicle := false) -> void:
		pos = p
		radius = r
		vel = velocity
		vehicle = is_vehicle

var graph: LaneGraph
var cars: Array[TrafficCar] = []
var obstacles: Array[Obstacle] = []
var clock := 0.0
var signal_time := 43200.0 / 72.0  ## Zeit für die Ampeln (SignalPlan), der Host setzt sie aus der Spieluhr
var rng := RandomNumberGenerator.new()
var _next_id := 1
var _on_lane := {}             ## Spur → Autos auf ihr, vorderstes zuerst
var _begging := {}             ## Verbindung → id des Autos, das schon zu lange auf sie wartet
var _moved := false            ## ein Auto hat die Spur gewechselt
var _claimed := {}             ## Verbindung → Anzahl der Autos, die sie belegen
# Ergebnis der Hindernissuche
var _hit_gap := INF
var _hit_speed := 0.0
var _hit_parked := false       ## das Hindernis ist ein haltender Paketbote


func _init(g: LaneGraph, seed_value := 1) -> void:
	graph = g
	rng.seed = seed_value


func add(type: int, look_seed: int, lane: int, s: float, v := -1.0) -> TrafficCar:
	var c := TrafficCar.new(type, look_seed)
	c.id = _next_id
	_next_id = _next_id % TrafficCar.MAX_ID + 1
	if c.data.work_every > 0.0:
		c.work_in = c.data.work_every * rng.randf_range(0.1, 1.0)
	c.lane = lane
	c.s = s
	c.clock = clock
	_plan(c)
	c.v = v if v >= 0.0 else graph.lanes[lane].speed(s) * c.data.pace * 0.9
	_place(c)
	cars.append(c)
	index()
	return c


## Ein Auto mit Auftrag: fährt den ganzen Weg aus ErrandRoute und hält an dessen Ende am Rand.
## Dort bleibt es stehen, bis dismiss() es weiterschickt.
func send(type: int, look_seed: int, trip: ErrandRoute.Trip, stop: ErrandRoute.Stop) -> TrafficCar:
	var c := add(type, look_seed, trip.lane, trip.s)
	c.errand = TrafficCar.Errand.COMING
	c.stop_lane = stop.lane
	c.stop_s = stop.s
	c.route = trip.route.duplicate()
	_plan(c)
	return c


## Auftrag erledigt oder abgebrochen: Er fährt im Verkehr davon und verschwindet, sobald niemand hinsieht.
func dismiss(c: TrafficCar) -> void:
	c.errand = TrafficCar.Errand.LEAVING
	c.hazard = 0.0
	c.still = 0.0


func remove(c: TrafficCar) -> void:
	for k in c.claims:
		_release(k)
	c.claims.clear()
	for k: int in _begging.keys():
		if _begging[k] == c.id:
			_begging.erase(k)
	cars.erase(c)
	index()


## Autos je Spur ordnen.
func index() -> void:
	_moved = false
	_on_lane.clear()
	for c in cars:
		if not _on_lane.has(c.lane):
			_on_lane[c.lane] = []
		_on_lane[c.lane].append(c)
	for list: Array in _on_lane.values():
		if list.size() > 1:
			list.sort_custom(func(a: TrafficCar, b: TrafficCar) -> bool: return a.s > b.s)


## Alle Autos dt weiter (Tests).
func step(dt: float) -> void:
	advance(dt, 0, 1)


## Ein Teil der Autos rechnet: Teil part von parts, jeder Aufruf verlängert die Uhr um dt.
## So verteilt sich die Arbeit auf mehrere Physikschritte.
func advance(dt: float, part: int, parts: int) -> void:
	clock += dt
	signal_time += dt
	if part == 0 or _moved:
		index()
	for i in range(part, cars.size(), parts):
		var c := cars[i]
		var d := clock - c.clock
		if d > 0.0:
			_drive(c, d)
			c.clock = clock


# --- Fahren ---------------------------------------------------------------------------

func _drive(c: TrafficCar, dt: float) -> void:
	var before := c.lane
	c.roll(graph, c.v * dt)
	_moved = _moved or c.lane != before
	_plan(c)
	_place(c)
	_release_passed(c)
	c.hazard = maxf(0.0, c.hazard - dt)
	var acc := _follow_road(c)
	var lead := _leader(c)
	acc = minf(acc, _idm(c, lead[0], lead[1], GAP, c.data.headway, c.data.brake))
	acc = minf(acc, _at_junction(c, lead))
	acc = minf(acc, _at_zebra(c, dt))
	var blocked := _obstacles_ahead(c)
	if blocked:
		acc = minf(acc, _idm(c, _hit_gap, _hit_speed, OBSTACLE_GAP, c.data.headway, c.data.brake))
	if c.data.work_every > 0.0:
		acc = minf(acc, _work(c, dt))
	if c.errand == TrafficCar.Errand.COMING or c.errand == TrafficCar.Errand.STOPPED:
		acc = minf(acc, _run_errand(c))
	if c.hazard > 0.0:
		acc = -BRAKE_HARD                  # Schreck nach einem Rempler
	c.v = maxf(0.0, c.v + acc * dt)
	if c.v < 0.05 and acc <= 0.0:
		c.v = 0.0
	c.braking = acc < BRAKE_LIGHT or c.v < 0.1
	# Seitlich nur im Rollen; wer eingeklemmt ist, rangiert sich langsam frei
	var least := 0.4 if c.passing and c.waited > PASS_AFTER else 0.0
	c.off = move_toward(c.off, c.off_goal, clampf(c.v * 0.75, least, 1.8) * dt)
	_patience(c, blocked, dt)


## Tempo nach Schild und Kurve, auch für die nächsten Spuren.
func _follow_road(c: TrafficCar) -> float:
	var here := graph.lanes[c.lane]
	var want := here.speed(c.s) * (minf(c.data.pace, 1.0 / LaneGraph.LAWFUL) if not here.turn else 1.0)
	var rest := here.length - c.s
	for n in c.route:
		if rest > 60.0:
			break
		var v1 := graph.lanes[n].limit[0]
		want = minf(want, sqrt(v1 * v1 + 2.0 * minf(LaneGraph.BRAKE, c.data.brake) * rest))
		rest += graph.lanes[n].length
	if c.passing:
		want = minf(want, 3.4)
	if c.v > want:
		return maxf(-BRAKE * 1.4, (want - c.v) * 2.0)
	return c.data.accel * (1.0 - pow(c.v / maxf(want, 0.1), ACCEL_EXP))


## Intelligent Driver Model: Beschleunigung hinter etwas, das gap entfernt mit other fährt.
func _idm(c: TrafficCar, gap: float, other: float, stand: float, headway := HEADWAY, brake := BRAKE) -> float:
	if gap == INF:
		return INF
	var a := c.data.accel
	var want := stand + maxf(0.0, c.v * headway + c.v * (c.v - other) / (2.0 * sqrt(a * brake)))
	return maxf(-BRAKE_HARD, a * (1.0 - pow(want / maxf(gap, 0.1), 2.0)))


## [Abstand, Tempo] des Vordermanns auf dem eigenen Weg.
func _leader(c: TrafficCar) -> Array:
	var best := INF
	var other: TrafficCar = null
	# Einem haltenden Paketboten folgt niemand: er zählt als Hindernis, an dem man vorbeifährt
	for o: TrafficCar in _on_lane.get(c.lane, []):
		if o != c and not o.is_parked() and (o.s > c.s or (o.s == c.s and o.id < c.id)) and o.s - c.s < best:
			best = o.s - c.s
			other = o
	var here := graph.lanes[c.lane]
	var rest := here.length - c.s
	# Wer schon abbiegt, steht mit dem Heck vielleicht noch auf unserem Weg
	if c.s < here.split:
		for n in here.siblings:
			for o: TrafficCar in _on_lane.get(n, []):
				if (o.s > c.s or (o.s == c.s and o.id < c.id)) and o.s - o.data.tail() < here.split and o.s - c.s < best:
					best = o.s - c.s
					other = o
	for n in here.next:
		for o: TrafficCar in _on_lane.get(n, []):
			if o != c and not o.is_parked() and o.s - o.data.tail() < maxf(0.5, graph.lanes[n].split) and rest + o.s < best:
				best = rest + o.s
				other = o
	# Reißverschluss: Wer vor uns in dieselbe Spur mündet, gehört schon zur Schlange
	if here.turn:
		for n in here.rivals:
			for o: TrafficCar in _on_lane.get(n, []):
				var gap := rest - (graph.lanes[n].length - o.s)
				if graph.lanes[n].turn and gap < best and (gap > 0.0 or (gap == 0.0 and o.id < c.id)):
					best = gap
					other = o
	for n in c.route:
		if best < INF or rest > 70.0:
			break
		var list: Array = _on_lane.get(n, [])
		var last: TrafficCar = null
		for i in range(list.size() - 1, -1, -1):
			if not list[i].is_parked():
				last = list[i]
				break
		if last != null and last != c:
			best = rest + last.s
			other = last
		rest += graph.lanes[n].length
	if other == null:
		return [INF, 0.0]
	var bend := 0.8 if graph.lanes[other.lane].uturn else 0.0      # im Wendekreis steht man enger, als der Weg lang ist
	return [best - other.data.tail() - c.data.nose() - bend, other.v]


# --- Kreuzungen -----------------------------------------------------------------------

## Die nächste Haltelinie auf dem Weg: [Spur davor, Weg über die Kreuzung, Strecke bis zur Linie].
func _next_line(c: TrafficCar) -> Array:
	var id := c.lane
	var rest := graph.lanes[id].length - c.s - c.data.nose()
	for n in c.route:
		var lane := graph.lanes[id]
		if not lane.turn and graph.lanes[n].turn:
			return [lane, graph.lanes[n], rest]
		if rest > 60.0:
			break
		id = n
		rest += graph.lanes[n].length
	return []


func _at_junction(c: TrafficCar, lead: Array) -> float:
	var line := _next_line(c)
	if line.is_empty():
		return INF
	var here: LaneGraph.Lane = line[0]
	var way: LaneGraph.Lane = line[1]
	var rest: float = line[2]
	if way.uturn and not c.data.can_turn_around and not way.id in c.claims:
		if c.still < LOOP_WAIT:
			return _idm(c, rest + 1.0, 0.0, GAP)
		_claim(c, way.id)
	# Einfahrten frei halten: davor stehen bleiben, wenn der Vordermann dahinter nicht weiterkommt
	if here.id == c.lane:
		for z in here.clear:
			var to_zone := z.x - c.s - c.data.nose()
			if to_zone > -0.5 and lead[0] < INF \
					and c.s + c.data.nose() + lead[0] + lead[1] * lead[1] / 3.0 < z.y + c.length() + GAP + 1.0:
				return _idm(c, to_zone + GAP * 0.5, 0.0, GAP)
	if way.uturn:
		return INF
	var stop := _idm(c, maxf(rest, 0.0) + GAP * 0.7, 0.0, GAP)
	if here.signal_group >= 0 and rest > -0.3 and not _is_green(c, here, rest):
		if way.id in c.claims:
			_give_back(c, way.id)
		c.still = 0.0                      # an der Ampel wird niemand ungeduldig
		c.halted = false
		return stop if rest < 60.0 else INF
	if way.id in c.claims:
		if c.v < 0.1 and rest > 0.5 and c.waited > 2.0:
			_give_back(c, way.id)          # kommt selbst nicht voran: anderen Platz machen
		return INF
	if rest > c.v * c.v / (2.0 * BRAKE) + c.v * 0.6 + 5.0:
		return INF
	# Der Reihe nach: Wer hinter einem Wartenden steht, belegt noch nichts
	if _someone_waits_ahead(c, here):
		return INF
	var dead := _is_dead(here)
	if (dead or here.rule == JunctionPlan.Rule.STOP) and not c.halted:
		c.halted = c.v < 0.15 and rest < 2.2
		c.halted_at = clock
		return stop
	if dead and clock - c.halted_at < LOOK_AROUND:
		return stop
	if _may_enter(c, way):
		_begging.erase(way.id)
		_claim(c, way.id)
		c.halted = false
		return INF
	if c.still > YIELD_MAX:
		_begging[way.id] = c.id            # der Nächste mit Vorfahrt lässt ihn hinein
		if c.still > REROUTE_AFTER and here.id == c.lane and here.next.size() > 1:
			_begging.erase(way.id)         # dort geht es nicht weiter: woanders lang
			c.still = YIELD_MAX * 0.5
			if c.errand == TrafficCar.Errand.COMING:
				var other_way := ErrandRoute.detour(graph, c.lane, c.stop_lane, c.data, c.route[0])
				if other_way.is_empty():
					return stop            # es gibt nur diesen Weg
				c.route = other_way
				return stop
			c.route.clear()
			_plan(c)
	return stop


## Darf er bei diesem Licht über die Linie? Nach dem Halten fährt jeder einen Moment später los.
func _is_green(c: TrafficCar, here: LaneGraph.Lane, rest: float) -> bool:
	var s := graph.signals.state(here.node, here.signal_group, signal_time)
	if s == SignalPlan.State.YELLOW:
		return rest < c.v * c.v / (2.0 * YELLOW_BRAKE)
	if s == SignalPlan.State.GREEN:
		return c.v > 0.5 or graph.signals.state(here.node, here.signal_group, signal_time - 0.3 - (c.id % 7) * 0.09) == s
	return SignalPlan.is_open(s)


## Ampel ohne Strom: Dort hält jeder und fährt, wenn er an der Reihe ist.
func _is_dead(here: LaneGraph.Lane) -> bool:
	return here.signal_group >= 0 and graph.signals.is_dark(here.node)


## An einer Kreuzung ohne Strom fährt zuerst, wer zuerst stand. Wer hinter der Kreuzung keinen Platz hat,
## hält die anderen nicht auf.
func _is_next(c: TrafficCar, way: LaneGraph.Lane) -> bool:
	for o in cars:
		if o == c or not o.halted or o.halted_at > c.halted_at or (o.halted_at == c.halted_at and o.id > c.id):
			continue
		var line := _next_line(o)
		if not line.is_empty() and (line[1] as LaneGraph.Lane).id in way.clashes and _has_room(o, line[1]):
			return false
	return true


func _someone_waits_ahead(c: TrafficCar, here: LaneGraph.Lane) -> bool:
	for id: int in [c.lane, here.id]:
		for o: TrafficCar in _on_lane.get(id, []):
			if o != c and not o.is_parked() and (id != c.lane or o.s > c.s) and (o.claims.is_empty() or (id == here.id and not o.route[0] in o.claims)):
				return true
	return false


func _may_enter(c: TrafficCar, way: LaneGraph.Lane) -> bool:
	for k in way.clashes:
		if _claimed.has(k) or (_begging.has(k) and c.still <= YIELD_MAX):
			return false
	if not _has_room(c, way):
		return false
	if c.still > YIELD_MAX:
		return true
	var clear_in := (way.length + c.length()) / 4.5 + 0.6
	if way.from >= 0 and _is_dead(graph.lanes[way.from]):
		return _is_next(c, way) and _no_player_comes(way, clear_in)
	var ahead := _with_priority(way)
	if ahead.is_empty():
		return true
	for o in cars:
		if o != c and (o.v > 0.4 or o.lane in ahead) and _reaches(o, ahead) < clear_in:
			return false
	return _no_player_comes(way, clear_in)


## Hinter der Kreuzung muss Platz sein
func _has_room(c: TrafficCar, way: LaneGraph.Lane) -> bool:
	var need := c.length() + GAP + 1.0
	for o: TrafficCar in _on_lane.get(way.id, []):
		need += o.length() + GAP
	var out: Array = _on_lane.get(way.next[0], [])
	if out.is_empty():
		return true
	var last: TrafficCar = out.back()
	return last.s - last.data.tail() >= need or last.v >= 3.0


func _no_player_comes(way: LaneGraph.Lane, clear_in: float) -> bool:
	for o in obstacles:
		if o.vehicle:
			var rel := way.center - o.pos
			var closing := o.vel.dot(rel.normalized())
			if rel.length() > 5.0 and closing > 2.0 and rel.length() / closing < clear_in:
				return false
	return true


## Wege mit Vorfahrt vor diesem; an der Ampel nur die, die gerade fahren dürfen.
func _with_priority(way: LaneGraph.Lane) -> PackedInt32Array:
	if way.from < 0 or graph.lanes[way.from].signal_group < 0:
		return way.yields
	var out := PackedInt32Array()
	for k in way.yields:
		var from := graph.lanes[graph.lanes[k].from]
		var s := graph.signals.state(from.node, from.signal_group, signal_time)
		if s != SignalPlan.State.RED and s != SignalPlan.State.RED_YELLOW:
			out.append(k)
	return out


## Überweg ohne Ampel: halten, solange jemand hinüberwill.
func _at_zebra(c: TrafficCar, dt: float) -> float:
	var rest := -c.s - c.data.nose()
	var waits := false
	var acc := INF
	for id: int in [c.lane] + Array(c.route):
		var lane := graph.lanes[id]
		for z in lane.zebras:
			var gap := rest + z.x
			if gap < -0.8 or gap > c.v * c.v / (2.0 * BRAKE) + c.v * 0.6 + 3.0 or waits:
				continue
			for o in obstacles:
				if o.walker and _wants_across(o, lane, z):
					waits = true
			if waits and c.zebra_wait < ZEBRA_PATIENCE:
				acc = _idm(c, maxf(gap, 0.0) + GAP * 0.6, 0.0, GAP)
		rest += lane.length
		if rest > 40.0:
			break
	c.zebra_wait = c.zebra_wait + dt if waits else 0.0
	return acc


## Steht er auf dem Überweg oder geht darauf zu?
func _wants_across(o: Obstacle, lane: LaneGraph.Lane, z: Vector2) -> bool:
	var mid := (z.x + z.y) * 0.5
	var p := lane.at(mid)
	var dir := lane.heading(mid)
	var rel := o.pos - p
	if absf(rel.y) > 2.5 or absf(rel.dot(dir) + mid - clampf(mid, 0.0, lane.length)) > (z.y - z.x) * 0.5 + 0.6:
		return false
	var side := rel.dot(dir.cross(Vector3.UP)) + lane.offset      # von der Straßenmitte aus, rechts +
	var half := lane.width * 0.5
	if absf(side) < half:
		return true
	return absf(side) < half + 1.6 and (o.vel.dot(dir.cross(Vector3.UP)) * signf(side) < -0.4 or absf(side) < half + 0.7)


## Sekunden, bis das Auto eine dieser Verbindungen erreicht.
func _reaches(o: TrafficCar, ways: PackedInt32Array) -> float:
	if o.lane in ways:
		return 0.0                         # im Kreisverkehr gerade an der Einfahrt
	var d := graph.lanes[o.lane].length - o.s
	for n in o.route:
		if n in ways:
			return maxf(0.0, d - o.data.nose()) / maxf(o.v, 2.0)
		d += graph.lanes[n].length
		if d > 90.0:
			break
	return INF


func _release_passed(c: TrafficCar) -> void:
	for i in range(c.claims.size() - 1, -1, -1):
		var k := c.claims[i]
		if k == c.lane or k in c.route:
			continue
		var d := c.s
		for b in c.back:
			if b == k:
				break
			d += graph.lanes[b].length
		if d > c.data.tail():
			_give_back(c, k)


func _claim(c: TrafficCar, k: int) -> void:
	c.claims.append(k)
	_claimed[k] = _claimed.get(k, 0) + 1


func _give_back(c: TrafficCar, k: int) -> void:
	c.claims.remove_at(c.claims.find(k))
	_release(k)


func _release(k: int) -> void:
	_claimed[k] = _claimed.get(k, 1) - 1
	if _claimed[k] <= 0:
		_claimed.erase(k)


# --- Hindernisse ----------------------------------------------------------------------

## Sucht das nächste Hindernis auf dem Weg (_hit_gap, _hit_speed) und wählt den Versatz, mit dem
## das Auto daran vorbeikommt.
func _obstacles_ahead(c: TrafficCar) -> bool:
	_hit_gap = INF
	_hit_parked = false
	var near: Array[Obstacle] = []
	for o in obstacles:
		var rel := o.pos - c.pos
		if absf(rel.y) < 3.0 and rel.length_squared() < (LOOK + 6.0) * (LOOK + 6.0) and rel.dot(c.fwd) > -c.length() - 3.0:
			near.append(o)
	for o in cars:
		if o != c and o.passing and o.fwd.dot(c.fwd) < 0.0 and o.pos.distance_squared_to(c.pos) < LOOK * LOOK:
			near.append(Obstacle.new(o.pos + o.fwd * -1.0, o.data.width * 0.5 + 0.2, o.fwd * o.v))
		elif o != c and o.is_parked() and o.pos.distance_squared_to(c.pos) < LOOK * LOOK:
			_add_parked(o, near)
	if near.is_empty():
		c.off_goal = 0.0
		c.passing = false
		return false
	var lane := graph.lanes[c.lane]
	var half := c.data.width * 0.5
	var right := maxf(0.0, lane.width * 0.5 - lane.offset - half - 0.05)
	var left := maxf(0.0, lane.offset - half - 0.1)
	if c.passing:
		left = lane.offset * 2.0 + right
	var bans := PackedVector2Array()       # verbotene Versätze
	var look := clampf(c.v * c.v / (2.0 * c.data.brake) + c.v * c.data.headway + 9.0, 12.0, LOOK)
	var a := c.path(graph, -c.data.tail())
	var d := -c.data.tail()
	while d < look:
		var b := c.path(graph, d + PROBE)
		var dir := (b - a).normalized()
		var side := dir.cross(Vector3.UP)
		for o in near:
			var q := o.pos - a
			var t := clampf(d / maxf(c.v, 3.0), 0.0, 1.4)
			var ahead := q.dot(dir)
			if ahead < 0.0 or ahead >= PROBE:
				continue
			var lateral := (q + o.vel * t).dot(side)
			var need := o.radius + half + SIDE_ROOM
			bans.append(Vector2(lateral - need, lateral + need))
			if c.passing:
				need = o.radius + half + 0.1
			if absf(lateral - c.off) < need - 0.08 and d + ahead > c.data.nose() - 1.2:
				var gap := maxf(0.0, d + ahead - c.data.nose() - o.radius)
				if gap < _hit_gap:
					_hit_gap = gap
					_hit_speed = o.vel.dot(dir)
					_hit_parked = o.parked
		a = b
		d += PROBE
	var goal := _free_offset(bans, left, right)
	if goal == INF:
		c.off_goal = c.off
	else:
		c.off_goal = goal
	if c.passing:
		if goal == 0.0 and absf(c.off) < 0.1:
			c.passing = false
		elif goal != INF and _hit_gap > 0.5:
			return false                   # schert gerade aus: langsam weiter
	return _hit_gap < INF


## Der haltende Paketbote als Reihe von Kreisen, so breit wie sein Wagen.
static func _add_parked(o: TrafficCar, near: Array[Obstacle]) -> void:
	var r := o.data.width * 0.5
	var x := o.data.nose() - r
	while x > -o.data.tail():
		var spot := Obstacle.new(o.pos + o.fwd * x, r)
		spot.parked = true
		near.append(spot)
		x -= r


## Kleinster Versatz zwischen -left und right, der kein Hindernis trifft (INF = keiner).
static func _free_offset(bans: PackedVector2Array, left: float, right: float) -> float:
	var tries := PackedFloat32Array([0.0])
	for b in bans:
		tries.append(b.x - 0.01)
		tries.append(b.y + 0.01)
	var best := INF
	for t in tries:
		if t < -left or t > right or absf(t) >= absf(best):
			continue
		var ok := true
		for b in bans:
			if t > b.x and t < b.y:
				ok = false
				break
		if ok:
			best = t
	return best


## Warten, hupen, vorbeifahren: Kein Auto steht für immer.
func _patience(c: TrafficCar, blocked: bool, dt: float) -> void:
	c.still = c.still + dt if c.v < 0.3 else 0.0
	if not (blocked and c.v < 0.5 and absf(_hit_speed) < 1.0):
		if c.v > 1.0 or not blocked:
			c.waited = maxf(0.0, c.waited - dt * 2.0)
		return
	if c.waited < HONK_AFTER and c.waited + dt >= HONK_AFTER:
		c.honk_in = 0.0
	c.waited += dt
	c.honk_in -= dt
	var polite := _hit_parked and c.waited < PASS_ANYWAY      # der Paketbote braucht eben einen Moment
	if c.waited >= HONK_AFTER and c.honk_in <= 0.0 and c.waited < 40.0 and not polite:
		c.honks += 1
		c.honk_in = rng.randf_range(3.5, 7.0)
	if c.waited > (PASS_PARKED if _hit_parked else PASS_AFTER) and not c.passing and _oncoming_free(c):
		c.passing = true


func _oncoming_free(c: TrafficCar) -> bool:
	var lane := graph.lanes[c.lane]
	var late := c.waited > PASS_ANYWAY
	if not late and (lane.turn or lane.length - c.s < _hit_gap + 22.0):
		return false
	for o in cars:
		var rel := o.pos - c.pos
		var ahead := rel.dot(c.fwd)
		if o != c and ahead > -4.0 and ahead < (PASS_CLEAR_LATE if late else PASS_CLEAR) and absf(rel.y) < 3.0 and o.fwd.dot(c.fwd) < -0.2 and (o.v > 0.3 or (ahead < 18.0 and not late)):
			return false
	for o in obstacles:
		if o.vehicle and o.vel.dot(c.fwd) < -2.0 and (o.pos - c.pos).dot(c.fwd) > 0.0 and o.pos.distance_to(c.pos) < PASS_CLEAR:
			return false
	return true


# --- Arbeitshalt ----------------------------------------------------------------------

## Müllwagen: ab und zu rechts ran, Warnblinker an, kurz stehen, weiter. Nur wo es niemanden lange
## aufhält: auf langsamen Straßen, weit weg von Kreuzungen, Einfahrten und Tunneln.
func _work(c: TrafficCar, dt: float) -> float:
	var here := graph.lanes[c.lane]
	if c.work_at < 0.0:
		c.work_in -= dt
		var stop := c.s + c.v * c.v / 2.4 + 4.0      # sanft bis zum Stand
		if c.work_in > 0.0 or c.passing or c.v < 2.0 or not _may_work(here, c, stop):
			return INF
		c.work_at = stop
	if here.turn or c.s > c.work_at + 3.0 or c.waited > 0.0:
		_end_work(c)                       # vorbeigerollt oder jemand steht im Weg: ein andermal
		return INF
	c.off_goal = maxf(0.0, here.width * 0.5 - here.offset - c.data.width * 0.5 - 0.05)
	if c.v < 0.1 and c.work_at - c.s < 2.5:
		_end_work(c)
		c.hazard = c.data.work_time        # hält ihn so lange fest und blinkt
		return 0.0
	return _idm(c, c.work_at - c.s + GAP, 0.0, GAP)


func _end_work(c: TrafficCar) -> void:
	c.work_at = -1.0
	c.work_in = c.data.work_every * rng.randf_range(0.75, 1.25)


func _may_work(here: LaneGraph.Lane, c: TrafficCar, stop: float) -> bool:
	if here.turn or here.dead_end or here.speed(stop) > WORK_SPEED:
		return false
	if stop < WORK_AFTER + c.data.tail() or stop > here.length - WORK_BEFORE:
		return false
	for z in here.clear + here.dark:
		if stop > z.x - WORK_AFTER and stop < z.y + WORK_AFTER:
			return false
	return true


# --- Auftrag --------------------------------------------------------------------------

## Der Paketbote: vor dem Ziel an den Rand ziehen, halten, warten bis dismiss().
func _run_errand(c: TrafficCar) -> float:
	if c.errand == TrafficCar.Errand.STOPPED:
		c.off_goal = c.off
		c.passing = false
		c.still = 0.0
		c.hazard = maxf(c.hazard, 0.5)     # Warnblinker, und hält ihn fest
		return 0.0
	if c.lane != c.stop_lane:
		if c.stop_lane not in c.route:
			dismiss(c)                     # vom Weg abgekommen
		return INF
	var rest := c.stop_s - c.s
	if rest < -3.0:
		dismiss(c)
		return INF
	var here := graph.lanes[c.lane]
	var stuck := c.waited > STOP_EARLY and rest < PULL_OVER and ErrandRoute.is_free(here, c.s, c.data)
	if stuck or (rest < 2.5 and c.v < 0.1):
		c.errand = TrafficCar.Errand.STOPPED
		c.hazard = 0.5
		return 0.0
	if rest < PULL_OVER and not c.passing and _hit_gap == INF:
		c.off_goal = maxf(0.0, here.width * 0.5 - here.offset - c.data.width * 0.5 - 0.05)
	return _idm(c, rest + GAP, 0.0, GAP)


## Ein Spielerfahrzeug hat das Auto gerammt: stehen bleiben und warnen.
func bump(c: TrafficCar) -> void:
	if c.hazard <= 0.0:
		c.honks += 1
	c.hazard = TrafficCar.HAZARD_TIME
	c.v = 0.0


# --- Weg ------------------------------------------------------------------------------

func _place(c: TrafficCar) -> void:
	var lane := graph.lanes[c.lane]
	c.fwd = lane.heading(c.s)
	c.pos = lane.at(c.s) + c.fwd.cross(Vector3.UP) * c.off


## Weg für die nächsten Spuren auswürfeln.
func _plan(c: TrafficCar) -> void:
	while c.route.size() < TrafficCar.AHEAD:
		c.route.append_array(choose(graph.lanes[c.route[-1] if not c.route.is_empty() else c.lane], c.data))


## Weg über die nächste Kreuzung: geradeaus und auf großen Straßen lieber, enge Straßen meiden.
func choose(lane: LaneGraph.Lane, data: CarData) -> PackedInt32Array:
	var ways := graph.ways(lane.id)
	if ways.size() == 1:
		return ways[0]
	var weights := PackedFloat32Array()
	for list in ways:
		var out := graph.lanes[list[-1]]
		var first := graph.lanes[list[0]]
		var way := graph.lanes[list[-2]] if list.size() > 1 else first
		var road: Dictionary = graph.net.roads[out.road]
		var w := 1.0
		if way.blink == 0:
			w *= 1.6
		if out.road == lane.road and out.id == lane.opposite:
			w *= 0.02                      # einmal um den Kreisel und zurück
		if road.get("main", false):
			w *= 1.6
		if road.get("surface", &"asphalt") == &"gravel":
			w *= 0.35
		if out.dead_end:
			w *= 0.5 if data.can_turn_around else 0.12
		if out.width < data.min_road_width:
			w = 0.0001
		weights.append(w)
	return ways[CarLooks.weighted(rng, weights)]
