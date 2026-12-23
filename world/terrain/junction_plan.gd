class_name JunctionPlan
extends RefCounted
## Regeln und Maße aller Kreuzungen, ohne Nodes und nur aus RoadNetwork und TownPlan, deshalb auf
## Host und Gast gleich. Je Kreuzung: Art (Übergang, rechts vor links, Vorfahrtstraße, Ampel,
## Kreisverkehr), Arme mit Vorfahrt, Halt- und Wartelinien, Abbiegespuren, Überwege und die runden
## Ecken. Dazu je Straße die Aufweitungen (half_width), erlaubte Tempi (limit_at) und alle
## Fahrbahnmarkierungen (lines). LaneGraph legt darauf die Spuren, SignPlan die Schilder,
## SignalPlan die Ampelphasen, RoadBuilder baut die Fahrbahn.
##
## Abstände d eines Arms zählen ab der Kreuzungsmitte entlang der Straße, x quer dazu (> 0 = rechts
## für den, der auf die Kreuzung zufährt). Auf der Straße gilt s = arm.s + side · d und
## Versatz o = side · x, o > 0 = links in Fahrtrichtung wie beim Straßenbau.

enum Kind { LINK, RIGHT_FIRST, PRIORITY, SIGNAL, RING }
enum Rule { FREE, MAJOR, YIELD, STOP }
enum Line { CENTER, LANE, EDGE, HATCH, STOP, YIELD, ARROW, CROSSING, WORD }

const LANE := 3.25                 ## Fahrstreifen an Aufweitungen (schmalere Straßen: 3 m)
const LANE_MIN := 3.0
const TURN_LANE := 3.0             ## Abbiegespur in der Mitte
const STORE := 14.0                ## Stauraum vor der Haltelinie
const STORE_MIN := 9.0
const TAPER := 18.0                ## Verziehung im Ort
const TAPER_COUNTRY := 28.0
const TAPER_MIN := 12.0
const ZEBRA := 2.6                 ## Breite eines Überwegs
const SIGNAL_GAP := 100.0          ## so weit liegen zwei Ampeln mindestens auseinander
const ROOM := 60.0                 ## so viel freie Strecke braucht jeder Arm der Hauptstraße einer Ampel
const RING_R := 13.0               ## Außenkante des Kreisverkehrs
const RING_ISLAND := 6.6           ## Bord der Mittelinsel
const RING_LANE := 9.8             ## Fahrlinie
const RING_FILLET := 8.0
const RING_ROOM := 17.5            ## so viel Platz braucht er ringsum
const STUB := 6.0                  ## kürzere Reste einer Straße hinter einer Kreuzung sind kein Arm
const DASH := Vector2(2.0, 2.5)
const LINE := 0.16
const EDGE_INSET := 0.3

const V_ZONE := 30                 ## km/h
const V_TOWN := 50
const V_COUNTRY := 70
const V_GRAVEL := 40
const EASE := 2.4                  ## so weit (m) rundet axis() die Ecken der Mittellinie
const V_BEND := 40
const NODE_ZONE := 85.0            ## so weit vor Ampel und Kreisverkehr gilt auf dem Land Tempo 50
const SHORT := 170.0               ## kürzere Stücke Landstraße zwischen zwei Ortsstraßen gehören zum Ort

class Arm:
	var road := -1
	var side := 1                  ## 1 = von der Kreuzung weg mit der Bogenlänge, -1 dagegen
	var s := 0.0                   ## Kreuzungsmitte auf der Straße
	var dir := Vector2.ZERO        ## von der Kreuzung weg
	var base := 3.5                ## Fahrbahnhälfte ohne Aufweitung
	var half := 3.5                ## Fahrbahnhälfte an der Kreuzung
	var host := false              ## gehört zur durchgehenden Straße
	var rule := Rule.FREE
	var length := 0.0              ## bis zum Ende der Straße
	var room := 0.0                ## bis zur nächsten Kreuzung oder zum Straßenende
	var free := 0.0                ## bis zur nächsten echten Kreuzung, auch über Übergänge hinweg (INF = keine mehr)
	var grade := 0.0               ## Steigung zur Kreuzung hin
	var corner := 0.0              ## so weit reichen die runden Ecken
	var gate := 0.0                ## Einmündung: Hier beginnt der eigene Fahrbahnstreifen
	var stop := 0.0                ## Vorderkante der Halt- oder Wartelinie, Ende der Zufahrtsspuren
	var leave := 0.0               ## Beginn der Spur aus der Kreuzung hinaus
	var cross := Vector2.ZERO      ## Überweg von–bis (0, 0 = keiner)
	var store := 0.0               ## bis hier volle Breite (0 = keine Aufweitung)
	var taper := 0.0
	var turns := {}                ## &"left"/&"ahead"/&"right" → true, was es hier gibt

	func at(d: float) -> float:
		return s + side * d

	func spot(d: float, x: float) -> Vector2:
		return Vector2(s + side * d, side * x)

	func has_pocket() -> bool:
		return store > 0.0 and turns.has(&"left")

class Fillet:
	var on_host := Vector2(-1.0, -1.0)     ## Bogenlänge auf der Hauptstraße, wo der Bogen beginnt und endet
	var a := 0                     ## Arm, an dessen rechter Kante (nach außen gesehen) sie beginnt
	var b := 0                     ## Arm, an dessen linker Kante sie endet
	var center := Vector2.ZERO
	var radius := 0.0
	var da := 0.0                  ## Abstand der Berührpunkte auf beiden Armen
	var db := 0.0
	var path := PackedVector2Array()

class Crossing:
	var id := 0
	var pos := Vector2.ZERO
	var height := 0.0
	var kind := Kind.LINK
	var host := -1                 ## durchgehende Straße
	var arms: Array[Arm] = []      ## im Uhrzeigersinn
	var fillets: Array[Fillet] = []
	var big := false               ## Ampel läuft auch nachts

	func arm(road: int, side: int) -> Arm:
		for e in arms:
			if e.road == road and e.side == side:
				return e
		return null

var net: RoadNetwork
var nodes: Array[Crossing] = []        ## gleiche Reihenfolge wie net.junctions
var zones: Array = []              ## je Straße [{from, to, v (km/h), why}]
var _marks: Array = []             ## je Straße [[s, Crossing]], nach s sortiert
var _houses: Array[Vector2] = []   ## (Straße, s) der nächsten Straße je Wohnhaus
var _walls: Array[Rect2] = []      ## nur die Gebäude
var blocks: Array[Rect2] = []      ## Gebäude und freigehaltene Flächen


func _init(roads: RoadNetwork, town: TownPlan = null) -> void:
	net = roads
	if town:
		for lot in town.lots:
			blocks.append(TownPlan.footprint(lot))
			_walls.append(TownPlan.footprint(lot))
			if lot.kind == &"house":
				var hit := net.nearest(lot.pos.x, lot.pos.y)
				if int(hit.road) >= 0 and float(hit.dist) < 19.0:
					_houses.append(Vector2(hit.road, hit.s))
		blocks.append_array(TownPlan.RESERVED)
	for ri in net.roads.size():
		BuildPulse.beat()
		net.roads[ri]["wide"] = []
		_marks.append([])
	for ji in net.junctions.size():
		_add_node(ji)
	for list: Array in _marks:
		list.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	for n in nodes:
		for a in n.arms:
			a.room = _room(a)
			a.free = _free(a)
	for ri in net.roads.size():
		BuildPulse.beat()
		zones.append(_speed_zones(ri))
	_choose_kinds()
	_slow_before_nodes()
	for n in nodes:
		_set_rules(n)
		_widen(n)
	for n in nodes:
		_round_corners(n)
		_set_lines(n)
	for n in nodes:
		_snap_corners(n)
	_pave()
	_houses.clear()


## Ecken und Kreisflächen ins Straßennetz eintragen: Auch dort ist Fahrbahn (Reifen, Bäume, Deko).
func _pave() -> void:
	net.clear_patches()
	for ri in net.roads.size():
		BuildPulse.beat()
		for m in mouths(ri):
			net.add_patch(mouth_area(m), (m.node as Crossing).height)
	for n in nodes:
		if n.kind == Kind.RING:
			var disc := PackedVector2Array()
			for i in 32:
				disc.append(n.pos + Vector2.from_angle(TAU * i / 32.0) * RING_R)
			net.add_patch(disc, n.height)
			net.rings.append({"pos": n.pos, "road": n.host, "s": _host_s(n)})


# --- Schnittstelle für Straßenbau, Spuren und Deko -----------------------------------------------

## Halbe Fahrbahnbreite samt Abbiegespur und Kreisverkehr. Links und rechts gleich.
func half_width(road: int, s: float, _side := 1.0) -> float:
	return net.half_at(road, s)


## Rechnung hinter RoadNetwork.half_at: base mit allen Aufweitungen der Straße.
static func widened(base: float, wide: Array, s: float) -> float:
	var h := base
	for z: Dictionary in wide:
		if z.has("ring"):
			h = maxf(h, _ring_half(base, absf(s - float(z.s))))
		else:
			h = maxf(h, lerpf(base, z.half, _open(z, s)))
	return h


## Wie weit ist die Aufweitung hier offen (0–1)?
static func _open(z: Dictionary, s: float) -> float:
	var d := (s - float(z.s)) * float(z.side)
	if d < -0.01:
		return 0.0
	return 1.0 - smoothstep(float(z.store), float(z.store) + float(z.taper), d)


## Kreisscheibe mit ausgerundeten Zufahrten als Breite der durchgehenden Straße.
static func _ring_half(base: float, d: float) -> float:
	var far := ring_reach(base)
	if d >= far:
		return base
	var touch := far * RING_R / (RING_R + RING_FILLET)
	if d <= touch:
		return sqrt(RING_R * RING_R - d * d)
	return base + RING_FILLET - sqrt(maxf(RING_FILLET * RING_FILLET - (far - d) * (far - d), 0.0))


## Abstand von der Mitte, ab dem eine Zufahrt des Kreisverkehrs ihre normale Breite hat.
static func ring_reach(half: float) -> float:
	return sqrt(pow(RING_R + RING_FILLET, 2.0) - pow(half + RING_FILLET, 2.0))


## Öffnung der mittleren Spur (0–1) und Lage der äußeren Spur an dieser Stelle.
func pocket_at(road: int, s: float) -> float:
	var k := 0.0
	for z: Dictionary in net.roads[road].wide:
		if not z.has("ring"):
			k = maxf(k, _open(z, s))
	return k


## Abstand der Spurmitte von der Straßenmitte. middle = Abbiegespur in der Mitte.
func lane_offset(road: int, s: float, middle := false) -> float:
	var base: float = net.roads[road].half
	var k := 0.0
	var out := base * 0.5
	for z: Dictionary in net.roads[road].wide:
		if not z.has("ring") and _open(z, s) > k:
			k = _open(z, s)
			out = float(z.half) - (float(z.half) - TURN_LANE * 0.5) * 0.5
	var x := lerpf(base * 0.5, 0.0 if middle else out, k)
	# Am Kreisverkehr um die Verkehrsinsel herum
	for e: Array in _marks[road]:
		if (e[1] as Crossing).kind == Kind.RING and absf(s - float(e[0])) < RING_R + 10.0:
			x += RoadMarks.splitter_half(absf(s - float(e[0]))) * 0.75
	return x


## Alle Markierungen einer Straße (Aufbau siehe RoadMarks).
func lines(road: int) -> Array[Dictionary]:
	return RoadMarks.new(self).of_road(road)


## Stellen, an denen der Straßenbau eigene Querschnitte braucht (Verziehungen, Kreisel, Einmündungen).
func cuts(road: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for z: Dictionary in net.roads[road].wide:
		if z.has("ring"):
			var far := ring_reach(net.roads[road].half)
			var d := -far
			while d <= far:
				out.append(float(z.s) + d)
				d += far / 24.0
		else:
			for i in 9:
				out.append(float(z.s) + float(z.side) * (float(z.store) + float(z.taper) * i / 8.0))
	for m in mouths(road):
		out.append_array([m.from, m.to])
	return out


## Einmündungen in die durchgehende Straße: [{node, arm (der Einmündung), side (1 = links), from, to
## (so weit ist der Rand der Hauptstraße offen), first, last (Fillet am kleineren und größeren s),
## town (Gehweg um die Ecke)}].
func mouths(road: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for n in nodes:
		if n.kind == Kind.LINK or n.host != road:
			continue
		for i in n.arms.size():
			var a := n.arms[i]
			if a.host:
				continue
			var d := net.direction_at(road, _host_s(n))
			var side := signf(Vector2(d.y, -d.x).dot(a.dir))
			var ends := []
			for f in n.fillets:
				if f.a == i or f.b == i:
					ends.append([f.on_host.x if f.b == i else f.on_host.y, f])
			if ends.size() < 2:
				continue
			ends.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
			out.append({"node": n, "arm": a, "side": side, "from": ends[0][0], "to": ends[1][0],
				"first": ends[0][1], "last": ends[1][1], "town": net.roads[road].kind == RoadNetwork.TOWN and (net.roads[a.road].kind == RoadNetwork.TOWN or a.cross != Vector2.ZERO)})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.from < y.from)
	return out


## Bereich, den eine Straße selbst baut: Einmündungen beginnen hinter ihrer Ausrundung.
func span(road: int) -> Vector2:
	var out := Vector2(0.0, net.roads[road].length)
	for n in nodes:
		if n.kind == Kind.LINK or n.host == road:
			continue
		for a in n.arms:
			if a.road == road:
				if a.side > 0:
					out.x = maxf(out.x, a.at(a.gate))
				else:
					out.y = minf(out.y, a.at(a.gate))
	return out


## Fläche einer Einmündung zwischen Rand der Hauptstraße, beiden Ecken und dem Beginn des eigenen
## Streifens als Vieleck in Weltkoordinaten. rows = Querschnitte der Hauptstraße; mit ihnen teilen sich
## beide Flächen jede Ecke, und es bleibt kein Spalt.
func mouth_area(m: Dictionary, rows := PackedFloat32Array()) -> PackedVector2Array:
	var a: Arm = m.arm
	var host: int = (m.node as Crossing).host
	var out := PackedVector2Array()
	var along := _steps(m.from, m.to, 1.5)
	if not rows.is_empty():
		along = PackedFloat32Array([m.from])
		for s in rows:
			if s > float(m.from) + 0.02 and s < float(m.to) - 0.02 and s > along[-1] + 0.02:
				along.append(s)
		along.append(m.to)
	for i in range(1, along.size() - 1):
		out.append(edge_point(host, along[i], m.side))
	var last: PackedVector2Array = (m.last as Fillet).path.duplicate()
	if last[0].distance_to(edge_point(host, m.to, m.side)) > last[-1].distance_to(edge_point(host, m.to, m.side)):
		last.reverse()
	out.append_array(last)
	# Beginn des eigenen Streifens, von der Seite der zweiten Ecke zur ersten
	var row := [edge_point(a.road, a.at(a.gate), 1.0), net.point_at(a.road, a.at(a.gate)), edge_point(a.road, a.at(a.gate), -1.0)]
	if row[0].distance_to(last[-1]) > row[2].distance_to(last[-1]):
		row.reverse()
	for p: Vector2 in row:
		if p.distance_to(out[-1]) > 0.02:
			out.append(p)
	var first: PackedVector2Array = (m.first as Fillet).path.duplicate()
	if first[0].distance_to(edge_point(host, m.from, m.side)) < first[-1].distance_to(edge_point(host, m.from, m.side)):
		first.reverse()
	for p in first:
		if p.distance_to(out[-1]) > 0.02:
			out.append(p)
	return out


## Dieselbe Fläche als Netz, fein genug, um dem Gelände zu folgen: {"points" (Welt), "tris"}.
func mouth_mesh(m: Dictionary, rows := PackedFloat32Array()) -> Dictionary:
	const STEP := 1.4
	var area := mouth_area(m, rows)
	var points := PackedVector2Array()
	for i in area.size():
		var a := area[i]
		var b := area[(i + 1) % area.size()]
		var n := maxi(1, ceili(a.distance_to(b) / STEP))
		for k in n:
			points.append(a.lerp(b, float(k) / n))
	var rim := points.duplicate()
	var box := Rect2(area[0], Vector2.ZERO)
	for p in area:
		box = box.expand(p)
	var y := box.position.y + STEP * 0.5
	while y < box.end.y:
		var x := box.position.x + STEP * 0.5
		while x < box.end.x:
			var p := Vector2(x, y)
			if Geometry2D.is_point_in_polygon(p, area) and _far_from(p, rim, STEP * 0.55):
				points.append(p)
			x += STEP
		y += STEP
	var tris := PackedInt32Array()
	var all := Geometry2D.triangulate_delaunay(points)
	for i in range(0, all.size(), 3):
		var mid := (points[all[i]] + points[all[i + 1]] + points[all[i + 2]]) / 3.0
		if Geometry2D.is_point_in_polygon(mid, area):
			tris.append_array([all[i], all[i + 1], all[i + 2]])
	return {"points": points, "tris": tris}


static func _far_from(p: Vector2, list: PackedVector2Array, gap: float) -> bool:
	for q in list:
		if p.distance_squared_to(q) < gap * gap:
			return false
	return true


## Höhe der Fahrbahn an einer Kreuzung: Beide Straßen zählen, die nähere mehr.
func height_near(n: Crossing, p: Vector2) -> float:
	var sum := 0.0
	var weights := 0.0
	var seen := PackedInt32Array()
	for a in n.arms:
		if a.road in seen:
			continue
		seen.append(a.road)
		var hit := net.nearest_on(a.road, p)
		var w := 1.0 / (0.02 + pow(maxf(0.0, float(hit.dist) - net.half_at(a.road, hit.s)), 2.0))
		sum += net.height_on(a.road, hit.s) * w
		weights += w
	return sum / maxf(weights, 0.0001)


## Unbefestigte Straße?
func is_loose(road: int) -> bool:
	return net.roads[road].get("surface", RoadNetwork.ASPHALT) == RoadNetwork.GRAVEL


## Punkt am Fahrbahnrand (side 1 = links).
func edge_point(road: int, s: float, side: float) -> Vector2:
	var at := axis(road, s)
	return at[0] + Vector2(at[1].y, -at[1].x) * side * net.half_at(road, s)


## Mittellinie, wie sie gezeichnet wird: Punkt und Richtung. In Kurven rundet sie die Ecken des
## Streckenzugs aus, an Kreuzungen bleibt sie genau darauf, sonst träfe sie die Mündungen nicht.
func axis(road: int, s: float) -> PackedVector2Array:
	var w := minf(EASE, minf(s, net.roads[road].length - s))
	for e: Array in _marks[road]:
		var n: Crossing = e[1]
		var a := n.arm(road, 1 if s >= float(e[0]) else -1)
		if a:
			w = minf(w, maxf(0.0, absf(s - float(e[0])) - maxf(a.gate, a.corner)) * 0.6)
	if w < 0.05:
		return PackedVector2Array([net.point_at(road, s), net.direction_at(road, s)])
	var p := net.point_at(road, s) * 2.0
	for k: float in [-0.5, 0.5]:
		p += net.point_at(road, s + k * w) * 2.0 + net.point_at(road, s + 2.0 * k * w)
	var dir := net.point_at(road, s + w) - net.point_at(road, s - w)
	return PackedVector2Array([p / 8.0, dir.normalized()])


## Kreuzungen auf einer Straße: [[s, Crossing]], nach s sortiert.
func marks(road: int) -> Array:
	return _marks[road]


func node_of(a: Arm) -> Crossing:
	for e: Array in _marks[a.road]:
		if a in (e[1] as Crossing).arms:
			return e[1]
	return null


func kind_of(a: Arm) -> Kind:
	return node_of(a).kind


func corner_radius(n: Crossing) -> float:
	return _radius(n)


## Punkt an einem Arm: d Meter von der Kreuzungsmitte, x Meter rechts von der Mitte für den, der auf
## die Kreuzung zufährt.
func place(a: Arm, d: float, x: float) -> Vector2:
	return _on(a, d) - _right(a, d) * x


## Arm, zu dem es von a aus geradeaus weitergeht (null an Einmündungen).
func ahead(n: Crossing, a: Arm) -> Arm:
	for b in n.arms:
		if b != a and turn_name(a, b) == &"ahead":
			return b
	return null


## Platz für den Mast mit Straßenschildern: an der Ecke rechts der einmündenden Straße (von der
## Kreuzung aus gesehen), hinter dem Gehweg.
func corner_post(ji: int, road: int) -> Vector2:
	var n := nodes[ji]
	for f in n.fillets:
		if n.arms[f.a].road == road and not n.arms[f.a].host:
			var mid := f.path[f.path.size() / 2]
			return mid + (f.center - mid).normalized() * (StreetPlan.WALK + 0.35)
	return n.pos


## Erlaubtes Tempo in km/h.
func limit_at(road: int, s: float) -> int:
	for z: Dictionary in zones[road]:
		if s <= float(z.to):
			return z.v
	return zones[road][-1].v


## Liegt die Stelle im Bereich einer Kreuzung (samt Halt- und Wartelinien)?
func near_node(road: int, s: float, margin := 0.0) -> bool:
	for e: Array in _marks[road]:
		var n: Crossing = e[1]
		if n.kind == Kind.LINK:
			continue
		var a := n.arm(road, 1 if s >= float(e[0]) else -1)
		if a and absf(s - float(e[0])) < maxf(a.stop, a.corner) + margin:
			return true
	return false


func node_at(p: Vector2, reach := 3.0) -> Crossing:
	for n in nodes:
		if n.pos.distance_to(p) < reach:
			return n
	return null


# --- Arme ------------------------------------------------------------------------------------------

func _add_node(ji: int) -> void:
	var j: Dictionary = net.junctions[ji]
	var n := Crossing.new()
	n.id = ji
	n.pos = j.pos
	n.height = j.height
	n.host = j.host
	for ri: int in j.roads:
		var s: float = net.nearest_on(ri, j.pos).s
		var length: float = net.roads[ri].length
		_marks[ri].append([s, n])
		for side: int in [-1, 1]:
			var rest: float = length - s if side > 0 else s
			if rest < STUB:
				continue
			var a := Arm.new()
			a.road = ri
			a.side = side
			a.s = s
			a.length = rest
			a.base = net.roads[ri].half
			a.half = a.base
			a.dir = net.direction_at(ri, clampf(s + side * 7.0, 0.0, length)) * side
			a.grade = (net.height_on(ri, s) - net.height_on(ri, clampf(s + side * 22.0, 0.0, length))) / minf(22.0, rest)
			n.arms.append(a)
	n.arms.sort_custom(func(a: Arm, b: Arm) -> bool: return a.dir.angle() < b.dir.angle())
	if not j.link and n.arms.size() > 2:
		n.kind = Kind.PRIORITY
		var through := 0
		for a in n.arms:
			a.host = a.road == n.host
			through += 1 if a.host else 0
	nodes.append(n)


func _room(a: Arm) -> float:
	var best := a.length
	for e: Array in _marks[a.road]:
		var d: float = (float(e[0]) - a.s) * a.side
		if d > 1.0:
			best = minf(best, d)
	return best


## Bis zur nächsten Kreuzung mit mehr als zwei Armen, über Übergänge hinweg.
func _free(a: Arm) -> float:
	var road := a.road
	var side := a.side
	var s := a.s
	var sum := 0.0
	for _hop in 6:
		var next: Crossing = null
		var best := INF
		for e: Array in _marks[road]:
			var d: float = (float(e[0]) - s) * side
			if d > 1.0 and d < best:
				best = d
				next = e[1]
		if next == null:
			return INF
		sum += best
		if next.kind != Kind.LINK:
			return sum
		var on := false
		for b in next.arms:
			if b.road != road:
				road = b.road
				side = b.side
				s = b.s
				on = true
				break
		if not on:
			return INF
	return INF


## Was ist von a aus gesehen der Arm b? > 0 = rechts.
static func turn_angle(a: Arm, b: Arm) -> float:
	return (-a.dir).angle_to(b.dir)


static func turn_name(a: Arm, b: Arm) -> StringName:
	if a.road == b.road and a.host:
		return &"ahead"
	var w := turn_angle(a, b)
	if absf(w) < deg_to_rad(28.0):
		return &"ahead"
	return &"right" if w > 0.0 else &"left"


# --- Art der Kreuzung ---------------------------------------------------------------------------------

func _surface(road: int) -> StringName:
	return net.roads[road].get("surface", &"asphalt")


func _is_main(a: Arm) -> bool:
	return net.roads[a.road].get("main", false) or a.base >= 3.25


func _choose_kinds() -> void:
	var lights: Array = []
	for n in nodes:
		if n.kind == Kind.LINK:
			continue
		if _fits_ring(n):
			n.kind = Kind.RING
		elif _is_quiet(n):
			n.kind = Kind.RIGHT_FIRST
		elif _wants_signal(n):
			var score := 0.0
			for a in n.arms:
				score += a.base + (1.0 if _is_main(a) else 0.0)
			lights.append([score, n])
	lights.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0] or (x[0] == y[0] and x[1].id < y[1].id))
	var taken: Array[Crossing] = []
	for e: Array in lights:
		var n: Crossing = e[1]
		if taken.all(func(o: Crossing) -> bool: return o.pos.distance_to(n.pos) >= SIGNAL_GAP):
			n.kind = Kind.SIGNAL
			taken.append(n)


## Wohnstraßen unter sich: Tempo 30, niemand hat Vorfahrt.
func _is_quiet(n: Crossing) -> bool:
	for a in n.arms:
		if net.roads[a.road].kind != RoadNetwork.TOWN or _surface(a.road) == &"gravel" or limit_at(a.road, a.at(3.0)) > V_ZONE:
			return false
	return true


func _wants_signal(n: Crossing) -> bool:
	if net.roads[n.host].kind != RoadNetwork.TOWN:
		return false
	var strong := n.arms.size() > 3
	for a in n.arms:
		if _surface(a.road) == &"gravel" or absf(a.grade) > 0.06:
			return false
		if a.host and a.free < ROOM:
			return false
		if not a.host and _is_main(a):
			strong = true
	return strong


## Kreisverkehr am Ortseingang: Eine Ortsstraße mündet in eine Landstraße, alles Hauptwege, ringsum
## eben und frei.
func _fits_ring(n: Crossing) -> bool:
	if net.roads[n.host].kind != RoadNetwork.COUNTRY or n.arms.size() > 4:
		return false
	var town := false
	for i in n.arms.size():
		var a := n.arms[i]
		var next := n.arms[(i + 1) % n.arms.size()]
		town = town or net.roads[a.road].kind == RoadNetwork.TOWN
		if _surface(a.road) == &"gravel" or not _is_main(a) or a.room < 45.0 or absf(a.dir.angle_to(next.dir)) < deg_to_rad(65.0):
			return false
		if _structure(a, 0.0, 30.0):
			return false
		for d: Vector2 in [Vector2(8.0, 0.1), Vector2(15.0, 0.2), Vector2(24.0, 0.6)]:
			if absf(net.height_on(a.road, a.at(d.x)) - n.height) > d.y:
				return false
	if not town:
		return false
	for r in blocks:
		var near := n.pos.clamp(r.position, r.end)
		if near.distance_to(n.pos) < RING_ROOM:
			return false
	return true


## Brücke oder Tunnel zwischen den Abständen from und to?
func _structure(a: Arm, from: float, to: float) -> bool:
	var lo := minf(a.at(from), a.at(to))
	var hi := maxf(a.at(from), a.at(to))
	for sp: Dictionary in net.roads[a.road].get("spans", []):
		if sp.to > lo and sp.from < hi:
			return true
	return false


# --- Vorfahrt -----------------------------------------------------------------------------------------

func _set_rules(n: Crossing) -> void:
	for a in n.arms:
		for b in n.arms:
			if b != a and absf(turn_angle(a, b)) <= deg_to_rad(150.0):
				a.turns[turn_name(a, b)] = true
		match n.kind:
			Kind.LINK, Kind.RIGHT_FIRST:
				a.rule = Rule.FREE
			Kind.RING:
				a.rule = Rule.YIELD
			_:
				a.rule = Rule.MAJOR if a.host else (Rule.STOP if n.kind == Kind.PRIORITY and _needs_stop(n, a) else Rule.YIELD)
	if n.kind == Kind.SIGNAL:
		n.big = n.arms.size() > 3 or n.arms.all(func(a: Arm) -> bool: return a.base >= 3.5)


## Stopp statt Vorfahrt achten: steiler Berg vor der Linie, spitzer Winkel oder ein Haus im Blick.
func _needs_stop(n: Crossing, a: Arm) -> bool:
	if absf(a.grade) > 0.05:
		return true
	for b in n.arms:
		if b.host and absf(a.dir.angle_to(b.dir)) < deg_to_rad(50.0):
			return true
	var eye: Vector2 = n.pos + a.dir * (net.roads[n.host].half + 3.5)
	for b in n.arms:
		if not b.host:
			continue
		if _structure(b, 0.0, 35.0):
			return true
		var far := net.point_at(b.road, clampf(b.at(32.0), 0.0, net.roads[b.road].length))
		for r in blocks:
			if _crosses(eye, far, r):
				return true
	return false


static func _crosses(a: Vector2, b: Vector2, r: Rect2) -> bool:
	if not Rect2(a, Vector2.ZERO).expand(b).intersects(r):
		return false
	for i in 17:
		if r.has_point(a.lerp(b, i / 16.0)):
			return true
	return false


# --- Aufweitung ---------------------------------------------------------------------------------------

## Abbiegespuren an Ampeln und an großen Einmündungen; am Kreisverkehr die Kreisfläche.
func _widen(n: Crossing) -> void:
	if n.kind == Kind.RING:
		net.roads[n.host].wide.append({"s": _host_s(n), "ring": true})
		for a in n.arms:
			a.half = a.base
		return
	if n.kind != Kind.SIGNAL and n.kind != Kind.PRIORITY:
		return
	var hosts := n.arms.filter(func(a: Arm) -> bool: return a.host)
	var sides := n.arms.filter(func(a: Arm) -> bool: return not a.host)
	var worth := n.kind == Kind.SIGNAL
	for a: Arm in sides:
		worth = worth or (net.roads[a.road].get("main", false) and _surface(a.road) != &"gravel")
	if hosts.size() == 2 and worth and hosts[0].base >= 3.25:
		# Beide Seiten der Hauptstraße oder keine: Die Fahrspuren laufen gerade durch
		var plans := hosts.map(func(a: Arm) -> Vector2: return _pocket(n, a))
		if plans[0] != Vector2.ZERO and plans[1] != Vector2.ZERO:
			for i in 2:
				_open_pocket(hosts[i], plans[i])
	if n.kind == Kind.SIGNAL:
		for a: Arm in sides:
			var plan := _pocket(n, a)
			if a.base >= 3.25 and a.turns.has(&"left") and plan != Vector2.ZERO:
				_open_pocket(a, plan)


func _pocket_half(a: Arm) -> float:
	return TURN_LANE * 0.5 + clampf(a.base - 0.25, LANE_MIN, LANE)


## Stauraum und Verziehung eines Arms als (volle Breite bis, Verziehung), (0, 0) wenn es nicht passt.
func _pocket(n: Crossing, a: Arm) -> Vector2:
	var others := 0.0
	for b in n.arms:
		if b.host != a.host:
			others = maxf(others, _pocket_half(b) if n.kind == Kind.SIGNAL else b.base)
	var stop := others + _radius(n) + (ZEBRA + 1.6 if _signal_zebra(n) else 0.8)
	var taper := TAPER if net.roads[a.road].kind == RoadNetwork.TOWN else TAPER_COUNTRY
	var store := STORE if a.turns.has(&"left") else 2.0
	# Der Rest bis zur nächsten Kreuzung gehört zur Hälfte ihr
	var most := a.room * 0.5 if a.room < a.length - 1.0 and _next_is_real(a) else a.room - 9.0
	if stop + store + taper > most:
		taper = maxf(TAPER_MIN, most - stop - store)
	if stop + store + taper > most:
		store = most - stop - taper
	if store < (STORE_MIN if a.turns.has(&"left") else 1.0):
		return Vector2.ZERO
	if _structure(a, 0.0, stop + store + taper) or absf(a.grade) > 0.075:
		return Vector2.ZERO
	# Der Gehweg muss neben der breiteren Fahrbahn noch vor die Häuser passen
	var reach := _pocket_half(a) + (StreetPlan.WALK + 0.1 if net.roads[a.road].kind == RoadNetwork.TOWN else 1.0)
	for d in _steps(0.0, stop + store + taper * 0.5, 1.5):
		for x: float in [-reach, reach]:
			var p := place(a, d, x)
			for w in _walls:
				if w.has_point(p):
					return Vector2.ZERO
	return Vector2(stop + store, taper)


func _next_is_real(a: Arm) -> bool:
	for e: Array in _marks[a.road]:
		if absf((float(e[0]) - a.s) * a.side - a.room) < 0.1:
			return (e[1] as Crossing).kind != Kind.LINK
	return false


func _open_pocket(a: Arm, plan: Vector2) -> void:
	a.half = _pocket_half(a)
	a.store = plan.x
	a.taper = plan.y
	net.roads[a.road].wide.append({"s": a.s, "side": a.side, "store": a.store, "taper": a.taper, "half": a.half})


func _host_s(n: Crossing) -> float:
	for a in n.arms:
		if a.road == n.host:
			return a.s
	return net.nearest_on(n.host, n.pos).s


# --- Ecken --------------------------------------------------------------------------------------------

## Radius der ausgerundeten Ecken.
func _radius(n: Crossing) -> float:
	match n.kind:
		Kind.RING:
			return RING_FILLET
		Kind.SIGNAL:
			return 4.5
		Kind.RIGHT_FIRST:
			return 3.0
	var r := 3.5
	for a in n.arms:
		if not a.host and _surface(a.road) != &"gravel" and net.roads[n.host].kind == RoadNetwork.COUNTRY:
			r = maxf(r, 6.0 if _is_main(a) else 4.5)
	return r


func _round_corners(n: Crossing) -> void:
	if n.kind == Kind.LINK:
		return
	var r := _radius(n)
	for i in n.arms.size():
		var k := (i + 1) % n.arms.size()
		var a := n.arms[i]
		var b := n.arms[k]
		if a.host and b.host:
			continue
		var f := _ring_fillet(n, a, b) if n.kind == Kind.RING else _fillet(a, b, r)
		if f == null:
			continue
		f.a = i
		f.b = k
		n.fillets.append(f)
		a.corner = maxf(a.corner, f.da)
		b.corner = maxf(b.corner, f.db)
	for a in n.arms:
		if n.kind == Kind.RING:
			a.corner = ring_reach(a.base)
		a.gate = 0.0 if a.host else a.corner


## Seite, die von a aus nach außen gesehen rechts liegt.
func _right(a: Arm, d: float) -> Vector2:
	var out := net.direction_at(a.road, clampf(a.at(d), 0.0, net.roads[a.road].length)) * a.side
	return Vector2(-out.y, out.x)


func _on(a: Arm, d: float) -> Vector2:
	return net.point_at(a.road, clampf(a.at(d), 0.0, net.roads[a.road].length))


## Rückt die Bögen genau auf den gezeichneten Rand der Hauptstraße; in Kurven lägen sonst ein paar Zentimeter
## dazwischen.
func _snap_corners(n: Crossing) -> void:
	for f in n.fillets:
		for from_start: bool in [true, false]:
			var a := n.arms[f.a if from_start else f.b]
			if not a.host:
				continue
			var end := f.path[0] if from_start else f.path[-1]
			var hit := net.nearest_on(a.road, end)
			var d := net.direction_at(a.road, hit.s)
			var side := signf(Vector2(d.y, -d.x).dot(end - net.point_at(a.road, hit.s)))
			if from_start:
				f.on_host.x = hit.s
			else:
				f.on_host.y = hit.s
			var shift := edge_point(a.road, hit.s, side) - end
			for i in f.path.size():
				var k := float(i) / (f.path.size() - 1)
				f.path[i] += shift * pow(1.0 - k if from_start else k, 2.0)


## Kreisbogen, der den rechten Rand von a und den linken Rand von b berührt.
func _fillet(a: Arm, b: Arm, r: float) -> Fillet:
	var w := fposmod(a.dir.angle_to(b.dir), TAU)
	if w < deg_to_rad(20.0) or w > deg_to_rad(168.0):
		return null
	var ha := a.half + r
	var hb := b.half + r
	var t := (hb + ha * cos(w)) / sin(w)
	var c := Vector2.ZERO
	var db := 0.0
	for _i in 8:
		c = _on(a, t) + _right(a, t) * ha
		var hit := net.nearest_on(b.road, c)
		db = (float(hit.s) - b.s) * b.side
		var gap := (c - _on(b, db)).dot(-_right(b, db)) - hb
		t -= gap / sin(w)
	t = clampf(t, 0.0, 26.0)
	c = _on(a, t) + _right(a, t) * ha
	var f := Fillet.new()
	f.center = c
	f.radius = r
	f.da = t
	f.db = db
	_arc(f, _on(a, t) + _right(a, t) * a.half, _on(b, db) - _right(b, db) * b.half)
	return f


## Ecke zwischen Kreisfläche und Zufahrt. Nur an Einmündungen; die Zufahrten der durchgehenden Straße
## stecken schon in half_width.
func _ring_fillet(n: Crossing, a: Arm, b: Arm) -> Fillet:
	var arm := b if a.host else a
	var f := Fillet.new()
	f.radius = RING_FILLET
	var far := ring_reach(arm.base)
	var side := _right(arm, far) * (1.0 if arm == a else -1.0)
	f.center = _on(arm, far) + side * (arm.base + RING_FILLET)
	f.da = far
	f.db = far
	var ring := n.pos + (f.center - n.pos).normalized() * RING_R
	var edge := _on(arm, far) + side * arm.base
	if arm == a:
		_arc(f, edge, ring)
	else:
		_arc(f, ring, edge)
	return f


static func _arc(f: Fillet, from: Vector2, to: Vector2) -> void:
	var u := from - f.center
	var v := to - f.center
	var w := u.angle_to(v)
	var steps := maxi(4, ceili(absf(w) * f.radius / 0.7))
	for i in steps + 1:
		var k := float(i) / steps
		f.path.append(f.center + u.rotated(w * k).normalized() * lerpf(u.length(), v.length(), k))


# --- Linien an der Kreuzung ------------------------------------------------------------------------------

func _signal_zebra(n: Crossing) -> bool:
	return n.kind == Kind.SIGNAL


func _set_lines(n: Crossing) -> void:
	for a in n.arms:
		var town: bool = net.roads[a.road].kind == RoadNetwork.TOWN
		match n.kind:
			Kind.LINK:
				a.stop = 2.0
				a.leave = 2.0
			Kind.RING:
				a.stop = RING_R + 1.4
				a.leave = RING_R + 1.0
			Kind.SIGNAL:
				a.cross = Vector2(a.corner + 0.4, a.corner + 0.4 + ZEBRA)
				a.stop = a.cross.y + 1.0
				a.leave = a.corner + 0.5
			_:
				a.leave = a.corner + 0.5
				a.stop = a.corner + 0.5
				if not a.host and n.kind == Kind.PRIORITY:
					# Die Linie liegt kurz vor der Hauptstraße, wo man etwas sieht
					var host := n.arms.filter(func(b: Arm) -> bool: return b.host)[0] as Arm
					var w: float = absf(sin(a.dir.angle_to(host.dir)))
					a.stop = minf((host.half + 1.3 + a.half * sqrt(1.0 - w * w)) / maxf(w, 0.4), a.corner + 0.5)
					# Auf Schotter hält keine Farbe: Dann liegt sie am Ende des eigenen Asphalts
					if is_loose(n.host) and not is_loose(a.road):
						a.stop = a.gate + 0.6
	# Überweg an ruhigen Einmündungen im Ort: auf der Seite mit mehr freier Strecke
	if n.kind == Kind.PRIORITY and net.roads[n.host].kind == RoadNetwork.TOWN and limit_at(n.host, _host_s(n)) > V_ZONE:
		var best: Arm = null
		for a in n.arms:
			if a.host and a.free > 40.0 and absf(a.grade) < 0.05 and not _structure(a, 0.0, 30.0) and (best == null or a.free > best.free + 1.0):
				best = a
		if best and n.arms.any(func(b: Arm) -> bool: return not b.host and net.roads[b.road].kind == RoadNetwork.TOWN):
			best.cross = Vector2(best.corner + 0.6, best.corner + 0.6 + ZEBRA)
			best.stop = best.cross.y + 1.0


# --- Tempo -------------------------------------------------------------------------------------------------

## Abschnitte mit gleichem Tempolimit.
func _speed_zones(ri: int) -> Array:
	var r: Dictionary = net.roads[ri]
	var stops := PackedFloat32Array([0.0])
	for e: Array in _marks[ri]:
		if float(e[0]) > stops[-1] + 1.0 and float(e[0]) < float(r.length) - 1.0:
			stops.append(e[0])
	stops.append(r.length)
	var out := []
	for i in stops.size() - 1:
		_append_zone(out, stops[i], stops[i + 1], _base_limit(ri, stops[i], stops[i + 1]), &"road")
	# Scharfe Kurven auf dem Land
	if r.kind == RoadNetwork.COUNTRY and r.get("surface", &"asphalt") != &"gravel":
		var slow: Array[Vector2] = []
		for b in bends(ri, 42.0):
			if not slow.is_empty() and float(b.from) - 35.0 - slow[-1].y < 90.0:
				slow[-1].y = float(b.to) + 15.0
			else:
				slow.append(Vector2(float(b.from) - 35.0, float(b.to) + 15.0))
		for z in slow:
			# Reste bis zur nächsten Kreuzung lohnen kein eigenes Schild
			var from := z.x if z.x > 60.0 else 0.0
			var to := z.y if z.y < float(r.length) - 60.0 else float(r.length)
			out = _cut_in(out, from, to, V_BEND, &"bend")
	return out


static func _append_zone(out: Array, from: float, to: float, v: int, why: StringName) -> void:
	if not out.is_empty() and out[-1].v == v:
		out[-1].to = to
	else:
		out.append({"from": from, "to": to, "v": v, "why": why})


static func _cut_in(list: Array, from: float, to: float, v: int, why: StringName) -> Array:
	var out := []
	for z: Dictionary in list:
		if to <= float(z.from) or from >= float(z.to) or int(z.v) <= v:
			_append_zone(out, z.from, z.to, z.v, z.why)
			continue
		if from > float(z.from):
			_append_zone(out, z.from, from, z.v, z.why)
		_append_zone(out, maxf(from, z.from), minf(to, z.to), v, why)
		if to < float(z.to):
			_append_zone(out, to, z.to, z.v, z.why)
	return out


func _base_limit(ri: int, from: float, to: float) -> int:
	var r: Dictionary = net.roads[ri]
	if r.get("surface", &"asphalt") == &"gravel":
		return V_GRAVEL
	if r.kind == RoadNetwork.COUNTRY:
		return V_TOWN if to - from < SHORT and _town_at(ri, from) and _town_at(ri, to) else V_COUNTRY
	if float(r.width) >= 7.0:
		return V_TOWN
	# Wohnstraße: mehrere Häuser oder eine schmale Straße
	var count := 0
	for h in _houses:
		if int(h.x) == ri and h.y >= from and h.y <= to:
			count += 1
	return V_ZONE if count >= 3 or float(r.width) <= 6.0 else V_TOWN


func _town_at(ri: int, s: float) -> bool:
	for e: Array in _marks[ri]:
		if absf(float(e[0]) - s) < 1.5:
			for q: int in net.junctions[(e[1] as Crossing).id].roads:
				if q != ri and net.roads[q].kind == RoadNetwork.TOWN:
					return true
	return false


## Vor Ampeln und Kreisverkehren sinkt das Limit auch auf der Landstraße.
func _slow_before_nodes() -> void:
	for n in nodes:
		if n.kind != Kind.SIGNAL and n.kind != Kind.RING:
			continue
		for a in n.arms:
			if net.roads[a.road].kind == RoadNetwork.COUNTRY:
				var far := clampf(a.at(NODE_ZONE), 0.0, net.roads[a.road].length)
				zones[a.road] = _cut_in(zones[a.road], minf(a.s, far), maxf(a.s, far), V_TOWN, &"node")


## Kurven mit einem Radius unter most: [{from, to, radius (kleinster), turn (Winkel, > 0 = rechts)}].
func bends(ri: int, most: float) -> Array[Dictionary]:
	const STEP := 4.0
	var out: Array[Dictionary] = []
	var length: float = net.roads[ri].length
	var s := STEP * 2.0
	while s < length - STEP * 2.0:
		var a := net.direction_at(ri, s - STEP * 1.5)
		var b := net.direction_at(ri, s + STEP * 1.5)
		var w := a.angle_to(b)
		var radius := STEP * 3.0 / maxf(absf(w), 0.0001)
		if radius < most:
			var last: Dictionary = out[-1] if not out.is_empty() else {}
			if not last.is_empty() and s - float(last.to) < 10.0 and signf(last.turn) == signf(w):
				last.to = s
				last.radius = minf(last.radius, radius)
				last.turn += w / 3.0
			else:
				out.append({"from": s, "to": s, "radius": radius, "turn": w / 3.0})
		s += STEP
	return out.filter(func(e: Dictionary) -> bool: return absf(e.turn) > deg_to_rad(14.0))


static func _steps(from: float, to: float, step: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var n := maxi(1, ceili((to - from) / step))
	for i in n + 1:
		out.append(lerpf(from, to, float(i) / n))
	return out
