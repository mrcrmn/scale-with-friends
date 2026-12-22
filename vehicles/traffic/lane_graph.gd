class_name LaneGraph
extends RefCounted
## Fahrspuren zum Straßennetz, ohne Szene: je Straßenabschnitt eine Spur pro Richtung (rechts der
## Mitte), vor großen Kreuzungen dazu die Abbiegespur, auf der Kreuzung ein Weg für jede erlaubte
## Richtung, im Kreisverkehr die Fahrbahn rundherum, an Sackgassen eine Wendeschleife. Entsteht nur
## aus RoadNetwork und JunctionPlan (Breiten, Haltelinien, Vorfahrt, Tempo) und passt sich deshalb
## jeder neuen Karte an. Höhen kommen aus dem Straßenprofil, nie aus dem Gelände darunter.

const STEP := 2.0              ## Abstand der Spurpunkte
const LAWFUL := 0.92           ## so viel vom Tempolimit fährt der Durchschnitt (CarData.pace streut darum)
const TURN_SPEED := 6.0        ## höchstens beim Abbiegen
const UTURN_SPEED := 2.4
const MINOR_END := 5.0         ## Tempo an der Wartelinie
const STOP_END := 2.5          ## an der Stopplinie
const QUIET_END := 6.0         ## rechts vor links
const SIDE_GRIP := 2.6         ## m/s² in Kurven
const BRAKE := 2.0             ## m/s² beim Anbremsen von Kurven
const LOOP_LENGTH := 4.0       ## Sackgasse: Ausschwenken vor dem Wendekreis
const COVER := 2.5             ## Rasterweite für covers()
const CLASH := 2.3             ## näher dürfen sich zwei Abbiegewege nicht kommen
const BODY := 2.2              ## Abstand der Mittelachsen, ab dem sich zwei Autos nicht berühren
const APART := 2.9             ## ab diesem Abstand stören sich zwei Autos nebeneinander nicht
const PASSING_ROOM := 2.7      ## so viel Abstand hält ein Abbieger zur Mitte wartender Autos
const RING_TURN := 0.6         ## Winkel zwischen Zufahrt und Einfädeln im Kreisverkehr

class Lane:
	var id := 0
	var points := PackedVector3Array()
	var step := STEP
	var length := 0.0
	var limit := PackedFloat32Array()      ## Tempo je Punkt, Kurven sind schon angebremst
	var next := PackedInt32Array()
	var road := -1
	var sign := 1                          ## 1 = mit der Bogenlänge der Straße, -1 = dagegen
	var from_s := 0.0                      ## Bereich auf der Straße (from_s < to_s)
	var to_s := 0.0
	var width := 7.0                       ## Breite der Straße
	var offset := 1.75                     ## Abstand der Spur von der Mitte
	var opposite := -1
	var dead_end := false                  ## endet in einer Sackgasse
	var clear := PackedVector2Array()      ## freizuhaltende Abschnitte (Einfahrten)
	var dark := PackedVector2Array()       ## Tunnel: Licht an
	var node := -1                         ## Kreuzung am Ende der Spur, bei Verbindungen die eigene
	var rule := JunctionPlan.Rule.FREE     ## Vorfahrt an ihrem Ende
	var signal_group := -1                 ## Ampel (Gruppe im SignalPlan)
	var approach := false                  ## Abbiege- oder Geradeausspur vor der Kreuzung
	var split := 0.0                       ## bis hier liegt sie noch zu dicht neben ihren Nachbarn
	var siblings := PackedInt32Array()     ## Spuren, die an derselben Stelle abzweigen
	var rivals := PackedInt32Array()       ## Spuren, die in dieselbe Spur münden
	var zebras := PackedVector2Array()     ## Überwege ohne Ampel (von–bis auf der Spur)
	# nur Verbindungen
	var turn := false
	var uturn := false
	var blink := 0                         ## -1 links, 1 rechts
	var from := -1                         ## Spur, von der sie abgeht
	var arm := -1                          ## Arm der Kreuzung, aus dem sie kommt (JunctionPlan)
	var ring := false                      ## Fahrbahn des Kreisverkehrs
	var center := Vector3.ZERO             ## Mitte der Kreuzung
	var clashes := PackedInt32Array()      ## Verbindungen, die diesen Weg kreuzen
	var yields := PackedInt32Array()       ## davon die mit Vorfahrt

	func at(s: float) -> Vector3:
		var f := clampf(s / step, 0.0, points.size() - 1.0)
		var k := mini(int(f), points.size() - 2)
		return points[k].lerp(points[k + 1], f - k)

	func heading(s: float) -> Vector3:
		var f := clampf(s / step, 0.0, points.size() - 1.0)
		var k := mini(int(f), points.size() - 2)
		return (points[k + 1] - points[k]).normalized()

	func speed(s: float) -> float:
		var f := clampf(s / step, 0.0, limit.size() - 1.0)
		var k := mini(int(f), limit.size() - 2)
		return lerpf(limit[k], limit[k + 1], f - k)

var net: RoadNetwork
var plan: JunctionPlan
var signals: SignalPlan
var lift := 0.0                ## Fahrbahn über dem Straßenprofil
var lanes: Array[Lane] = []
var _ways := {}                ## Spur → alle Wege bis zur nächsten Straße (für ways)
var _cover := {}               ## Rasterzellen, durch die Spuren laufen (für covers)


func _init(roads: RoadNetwork, surface_lift := 0.0, junctions: JunctionPlan = null, lights: SignalPlan = null) -> void:
	net = roads
	lift = surface_lift
	plan = junctions if junctions else JunctionPlan.new(net)
	signals = lights if lights else SignalPlan.new(plan)
	var arms := {}                         # Kreuzung → {Arm → {"in" (Spuren zur Kreuzung), "out"}}
	for ri in net.roads.size():
		_add_road(ri, arms)
	for ji: int in arms:
		var n := plan.nodes[ji]
		if n.kind == JunctionPlan.Kind.RING:
			_connect_ring(n, arms[ji])
		else:
			_connect(n, arms[ji])
	_neighbours()


# --- Aufbau ---------------------------------------------------------------------------

## Teilt eine Straße an ihren Kreuzungen in Abschnitte mit je einer Spur pro Richtung.
func _add_road(ri: int, arms: Dictionary) -> void:
	var r: Dictionary = net.roads[ri]
	var marks: Array = [{"s": 0.0, "node": null}]
	for e: Array in plan.marks(ri):
		marks.append({"s": e[0], "node": e[1]})
	marks.append({"s": r.length, "node": null})
	for i in marks.size() - 1:
		var a: Dictionary = marks[i]
		var b: Dictionary = marks[i + 1]
		var start: JunctionPlan.Arm = a.node.arm(ri, 1) if a.node else null
		var end: JunctionPlan.Arm = b.node.arm(ri, -1) if b.node else null
		if (a.node and start == null) or (b.node and end == null) or b.s - a.s < 1.0:
			continue                       # kurzer Rest hinter einer Kreuzung
		var fwd := _section(ri, 1, a.s, b.s, start, end)
		var bwd := _section(ri, -1, b.s, a.s, end, start)
		fwd[0].opposite = bwd[0].id
		bwd[0].opposite = fwd[0].id
		for e: Array in [[a, start, bwd, fwd], [b, end, fwd, bwd]]:
			if e[0].node == null:
				var last: Lane = e[2][0]
				last.dead_end = true
				_add_loop(last, e[3][0])
				continue
			var n: JunctionPlan.Crossing = e[0].node
			if not arms.has(n.id):
				arms[n.id] = {}
			arms[n.id][n.arms.find(e[1])] = {"in": e[2].slice(1) if e[2].size() > 1 else e[2], "out": e[3][0]}


## Spuren einer Richtung von Kreuzung oder Straßenende from bis to: [Spur] oder, wenn es vor to eine
## Abbiegespur gibt, [Spur, rechte Spur, Abbiegespur].
func _section(ri: int, sign: int, from: float, to: float, start: JunctionPlan.Arm, end: JunctionPlan.Arm) -> Array[Lane]:
	var r: Dictionary = net.roads[ri]
	var a := from + sign * (start.leave if start else _loop_room(r))
	var b := to - sign * (end.stop if end else _loop_room(r))
	if (b - a) * sign < 1.0:
		# Kurzes Stück zwischen zwei Kreuzungen
		var mid := (a + b) * 0.5
		a = mid - sign * 0.6
		b = mid + sign * 0.6
	var out: Array[Lane] = []
	if end and end.has_pocket():
		var fork := to - sign * (end.store + end.taper)
		if (fork - a) * sign < 2.0:
			fork = a + sign * 2.0
		out.append(_road_lane(ri, a, fork, sign))
		for middle in [false, true]:
			var lane := _road_lane(ri, fork, b, sign, middle)
			lane.approach = true
			if middle:
				lane.width = JunctionPlan.TURN_LANE
				lane.offset = 0.0
			else:
				lane.width = end.half * 2.0
				lane.offset = plan.lane_offset(ri, b)
			out[0].next.append(lane.id)
			out.append(lane)
	else:
		out.append(_road_lane(ri, a, b, sign))
	for lane in out:
		if end and (lane.approach or out.size() == 1):
			_end_of(lane, end)
		_brake_ahead(lane)
		for arm: JunctionPlan.Arm in [start, end]:
			if arm and arm.cross != Vector2.ZERO and plan.kind_of(arm) != JunctionPlan.Kind.SIGNAL:
				var x := (arm.at(arm.cross.x) - (lane.from_s if sign > 0 else lane.to_s)) * sign
				var y := (arm.at(arm.cross.y) - (lane.from_s if sign > 0 else lane.to_s)) * sign
				if minf(x, y) > -3.5 and maxf(x, y) < lane.length + 4.5:
					lane.zebras.append(Vector2(minf(x, y), maxf(x, y)))
	if out.size() > 1:
		# Die Straße davor bremst schon für die langsamere der beiden Spuren mit
		out[0].limit[-1] = minf(out[0].limit[-1], maxf(out[1].limit[0], out[2].limit[0]))
		_brake_ahead(out[0])
	return out


## Kreuzung, Vorfahrt und Tempo am Ende einer Spur.
func _end_of(lane: Lane, arm: JunctionPlan.Arm) -> void:
	var n: JunctionPlan.Crossing = plan.node_of(arm)
	lane.node = n.id
	lane.rule = arm.rule
	var top := INF
	match n.kind:
		JunctionPlan.Kind.RIGHT_FIRST:
			top = QUIET_END
		JunctionPlan.Kind.RING:
			top = MINOR_END
		JunctionPlan.Kind.SIGNAL:
			lane.signal_group = signals.group_of(n.id, n.arms.find(arm), lane.approach and lane.offset == 0.0)
		JunctionPlan.Kind.PRIORITY:
			top = {JunctionPlan.Rule.YIELD: MINOR_END, JunctionPlan.Rule.STOP: STOP_END}.get(arm.rule, INF)
	lane.limit[-1] = minf(lane.limit[-1], top)


## Wer zweigt an derselben Stelle ab, wer mündet in dieselbe Spur? Das zählt beim Hinterherfahren.
func _neighbours() -> void:
	var into := {}
	for lane in lanes:
		for n in lane.next:
			for m in lane.next:
				if m == n or m in lanes[n].siblings:
					continue
				lanes[n].siblings.append(m)
				var s := 0.0
				while s < lanes[n].length and lanes[n].at(s).distance_to(lanes[m].at(s)) < APART:
					s += 1.0
				lanes[n].split = maxf(lanes[n].split, s)
			if not into.has(n):
				into[n] = PackedInt32Array()
			for o: int in into[n]:
				lanes[o].rivals.append(lane.id)
				lane.rivals.append(o)
			into[n].append(lane.id)


func _loop_room(r: Dictionary) -> float:
	return LOOP_LENGTH + _loop_radius(r) + 1.0


static func _loop_radius(r: Dictionary) -> float:
	return clampf(r.half, 2.6, 3.5)


## Spur rechts der Mitte von s0 nach s1 in Fahrtrichtung sign (middle: Abbiegespur in der Mitte).
func _road_lane(ri: int, s0: float, s1: float, sign: int, middle := false) -> Lane:
	var r: Dictionary = net.roads[ri]
	var lane := Lane.new()
	lane.road = ri
	lane.sign = sign
	lane.from_s = minf(s0, s1)
	lane.to_s = maxf(s0, s1)
	lane.width = r.width
	lane.offset = r.width * 0.25
	_shape(lane, _along(ri, s0, s1, middle))
	_speeds(lane, 100.0)
	for i in lane.limit.size():
		var s := lerpf(s0, s1, float(i) / (lane.limit.size() - 1))
		lane.limit[i] = minf(lane.limit[i], plan.limit_at(ri, s) / 3.6 * LAWFUL)
	_brake_ahead(lane)
	for sp: Dictionary in r.get("spans", []):
		if sp.kind == &"tunnel":
			lane.dark.append(Vector2(sp.from - s0, sp.to - s0) if sign > 0 else Vector2(s0 - sp.to, s0 - sp.from))
	_append(lane)
	return lane


## Punkte auf der Spur von Bogenlänge a nach b.
func _along(ri: int, a: float, b: float, middle := false) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := maxi(2, int(ceil(absf(b - a) / STEP)) + 1)
	# Fängt die Abbiegespur erst mitten in der Aufweitung an, führt ein kurzer Schwenk hinüber
	var late := middle and plan.pocket_at(ri, a) > 0.01
	for i in n:
		var s := lerpf(a, b, float(i) / (n - 1))
		var d := net.direction_at(ri, s) * signf(b - a)
		var x := plan.lane_offset(ri, s, middle)
		if late:
			x = lerpf(plan.lane_offset(ri, s), x, smoothstep(0.0, 9.0, absf(s - a)))
		var p := net.point_at(ri, s) + Vector2(-d.y, d.x) * x
		out.append(Vector3(p.x, net.height_on(ri, s) + lift, p.y))
	return out


## Punkte gleichmäßig neu verteilen, dann ist „Punkt nach s Metern“ eine einfache Rechnung.
func _shape(lane: Lane, raw: PackedVector3Array) -> void:
	var total := 0.0
	for i in range(1, raw.size()):
		total += raw[i].distance_to(raw[i - 1])
	var n := maxi(2, int(round(total / (STEP * 0.5 if lane.turn else STEP))) + 1)
	lane.length = total
	lane.step = total / (n - 1)
	var out := PackedVector3Array([raw[0]])
	var i := 1
	var run := 0.0
	for k in range(1, n - 1):
		var want := lane.step * k
		while i < raw.size() - 1 and run + raw[i].distance_to(raw[i - 1]) < want:
			run += raw[i].distance_to(raw[i - 1])
			i += 1
		out.append(raw[i - 1].lerp(raw[i], (want - run) / maxf(raw[i].distance_to(raw[i - 1]), 0.001)))
	out.append(raw[raw.size() - 1])
	lane.points = out


## Tempo je Punkt: erlaubt sind top und, was die Kurve hergibt.
func _speeds(lane: Lane, top: float) -> void:
	var n := lane.points.size()
	lane.limit.resize(n)
	for i in n:
		var w := 3 if lane.turn else 2
		var a := lane.points[maxi(i - w, 0)]
		var b := lane.points[i]
		var c := lane.points[mini(i + w, n - 1)]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var bc := Vector2(c.x - b.x, c.z - b.z)
		var bend := absf(ab.angle_to(bc)) if ab.length() > 0.1 and bc.length() > 0.1 else 0.0
		var radius := (ab.length() + bc.length()) * 0.5 / maxf(bend, 0.0001)
		lane.limit[i] = minf(top, sqrt(SIDE_GRIP * radius))
	_brake_ahead(lane)


## Vor langsamen Stellen rechtzeitig bremsen.
static func _brake_ahead(lane: Lane) -> void:
	for i in range(lane.limit.size() - 2, -1, -1):
		var v := lane.limit[i + 1]
		lane.limit[i] = minf(lane.limit[i], sqrt(v * v + 2.0 * BRAKE * lane.step))


func _append(lane: Lane) -> void:
	lane.id = lanes.size()
	lanes.append(lane)


func _link(a: Lane, b: Lane, points: PackedVector3Array, top: float) -> Lane:
	var c := Lane.new()
	c.turn = true
	c.road = b.road
	c.sign = b.sign
	c.width = minf(a.width, b.width)
	c.offset = c.width * 0.25
	c.from = a.id
	_shape(c, points)
	_speeds(c, top)
	_append(c)
	a.next.append(c.id)
	c.next.append(b.id)
	return c


## Wendeschleife am Straßenende: rechts ausschwenken, im Kreis herum, zurück auf die andere Spur.
func _add_loop(a: Lane, b: Lane) -> void:
	var r: Dictionary = net.roads[a.road]
	var radius := _loop_radius(r)
	var end_s: float = a.to_s if a.sign > 0 else a.from_s
	var offset := plan.lane_offset(a.road, end_s)
	var start := a.points[a.points.size() - 1]
	var fwd := a.heading(a.length)
	var right := fwd.cross(Vector3.UP).normalized()
	fwd = Vector3.UP.cross(right)
	var pts := PackedVector3Array()
	for i in 6:
		pts.append(Vector3(lerpf(offset, radius, smoothstep(0.0, 1.0, i / 6.0)), 0.0, LOOP_LENGTH * i / 6.0))
	for i in 13:
		var w := PI * i / 12.0
		pts.append(Vector3(cos(w) * radius, 0.0, LOOP_LENGTH + sin(w) * radius))
	for i in range(5, -1, -1):
		pts.append(Vector3(-lerpf(offset, radius, smoothstep(0.0, 1.0, i / 6.0)), 0.0, LOOP_LENGTH * i / 6.0))
	var mid := start - right * offset
	for i in pts.size():
		var p := mid + right * pts[i].x + fwd * pts[i].z
		p.y = net.height_on(a.road, clampf(end_s + a.sign * pts[i].z, 0.0, r.length)) + lift
		pts[i] = p
	pts[-1] = b.points[0]
	var c := _link(a, b, pts, UTURN_SPEED)
	c.uturn = true
	c.blink = -1
	c.center = mid + fwd * LOOP_LENGTH


## Verbindungen einer Kreuzung samt Vorfahrt.
func _connect(n: JunctionPlan.Crossing, arms: Dictionary) -> void:
	var made: Array[Lane] = []
	for i: int in arms:
		var a := n.arms[i]
		var others: Array = []
		var sharp: Array = []
		for k: int in arms:
			if k != i:
				# Spitzkehre: nur, wenn es keinen anderen Weg gibt
				(sharp if absf(JunctionPlan.turn_angle(a, n.arms[k])) > deg_to_rad(150.0) and arms.size() > 2 else others).append(k)
		for k: int in (sharp if others.is_empty() else others):
			var name := JunctionPlan.turn_name(a, n.arms[k])
			for lane: Lane in arms[i]["in"]:
				if arms[i]["in"].size() == 1 or (name == &"left") == (lane.offset == 0.0):
					made.append(_turn(n, i, k, lane, arms[k], name))
	for c in made:
		for o in made:
			if o.from == c.from or o.arm == c.arm or not _clash(c, o):
				continue
			c.clashes.append(o.id)
			if _gives_way(n, c, o):
				c.yields.append(o.id)


## Muss c auf o warten? Reihenfolge: Vorfahrtstraße, dann geradeaus vor rechts vor links; ohne
## Schilder kommt zuerst, wer von rechts kommt.
func _gives_way(n: JunctionPlan.Crossing, c: Lane, o: Lane) -> bool:
	var a := n.arms[c.arm]
	var b := n.arms[o.arm]
	if n.kind == JunctionPlan.Kind.LINK:
		return false
	if n.kind == JunctionPlan.Kind.RIGHT_FIRST:
		var from := JunctionPlan.turn_angle(a, b)
		if absf(from) > deg_to_rad(28.0):
			return from > 0.0
	elif a.host != b.host:
		return b.host
	return _order(c) > _order(o)


static func _order(c: Lane) -> int:
	return 0 if c.blink == 0 else (1 if c.blink > 0 else 2)


func _turn(n: JunctionPlan.Crossing, from: int, to: int, a: Lane, target: Dictionary, name: StringName) -> Lane:
	var b: Lane = target.out
	var pts: PackedVector3Array
	var straight := a.road == b.road and a.sign == b.sign
	if straight:
		pts = _along(a.road, a.to_s if a.sign > 0 else a.from_s, b.from_s if a.sign > 0 else b.to_s)
	else:
		# Links so weit wie möglich, ohne dem Wartenden dort durchs Auto zu fahren
		var best := -1.0
		for radius: float in [plan.corner_radius(n) + 2.0] if name == &"right" else [13.0, 11.0, 9.0, 7.5, 6.0, 4.5]:
			var path := _curve(a.points[-1], a.heading(a.length), b.points[0], b.heading(0.0), radius)
			var room := _room_beside(path, target["in"])
			if room > best + 0.05:
				best = room
				pts = path
			if room > PASSING_ROOM:
				break
		for i in pts.size():
			var p := pts[i]
			p.y = _height_between(n, a.road, b.road, p)
			pts[i] = p
	var link := n.kind == JunctionPlan.Kind.LINK
	var c := _link(a, b, pts, 30.0 if straight or link else TURN_SPEED)
	if straight or link:
		for i in c.limit.size():
			c.limit[i] = minf(c.limit[i], minf(plan.limit_at(a.road, a.to_s if a.sign > 0 else a.from_s), plan.limit_at(b.road, b.from_s if b.sign > 0 else b.to_s)) / 3.6 * LAWFUL)
	c.center = Vector3(n.pos.x, n.height + lift, n.pos.y)
	c.node = n.id
	c.arm = from
	if name != &"ahead":
		c.blink = 1 if name == &"right" else -1
	return c


## Kleinster Abstand eines Weges zu den Autos, die am Ende dieser Spuren warten.
static func _room_beside(path: PackedVector3Array, waiting: Array) -> float:
	var best := INF
	for lane: Lane in waiting:
		var s := lane.length
		while s > maxf(0.0, lane.length - 9.0):
			var q := lane.at(s)
			for p in path:
				best = minf(best, Vector2(p.x - q.x, p.z - q.z).length())
			s -= 1.0
	return best


## Weg von p0 (Richtung d0) nach p3 (Richtung d3): gerade, Bogen mit höchstens diesem Radius, gerade.
static func _curve(p0: Vector3, d0: Vector3, p3: Vector3, d3: Vector3, radius: float) -> PackedVector3Array:
	var u := Vector2(d0.x, d0.z).normalized()
	var v := Vector2(d3.x, d3.z).normalized()
	var a := Vector2(p0.x, p0.z)
	var b := Vector2(p3.x, p3.z)
	var w := u.angle_to(v)
	if absf(w) > 0.35:
		var hit: Variant = Geometry2D.line_intersects_line(a, u, b, v)
		if hit != null:
			var la: float = (hit - a).dot(u)
			var lb: float = (b - hit).dot(v)
			if la > 0.5 and lb > 0.5:
				var leg := minf(minf(la, lb), radius * tan(absf(w) * 0.5))
				a = hit - u * leg
				b = hit + v * leg
	var k := a.distance_to(b) * 0.39
	var out := PackedVector3Array([p0])
	for i in 13:
		var q := a.bezier_interpolate(a + u * k, b - v * k, b, i / 12.0)
		if Vector2(out[-1].x, out[-1].z).distance_to(q) > 0.05:
			out.append(Vector3(q.x, 0.0, q.y))
	if Vector2(p3.x, p3.z).distance_to(b) > 0.05:
		out.append(p3)
	else:
		out[-1] = p3
	return out


## Kreisverkehr: Fahrbahn gegen den Uhrzeigersinn, je Arm eine Einfahrt und eine Ausfahrt. Wer
## hineinfährt, wartet auf alle, die an seiner Einfahrt vorbeikommen.
func _connect_ring(n: JunctionPlan.Crossing, arms: Dictionary) -> void:
	var order: Array = arms.keys()
	order.sort_custom(func(x: int, y: int) -> bool: return n.arms[x].dir.angle() > n.arms[y].dir.angle())
	var passes: Array[Lane] = []
	var betweens: Array[Lane] = []
	for i in order.size():
		var here := n.arms[order[i]].dir.angle()
		var next := n.arms[order[(i + 1) % order.size()]].dir.angle()
		passes.append(_ring_lane(n, order[i], here + RING_TURN, here - RING_TURN))
		betweens.append(_ring_lane(n, order[i], here - RING_TURN, here - fposmod(here - next, TAU) + RING_TURN))
	for i in order.size():
		var k: int = order[i]
		var before := betweens[(i + order.size() - 1) % order.size()]
		passes[i].next.append(betweens[i].id)
		before.next.append(passes[i].id)
		# Hinein
		var li: Lane = arms[k]["in"][0]
		var entry := _ring_link(n, k, li.points[-1], li.heading(li.length), betweens[i].points[0], betweens[i].heading(0.0))
		entry.from = li.id
		entry.clashes.append(passes[i].id)
		entry.yields.append(passes[i].id)
		entry.center = betweens[i].points[0]
		li.next.append(entry.id)
		entry.next.append(betweens[i].id)
		# Hinaus
		var lo: Lane = arms[k].out
		var exit := _ring_link(n, k, passes[i].points[0], passes[i].heading(0.0), lo.points[0], lo.heading(0.0))
		exit.from = before.id
		exit.blink = 1
		before.next.append(exit.id)
		exit.next.append(lo.id)


func _ring_lane(n: JunctionPlan.Crossing, arm: int, from: float, to: float) -> Lane:
	var pts := PackedVector3Array()
	var steps := maxi(3, ceili((from - to) * JunctionPlan.RING_LANE))
	for i in steps + 1:
		var p := n.pos + Vector2.from_angle(lerpf(from, to, float(i) / steps)) * JunctionPlan.RING_LANE
		pts.append(Vector3(p.x, plan.height_near(n, p) + lift, p.y))
	var c := _ring_piece(n, arm, pts)
	c.ring = true
	return c


func _ring_link(n: JunctionPlan.Crossing, arm: int, p0: Vector3, d0: Vector3, p3: Vector3, d3: Vector3) -> Lane:
	var k := p0.distance_to(p3) * 0.36
	var pts := PackedVector3Array()
	for i in 13:
		pts.append(p0.bezier_interpolate(p0 + d0 * k, p3 - d3 * k, p3, i / 12.0))
	return _ring_piece(n, arm, pts)


func _ring_piece(n: JunctionPlan.Crossing, arm: int, pts: PackedVector3Array) -> Lane:
	var c := Lane.new()
	c.turn = true
	c.road = n.arms[arm].road
	c.sign = n.arms[arm].side
	c.width = 6.0
	c.offset = 2.4
	c.node = n.id
	c.arm = arm
	c.center = Vector3(n.pos.x, n.height + lift, n.pos.y)
	_shape(c, pts)
	_speeds(c, TURN_SPEED)
	_append(c)
	return c


## Höhe auf der Kreuzungsfläche: die nähere der beiden Straßen zählt mehr.
func _height_between(n: JunctionPlan.Crossing, ra: int, rb: int, p: Vector3) -> float:
	var sum := 0.0
	var weights := 0.0
	for ri in [ra, rb]:
		var mid: float = net.nearest_on(ri, n.pos).s
		var dir := net.direction_at(ri, mid)
		var rel: Vector2 = Vector2(p.x, p.z) - n.pos
		var s := clampf(mid + rel.dot(dir), 0.0, net.roads[ri].length)
		var w := 1.0 / (0.3 + Vector2(p.x, p.z).distance_squared_to(net.point_at(ri, s)))
		sum += net.height_on(ri, s) * w
		weights += w
	return sum / weights + lift


## Kommen sich zwei Wege durch die Kreuzung zu nahe?
static func _clash(a: Lane, b: Lane) -> bool:
	if a.next[0] == b.next[0]:
		return true
	for p in a.points:
		for q in b.points:
			if p.distance_squared_to(q) < CLASH * CLASH:
				return true
	if a.blink == 0 and b.blink == 0:
		return false
	# Das Heck schneidet Kurven: Mittelachsen zweier Autos auf ihren Wegen vergleichen
	var ours := _axes(a)
	var theirs := _axes(b)
	for i in range(0, ours.size(), 2):
		for k in range(0, theirs.size(), 2):
			var near := Geometry2D.get_closest_points_between_segments(ours[i], ours[i + 1], theirs[k], theirs[k + 1])
			if near[0].distance_squared_to(near[1]) < BODY * BODY:
				return true
	return false


## Mittelachsen eines Autos (Nase, Heck) bei der Fahrt über diesen Weg.
static func _axes(a: Lane) -> PackedVector2Array:
	var out := PackedVector2Array()
	var s := 1.0
	while s < a.length + 3.0:
		var front := _flat(a.at(minf(s, a.length)) + a.heading(a.length) * maxf(0.0, s - a.length))
		var rear := _flat(a.at(maxf(s - 2.9, 0.0)) - a.heading(0.0) * maxf(0.0, 2.9 - s))
		var dir := (front - rear).normalized()
		out.append(front + dir * 0.8)
		out.append(front - dir * 4.6)
		s += 1.0
	return out


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


# --- Abfragen -------------------------------------------------------------------------

## Alle Wege von einer Spur bis zur nächsten Straße, jeder als Folge von Spuren (Abbiegespur,
## Weg über die Kreuzung, Straße dahinter).
func ways(id: int) -> Array[PackedInt32Array]:
	if not _ways.has(id):
		var out: Array[PackedInt32Array] = []
		_collect(id, PackedInt32Array(), out)
		_ways[id] = out
	return _ways[id]


func _collect(id: int, path: PackedInt32Array, out: Array[PackedInt32Array]) -> void:
	for n in lanes[id].next:
		if n in path:
			continue
		var longer := path.duplicate()
		longer.append(n)
		if lanes[n].turn or lanes[n].approach:
			_collect(n, longer, out)
		else:
			out.append(longer)


## Spuren, die an einem Ort vorbeiführen: Array von [Spur, s]. reach = Abstand zur Straßenmitte.
func passing(p: Vector3, reach: float) -> Array:
	var out := []
	for ri in net.roads.size():
		var hit := net.nearest_on(ri, Vector2(p.x, p.z))
		if hit.dist > reach or absf(net.height_on(ri, hit.s) - p.y) > 4.0:
			continue
		for lane in lanes:
			if lane.road == ri and not lane.turn and hit.s >= lane.from_s - 1.0 and hit.s <= lane.to_s + 1.0:
				out.append([lane.id, clampf(hit.s - lane.from_s if lane.sign > 0 else lane.to_s - hit.s, 0.0, lane.length)])
	return out


## Liegt der Punkt auf oder dicht neben einer Spur? Grob (Raster von COVER Metern), aber mit Höhe:
## Unter einer Brücke zählt nur die untere Straße.
func covers(p: Vector3) -> bool:
	if _cover.is_empty():
		for lane in lanes:
			for q in lane.points:
				_cover[Vector3i((q / COVER).floor())] = true
	var k := Vector3i((p / COVER).floor())
	for x in [0, -1, 1]:
		for z in [0, -1, 1]:
			for y in [0, -1, 1]:
				if _cover.has(k + Vector3i(x, y, z)):
					return true
	return false


## Einfahrt freihalten: Dort bleibt im Stau niemand stehen.
func keep_clear(p: Vector3, half: float, reach := 14.0) -> void:
	for e: Array in passing(p, reach):
		lanes[e[0]].clear.append(Vector2(e[1] - half, e[1] + half))
