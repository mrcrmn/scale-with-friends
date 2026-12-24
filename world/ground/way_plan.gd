class_name WayPlan
extends RefCounted
## Auffahrten, Höfe und Wege, ohne Nodes und reproduzierbar. Jeder Weg beginnt an einer Straße
## (road, s, side) und läuft lückenlos bis vor Tor, Tür oder Hauswand: am abgesenkten Bordstein
## parallel zur Fahrbahn und etwas breiter, dann in seine eigene Richtung. GroundDetail zeichnet
## ihn, RoadBuilder senkt dafür den Bordstein ab, StreetPlan und GardenPlan lassen ihn frei.
##
## Weg: {"id", "lot" (id der Parzelle oder &""), "kind", "surface", "age" (0–1), "road" (-1 = kommt
## von einem anderen Weg), "s", "side", "line" (Achse ab Fahrbahnrand, PackedVector2Array), "dist"
## (Strecke je Punkt), "length", "half" (halbe Breite), "flare" (so viel breiter am Bordstein),
## "twin" (zwei Fahrspuren mit Gras dazwischen), "loose" (endet im Grünen neben dem Haus), "kerb" (Ortsstraße mit Gehweg), "seed"}

enum Kind { DRIVE, YARD, PATH }

const ROAD_LIFT := 0.05          ## Fahrbahn über dem Gelände
const WALK_LIFT := 0.045         ## Gehweg
const LIFT := 0.03               ## Wege und Auffahrten
const OVER := 0.006              ## so viel liegt ein Weg über dem Gehweg, den er kreuzt
const MARGIN := 0.45             ## Saum, in dem der Belag ins Gras ausläuft
const SINK := 0.04               ## so tief taucht der Saum außen ins Gelände
const SETTLE := 0.7              ## Strecke hinter dem Gehweg, auf der ein Weg auf Geländehöhe kommt
const TURN := Vector2(1.75, 4.2) ## dazwischen dreht ein Weg von der Straßen- in seine eigene Richtung
const CORNER := 2.5              ## Radius der Ecken an Kreuzungen
const ZEBRA := Vector2(0.6, 3.1) ## Zebrastreifen: von–bis hinter der Ecke
const ABUTMENT := 3.0            ## so weit greifen Brücken und Tunnel über ihren Abschnitt hinaus
const TWIN_AT := 0.82            ## Mitte einer Fahrspur ab Achse
const TWIN_HALF := 0.36
const MAX_GRADE := 0.24
const CELL := 12.0
const REACH := 75.0              ## so weit sucht ein Tor nach einer Straße
const GABLE := 1.0               ## Platz zwischen Hauswand und Auffahrt (Mülltonnen)

## Feste Orte: Mitte der Vorderkante, Richtung zur Straße
const SITES := [
	{"id": &"garage", "kind": Kind.DRIVE, "at": Vector2(0.0, 4.2), "front": Vector2(0, 1), "half": 2.35, "flare": 0.7, "surface": &"concrete", "age": 0.5},
	{"id": &"turbines", "kind": Kind.YARD, "at": Vector2(-415.0, -24.5), "front": Vector2(-1, 0), "half": 9.0, "flare": 1.5, "surface": &"asphalt_old", "age": 0.9},
	{"id": &"hall", "kind": Kind.YARD, "at": Vector2(TownPlan.HALL.x, TownPlan.HALL.z + 6.25), "front": Vector2(0, 1), "half": 9.75, "flare": 0.0, "surface": &"asphalt_patched", "age": 0.75},
	{"id": &"shop", "kind": Kind.YARD, "at": Vector2(TownPlan.SHOP.x, TownPlan.SHOP.z + 4.1), "front": Vector2(0, -1), "half": 9.0, "flare": 0.0, "surface": &"pavers", "age": 0.35},
	{"id": &"datacenter", "kind": Kind.YARD, "at": Vector2(DatacenterPlan.ORIGIN.x, DatacenterPlan.ORIGIN.z + DatacenterPlan.LOT.end.y), "front": Vector2(0, 1), "half": 6.2, "flare": 2.0, "surface": &"asphalt_patched", "age": 0.45},
	{"id": &"power_station", "kind": Kind.DRIVE, "at": Vector2(TownPlan.POWER_STATION.x + 44.0, TownPlan.POWER_STATION.z + 20.0), "front": Vector2(1, 0), "half": 3.7, "flare": 1.4, "surface": &"asphalt_old", "age": 0.85},
	{"id": &"bar", "kind": Kind.YARD, "at": Vector2(TownPlan.BAR.x - 2.4, TownPlan.BAR.z), "front": Vector2(-1, 0), "half": 4.9, "flare": 0.9, "surface": &"gravel", "age": 0.8},
	{"id": &"archery", "kind": Kind.YARD, "at": Vector2(TownPlan.ARCHERY.x - 13.0, TownPlan.ARCHERY.z), "front": Vector2(-1, 0), "half": 3.4, "flare": 1.4, "surface": &"gravel", "age": 0.7},
	{"id": &"curling", "kind": Kind.YARD, "at": Vector2(TownPlan.CURLING.x, TownPlan.CURLING.z - 3.4), "front": Vector2(0, -1), "half": 2.9, "flare": 1.4, "surface": &"asphalt_patched", "age": 0.8},
]
## Trittsteine von der Einfahrt zur Haustür von Nr. 42. Sie beginnen genau am Rand der Einfahrt und
## im rechten Winkel dazu: Beide Beläge liegen gleich hoch, jede Überlappung würde flimmern.
const FRONT_WALK := [Vector2(-2.35, 7.7), Vector2(-3.4, 7.7), Vector2(-4.4, 7.62), Vector2(-6.2, 7.25), Vector2(-7.6, 6.4), Vector2(-8.2, 5.25)]

## Belag der Auffahrten vor Wohnhäusern: [Belag, zwei Spuren, Gewicht]
const HOUSE_DRIVES := [[&"concrete", false, 26], [&"pavers", false, 20], [&"brick", false, 14], [&"gravel", false, 16],
	[&"concrete", true, 14], [&"asphalt_old", false, 10]]
const HOUSE_PATHS := [[&"slabs", 26], [&"flagstone", 26], [&"pavers", 18], [&"brick", 14], [&"gravel", 10]]
const DRIVE_SHARE := 0.62        ## so viele Häuser haben eine Auffahrt, wenn Platz ist

var town: TownPlan
var layout: ValleyLayout
var net: RoadNetwork
var ways: Array[Dictionary] = []
var _cells := {}                 ## Vector2i (CELL) → Array[int]
var _feet: Array[Rect2] = []     ## Grundfläche je Parzelle
var _rng := RandomNumberGenerator.new()


func _init(plan: TownPlan) -> void:
	town = plan
	layout = plan.layout
	net = layout.roads
	for lot in town.lots:
		_feet.append(TownPlan.footprint(lot))
	for site: Dictionary in SITES:
		_site(site)
	_add({"id": &"garage_walk", "kind": Kind.PATH, "surface": &"flagstone", "age": 0.6, "half": 0.42}, PackedVector2Array(FRONT_WALK), {})
	_stair_paths()
	# Erst alle Haustüren, dann die Auffahrten: Zur Tür kommt man immer
	for lot in town.lots:
		_front_path(lot)
	for lot in town.lots:
		_house_drive(lot)
		_gate_drive(lot)
	RenewablesPlan.add_ways(self)


# --- Abfragen ---------------------------------------------------------------------------------

func of_lot(id: StringName, kind: Kind) -> Dictionary:
	for w in ways:
		if w.lot == id and w.kind == kind:
			return w
	return {}


func of_id(id: StringName) -> Dictionary:
	for w in ways:
		if w.id == id:
			return w
	return {}


## Weg unter diesem Punkt (leer = keiner). margin vergrößert ihn seitlich.
func at(p: Vector2, margin := 0.0) -> Dictionary:
	for i: int in _cells.get(Vector2i((p / CELL).floor()), []):
		var w := ways[i]
		var n := _nearest(w, p)
		if n.x <= half_at(w, n.y) + margin and n.y >= -margin and n.y <= float(w.length) + margin:
			return w
	return {}


## Abstand zur Achse und Strecke entlang der Achse; vor dem Anfang und hinter dem Ende geht die
## Strecke gerade weiter.
func _nearest(w: Dictionary, p: Vector2) -> Vector2:
	var line: PackedVector2Array = w.line
	var best := Vector2(INF, 0.0)
	for i in line.size() - 1:
		var a := line[i]
		var d := line[i + 1] - a
		var l := d.length()
		var t := (p - a).dot(d) / l
		var u := clampf(t, 0.0, l)
		var off := absf((p - a).cross(d) / l) if (t < 0.0 and i == 0) or (t > l and i == line.size() - 2) else p.distance_to(a + d / l * u)
		if off < best.x:
			best = Vector2(off, float(w.dist[i]) + (t if (t < 0.0 and i == 0) or (t > l and i == line.size() - 2) else u))
	return best


## Halbe Breite nach t Metern: am Bordstein ausgestellt.
static func half_at(w: Dictionary, t: float) -> float:
	return float(w.half) + float(w.flare) * (1.0 - smoothstep(0.1, StreetPlan.WALK + 0.5, t))


## Hier beginnt der sichtbare Belag: hinter dem Bordstein, bei Fußwegen hinter dem Gehweg, an
## Landstraßen knapp auf der Fahrbahn.
static func start(w: Dictionary) -> float:
	if int(w.road) < 0:
		return 0.0
	if not w.kerb:
		return -0.18
	return StreetPlan.WALK - 0.05 if w.kind == Kind.PATH else StreetPlan.CURB - 0.05


## Punkt t Meter nach dem Fahrbahnrand und u Meter rechts der Achse.
func point(w: Dictionary, t: float, u: float) -> Vector2:
	var line: PackedVector2Array = w.line
	var i := clampi((w.dist as PackedFloat32Array).bsearch(t) - 1, 0, line.size() - 2)
	var dir := (line[i + 1] - line[i]).normalized()
	# An Knicken die Querrichtung mitteln, sonst klafft außen eine Lücke
	var across := Vector2(-dir.y, dir.x)
	var k := (t - float(w.dist[i])) / maxf(float(w.dist[i + 1]) - float(w.dist[i]), 0.001)
	if k > 0.5 and i + 2 < line.size():
		var next := (line[i + 2] - line[i + 1]).normalized()
		across = across.lerp(Vector2(-next.y, next.x), clampf(k - 0.5, 0.0, 0.5)).normalized()
	elif k < 0.5 and i > 0:
		var last := (line[i] - line[i - 1]).normalized()
		across = across.lerp(Vector2(-last.y, last.x), clampf(0.5 - k, 0.0, 0.5)).normalized()
	var q := line[i] + dir * (t - float(w.dist[i])) + across * u
	if int(w.road) < 0 or t >= TURN.y:
		return q
	var s: float = w.s + u * float(w.turn)
	var n := left(int(w.road), s) * float(w.side)
	var beside := net.point_at(w.road, s) + n * (road_half(w.road, s, w.side) + t)
	return beside.lerp(q, smoothstep(TURN.x, TURN.y, t))


## Höhe des Belags an dieser Stelle; ground(x, z) liefert die Geländehöhe.
func height(w: Dictionary, t: float, p: Vector2, ground: Callable) -> float:
	var land: float = float(ground.call(p.x, p.y)) + LIFT
	if int(w.road) < 0:
		return land
	var road := net.height_on(w.road, w.s)
	if w.kerb:
		return lerpf(road + WALK_LIFT + OVER, land, smoothstep(StreetPlan.WALK, StreetPlan.WALK + SETTLE, t))
	return lerpf(road + ROAD_LIFT + OVER, land, smoothstep(0.0, 1.7, t))


## Halbe Fahrbahnbreite an dieser Stelle (side 1 = links, -1 = rechts in Fahrtrichtung). Einzige Quelle
## für alles, was am Fahrbahnrand hängt: Querschnitte, Bordsteine, Einmündungen, Auffahrten, Straßenmöbel.
## Wird eine Straße an einer Kreuzung breiter, dann hier; über eine Einmündung samt Ecken hinweg bleibt
## der Wert gleich.
func road_half(ri: int, s: float, _side: float) -> float:
	return net.half_at(ri, s)


## Abstand zur nächsten Brücke oder zum nächsten Tunnel dieser Straße (negativ = darauf). Dort gehört der
## Rand der Fahrbahn zum Bauwerk.
func to_structure(ri: int, s: float) -> float:
	var near := INF
	for span: Dictionary in net.roads[ri].spans:
		near = minf(near, maxf(float(span.from) - ABUTMENT - s, s - float(span.to) - ABUTMENT))
	return near


## Links der Straße (in Fahrtrichtung).
func left(ri: int, s: float) -> Vector2:
	var d := net.direction_at(ri, s)
	return Vector2(d.y, -d.x)


## Abschnitte dieser Straßenseite, an denen der Bordstein für eine Auffahrt abgesenkt ist.
func drops(ri: int, side: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for w in ways:
		if int(w.road) == ri and w.kind != Kind.PATH and float(w.side) == side:
			var reach := half_at(w, 0.0)
			out.append(Vector2(float(w.s) - reach, float(w.s) + reach))
	return out


# --- Wege anlegen -------------------------------------------------------------------------------

## Nächste Straße von from aus in Richtung dir: {"road", "s", "side", "p", "dist"} oder leer.
func reach(from: Vector2, dir: Vector2, limit := REACH) -> Dictionary:
	var d := 0.0
	while d < limit:
		var p := from + dir * d
		var n := net.nearest(p.x, p.y)
		if int(n.road) < 0:
			d += 10.0
			continue
		var mid := net.point_at(n.road, n.s)
		var side := signf(left(n.road, n.s).dot(p - mid))
		var gap := float(n.dist) - road_half(n.road, n.s, side)
		if gap <= 0.02:
			var out := left(n.road, n.s) * side
			# Trifft der Weg zu schräg oder nur das Ende der Straße, gibt es keinen Anschluss
			if absf(out.dot(dir)) < 0.75 or absf((p - mid).normalized().dot(out)) < 0.95:
				return {}
			return {"road": int(n.road), "s": float(n.s), "side": side, "p": mid + out * road_half(n.road, n.s, side), "dist": d}
		d += clampf(gap * 0.8, 0.02, 10.0)
	return {}


func _add(w: Dictionary, line: PackedVector2Array, road: Dictionary) -> void:
	w.merge({"lot": &"", "flare": 0.0, "twin": false, "road": -1, "s": 0.0, "side": 1.0, "turn": 1.0, "kerb": false, "loose": false})
	w.line = line
	w.dist = _lengths(line)
	w.length = w.dist[-1]
	w.seed = hash(w.id)
	if not road.is_empty():
		w.road = road.road
		w.s = road.s
		w.side = road.side
		w.kerb = net.roads[w.road].kind == RoadNetwork.TOWN
		var dir := (line[1] - line[0]).normalized()
		w.turn = signf(Vector2(-dir.y, dir.x).dot(net.direction_at(w.road, w.s)))
	ways.append(w)
	var box := Rect2(line[0], Vector2.ZERO)
	for p in line:
		box = box.expand(p)
	box = box.grow(float(w.half) + float(w.flare) + 1.5)
	var a := Vector2i((box.position / CELL).floor())
	var b := Vector2i((box.end / CELL).floor())
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			var key := Vector2i(x, y)
			if not _cells.has(key):
				_cells[key] = []
			_cells[key].append(ways.size() - 1)


static func _lengths(line: PackedVector2Array) -> PackedFloat32Array:
	var out := PackedFloat32Array([0.0])
	for i in line.size() - 1:
		out.append(out[i] + line[i].distance_to(line[i + 1]))
	return out


## Passt ein Weg hierher? Eben genug, trocken, nicht durch Häuser, Grundstücke oder andere Wege,
## und nicht an eine Kreuzung. own = Parzelle, zu der er gehört.
func fits(line: PackedVector2Array, half: float, road: Dictionary, own: Dictionary, gap := 0.3) -> bool:
	if not _off_junction(road.road, road.s, half):
		return false
	# Nur die Häuser und Grundstücke in der Nähe einzeln prüfen
	var box := Rect2(line[0], Vector2.ZERO)
	for p in line:
		box = box.expand(p)
	box = box.grow(half + 1.0)
	var near: Array[Rect2] = []
	for r in TownPlan.RESERVED:
		if r.intersects(box):
			near.append(r)
	for i in town.lots.size():
		if _feet[i].intersects(box):
			near.append(_feet[i].grow(0.0 if town.lots[i].id == own.get("id") else 0.6))
	var last := INF
	var length := 0.0
	for i in line.size() - 1:
		var step := line[i + 1] - line[i]
		var n := maxi(1, ceili(step.length() / 0.8))
		var across := Vector2(-step.y, step.x).normalized()
		for k in n:
			var mid := line[i].lerp(line[i + 1], (k + 0.5) / n)
			length += step.length() / n
			var h := layout.height(mid.x, mid.y)
			if last != INF and absf(h - last) > MAX_GRADE * 0.8:
				return false
			last = h
			if h < ValleyLayout.WATER_LEVEL + 0.2 or (length > 3.0 and net.on_road(mid.x, mid.y, half + 0.5)):
				return false
			for u: float in [-half, 0.0, half]:
				var p := mid + across * u
				if not at(p, gap).is_empty():
					return false
				for r in near:
					if r.has_point(p):
						return false
	return true


func _off_junction(ri: int, s: float, half: float) -> bool:
	for j in net.junctions:
		if ri not in j.roads:
			continue
		var at_s: float = net.nearest_on(ri, j.pos).s
		if j.link:
			if absf(s - at_s) < half + 2.0:
				return false
	if town.junctions.near_node(ri, s, half + 0.8):
		return false
	var r: Dictionary = net.roads[ri]
	return to_structure(ri, s) > half and s > half + 1.0 and s < float(r.length) - half - 1.0


func _site(site: Dictionary) -> void:
	var road := reach(site.at, site.front)
	if road.is_empty():              # nur auf Karten ohne Straßen; dass jedes Tor eine hat, prüft test_ground_plan
		return
	var w := {"id": site.id, "kind": site.kind, "surface": site.surface, "age": site.age, "half": site.half, "flare": site.flare}
	_add(w, PackedVector2Array([road.p, site.at]), road)


func _dice(lot: Dictionary, salt: int) -> void:
	_rng.seed = hash([int(lot.seed), salt])


static func _weighted(list: Array, roll: float) -> Array:
	var sum := 0.0
	for e: Array in list:
		sum += float(e[-1])
	var x := roll * sum
	for e: Array in list:
		x -= float(e[-1])
		if x < 0.0:
			return e
	return list[-1]


## Von beiden Enden jeder Freitreppe zur nächsten Straße.
func _stair_paths() -> void:
	for f: Vector2 in RoadStructures.STEPS:
		for z: float in [f.x, f.y]:
			var foot := Vector2(RoadStructures.STEPS_X, z)
			var road := reach(foot, Vector2(0, -1 if z == f.x else 1), 30.0)
			if not road.is_empty():
				_add({"id": StringName("steps_%d" % z), "kind": Kind.PATH, "surface": &"slabs", "age": 0.7, "half": 1.5}, PackedVector2Array([road.p, foot]), road)


## Fußweg von der Haustür zum Gehweg.
func _front_path(lot: Dictionary) -> void:
	if lot.kind not in [&"house", &"office", &"cafe", &"diner", &"shack", &"store"]:
		return
	_dice(lot, 1)
	var house: bool = lot.kind == &"house"
	var door := StreetPlan.door_x(lot)
	var step := StreetPlan._before(lot, door, 0.45)
	var way := {"id": StringName("path_%s" % lot.id), "lot": StringName(lot.id), "kind": Kind.PATH, "half": 0.62 if house else 1.5 if lot.kind == &"store" else 0.8,
		"surface": _weighted(HOUSE_PATHS, _rng.randf())[0] if house else &"pavers", "age": _rng.randf_range(0.2, 0.9)}
	var road := reach(step, TownPlan.front(lot), 30.0)
	if not road.is_empty() and step.distance_to(road.p) > StreetPlan.WALK + 0.15 and fits(PackedVector2Array([road.p, step]), way.half, road, lot):
		_add(way, PackedVector2Array([road.p, step]), road)
		return
	# Am Ende einer Straße liegt die Tür nicht gegenüber: schräg zum nächsten Stück Gehweg
	var near := _walk_near(step)
	var gap := near.distance_to(step)
	if gap > 0.2 and gap <= 0.8:
		_add(way, PackedVector2Array([near, step]), {})
	elif gap > 0.8 and gap < 20.0:
		_add(way, PackedVector2Array([near, near.lerp(step + TownPlan.front(lot) * 1.2, 0.6), step + TownPlan.front(lot) * 0.6, step]), {})


## Nächster Punkt auf der Außenkante eines Gehwegs, ein Stück vor dem Straßenende.
func _walk_near(p: Vector2) -> Vector2:
	var best := Vector2.INF
	for ri in net.roads.size():
		BuildPulse.beat()
		var r: Dictionary = net.roads[ri]
		if r.kind != RoadNetwork.TOWN:
			continue
		var hit := net.nearest_on(ri, p)
		if float(hit.dist) > 25.0:
			continue
		var s := clampf(hit.s, 1.5, float(r.length) - 1.5)
		var out := left(ri, s)
		var side := signf(out.dot(p - net.point_at(ri, s)))
		var q := net.point_at(ri, s) + out * side * (road_half(ri, s, side) + StreetPlan.WALK - 0.05)
		if q.distance_to(p) < best.distance_to(p):
			best = q
	return best


## Auffahrt neben dem Haus: von der Straße bis neben die Hauswand. Ist die Lücke zu schmal, endet sie
## vor der Vorderwand, wenn neben der Tür Platz ist.
func _house_drive(lot: Dictionary) -> void:
	if lot.kind != &"house":
		return
	_dice(lot, 2)
	if _rng.randf() > DRIVE_SHARE:
		return
	var style := _weighted(HOUSE_DRIVES, _rng.randf())
	var half: float = 1.28 if style[1] else _rng.randf_range(1.2, 1.45)
	var hw := float(lot.size.x) * 0.5
	var beside := hw + GABLE + half
	var age := _rng.randf_range(0.15, 0.95)
	var end := -float(lot.size.y) * _rng.randf_range(0.35, 0.6)
	var spots: Array[Vector2] = [Vector2(beside, end), Vector2(beside + 0.6, end), Vector2(-beside, end), Vector2(-beside - 0.6, end),
		Vector2(hw - half - 0.1, 0.35), Vector2(-hw + half + 0.1, 0.35)]
	for spot in spots:
		if absf(spot.x) < hw and absf(spot.x - StreetPlan.door_x(lot)) < half + 1.1:
			continue
		var road := reach(StreetPlan._before(lot, spot.x, 0.5), TownPlan.front(lot), 24.0)
		if road.is_empty() or float(road.dist) < 3.4:          # in engen Gassen parkt niemand vor dem Haus
			continue
		var line := PackedVector2Array([road.p, StreetPlan._before(lot, spot.x, spot.y)])
		if fits(line, half, road, lot):
			_add({"id": StringName("drive_%s" % lot.id), "lot": StringName(lot.id), "kind": Kind.DRIVE, "half": half, "flare": 0.55,
				"surface": style[0], "twin": style[1], "age": age, "loose": true}, line, road)
			return


## Zufahrt zu Hallentoren, Werken und zum Umspannwerk. Steht vor dem Tor ein anderes Haus, führt sie
## in einem Bogen daran vorbei.
func _gate_drive(lot: Dictionary) -> void:
	if lot.kind not in [&"warehouse", &"factory", &"substation"]:
		return
	_dice(lot, 3)
	var half := 2.6 if lot.kind != &"substation" else 2.0
	var gate := StreetPlan.gate_x(lot) if lot.kind != &"substation" else 0.0
	var front := TownPlan.front(lot)
	var right := Vector2(front.y, -front.x)
	var from := StreetPlan._before(lot, gate, 0.05)
	const BEND := 8.0
	for shift: float in [0.0, 6.0, -6.0, 12.0, -12.0, 18.0, -18.0, 24.0, -24.0, 30.0, -30.0]:
		var road := reach(from + front * BEND + right * shift, front)
		if road.is_empty():
			continue
		var line := PackedVector2Array([road.p, from])
		if shift != 0.0:
			var bend := from + front * BEND
			line = PackedVector2Array([road.p, bend + right * shift, bend, from])
			line = RoadNetwork.chaikin(line, 3)
		if fits(line, half, road, lot):
			_add({"id": StringName("gate_%s" % lot.id), "lot": StringName(lot.id), "kind": Kind.DRIVE, "half": half, "flare": 1.4,
				"surface": &"gravel" if lot.kind == &"substation" else ([&"asphalt_old", &"concrete", &"asphalt_patched"] as Array)[_rng.randi() % 3],
				"age": _rng.randf_range(0.4, 0.95)}, line, road)
			return
