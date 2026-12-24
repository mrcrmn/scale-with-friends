class_name GroundPlan
extends RefCounted
## Der Boden von Valley County, ohne Nodes und reproduzierbar: Wege und Auffahrten (WayPlan),
## Zustand der Straßen (RoadWear), Trampelpfade und die Streifen an den Hauswänden. Beantwortet, auf
## welchem Belag man steht und wie uneben er ist.

const SEED := 58
const TRAIL_HALF := 0.3
const TRAIL_LIFT := 0.012
const SKIRT := Vector2(0.35, 0.7)          ## Breite des Streifens an der Hauswand (von–bis)
const SKIRT_KINDS := [&"house", &"office", &"cafe", &"diner", &"shack", &"warehouse", &"factory", &"store"]
## Um diese Gebäude ist der Boden befestigt, so weit
const YARDS := {&"warehouse": 2.6, &"factory": 4.0, &"containers": 3.0, &"crane": 5.0, &"smokestack": 3.0}
## Hof des Kraftwerks bis an den Zaun (Welt)
const STATION_YARD: Array[Rect2] = [Rect2(-480, -641.4, 62, 6), Rect2(-480, -636, 74, 8), Rect2(-480, -628, 93.5, 62), Rect2(-392, -587, 7.4, 14), Rect2(-480, -566, 82, 10)]
const YARD_RIM := 2.0            ## so weit reicht der Beton über die Flächen der Farbkarte hinaus
const GARAGE := Rect2(-3.7, -4.2, 7.4, 8.4)
const HOME := Rect2(-12.7, -5.6, 9.0, 10.0)      ## Wohnhaus Nr. 42

## Was auf den Höfen gemalt und eingelassen ist. Maße im Hof: quer ab der Mitte, Abstand vom Gebäude.
## [Hof, Art, Rechteck, Abnutzung]; Pfeile stehen in YARD_ARROWS als [Hof, Mitte, Richtung].
const YARD_MARKS := [
	[&"hall", RoadWear.LINE, Rect2(-7.55, 0.95, 0.1, 3.0), 0.55], [&"hall", RoadWear.LINE, Rect2(-5.05, 0.95, 0.1, 3.0), 0.45],
	[&"hall", RoadWear.LINE, Rect2(4.95, 0.95, 0.1, 3.0), 0.6], [&"hall", RoadWear.LINE, Rect2(7.45, 0.95, 0.1, 3.0), 0.5],
	[&"hall", RoadWear.LINE, Rect2(-7.55, 0.95, 2.6, 0.1), 0.5], [&"hall", RoadWear.LINE, Rect2(4.95, 0.95, 2.6, 0.1), 0.55],
	[&"hall", RoadWear.Mark.GRATE, Rect2(-2.5, 0.8, 5.0, 0.15), 0.0],
	[&"shop", RoadWear.LINE, Rect2(-6.6, 0.8, 0.1, 2.8), 0.3], [&"shop", RoadWear.LINE, Rect2(6.5, 0.8, 0.1, 2.8), 0.3],
	[&"shop", RoadWear.LINE, Rect2(-6.6, 0.7, 13.2, 0.1), 0.35], [&"shop", RoadWear.LINE, Rect2(-6.6, 3.6, 13.2, 0.1), 0.3],
]
const YARD_ARROWS := [[&"hall", Vector2(-1.4, 5.6), -1.0], [&"hall", Vector2(1.4, 5.6), 1.0]]
const YARD_HATCH := {"site": &"shop", "x": 6.66, "from": 0.85, "count": 6}

var town: TownPlan
var layout: ValleyLayout
var ways: WayPlan
var wear: RoadWear
var trails: Array[Dictionary] = []         ## {"line", "half", "fades"}
var yards: Array[Rect2] = []               ## betonierte Flächen um Hallen und Werke, malt der Shader
var skirts: Array[Dictionary] = []         ## {"rect", "wide", "surface"}, "cut" = hier kein Streifen
var _rng := RandomNumberGenerator.new()


func _init(plan: TownPlan) -> void:
	town = plan
	layout = plan.layout
	ways = WayPlan.new(plan)
	wear = RoadWear.new(ways)
	_rng.seed = SEED
	for lot in plan.lots:
		if YARDS.has(lot.kind):
			yards.append(TownPlan.footprint(lot).grow(YARDS[lot.kind]))
	yards.append(TurbinePlan.YARD)
	for e: Array in ValleyLayout.PAVED:
		if e[1] != ValleyLayout.GRAVEL:
			yards.append((e[0] as Rect2).grow(YARD_RIM))
	yards.append_array(STATION_YARD)
	_skirts()
	_corner_trails()
	_end_trails()


# --- Abfragen -----------------------------------------------------------------------------------

## Belag an einem Weltpunkt.
func surface_at(p: Vector3) -> GroundSurface:
	var at := Vector2(p.x, p.z)
	var road := layout.roads.nearest(p.x, p.z, p.y)
	if int(road.road) >= 0:
		var r: Dictionary = layout.roads.roads[road.road]
		var side := signf(ways.left(road.road, road.s).dot(at - layout.roads.point_at(road.road, road.s)))
		var out := float(road.dist) - ways.road_half(road.road, road.s, side)
		if out < 0.1:
			return Surfaces.by_id(wear.section_at(road.road, road.s).surface)
		if out < StreetPlan.WALK and r.kind == RoadNetwork.TOWN:
			return Surfaces.by_id(&"slabs")
		if out < RoadNetwork.SHOULDER and r.kind == RoadNetwork.COUNTRY:
			return Surfaces.by_id(&"gravel")
	if layout.roads.on_patch(at, 0.0, p.y):
		return Surfaces.by_id(&"asphalt")
	var way := ways.at(at)
	if not way.is_empty():
		return Surfaces.by_id(way.surface)
	if GARAGE.has_point(at) or (at - Vector2(TownPlan.HALL.x, TownPlan.HALL.z)).abs() < Vector2(8.25, 6.25):
		return Surfaces.by_id(&"concrete")
	if in_yard(at):
		return Surfaces.by_id(&"concrete")
	match layout.ground(p.x, p.z):
		ValleyLayout.Ground.SAND, ValleyLayout.Ground.SHORE, ValleyLayout.Ground.LAKEBED:
			return Surfaces.by_id(&"sand")
		ValleyLayout.Ground.PAVED:                 # Pflaster und Beton stehen in yards, es bleiben die Schotterflächen
			return Surfaces.by_id(&"gravel")
	return Surfaces.by_id(&"grass")


func in_yard(p: Vector2) -> bool:
	for r in yards:
		if r.has_point(p):
			return true
	return false


## So viele Meter liegt die Fahrbahn unter einem Rad tiefer als das Gelände: Schlaglöcher. Reine Funktion
## des Orts, also auf jedem Rechner gleich (Van.dip_provider).
func dip(p: Vector3, _surface: Variant = null) -> float:
	return wear.dip(p)


# --- Höfe ----------------------------------------------------------------------------------------

## Markierungen der Höfe in Weltkoordinaten: {"way", "kind", "pts" (Ecken, konvex), "wear", "size" (halbe
## Maße, nur bei Rechtecken)}.
func yard_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m: Array in YARD_MARKS:
		var r: Rect2 = m[2]
		out.append(_yard_mark(m[0], m[1], [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)], m[3]))
		out[-1].size = r.size * 0.5
	for a: Array in YARD_ARROWS:
		var mid: Vector2 = a[1]
		var d := Vector2(1.0, a[2])
		out.append(_yard_mark(a[0], RoadWear.LINE, [mid + Vector2(-0.08, -0.9) * d, mid + Vector2(0.08, -0.9) * d, mid + Vector2(0.08, 0.1) * d, mid + Vector2(-0.08, 0.1) * d], 0.5))
		out.append(_yard_mark(a[0], RoadWear.LINE, [mid + Vector2(-0.28, 0.1) * d, mid + Vector2(0.28, 0.1) * d, mid + Vector2(0.0, 0.7) * d], 0.5))
	for k: int in YARD_HATCH.count:
		for side: float in [-1.0, 1.0]:
			var x: float = side * YARD_HATCH.x
			var y: float = YARD_HATCH.from + k * 0.45
			out.append(_yard_mark(YARD_HATCH.site, RoadWear.LINE_YELLOW, [Vector2(x, y), Vector2(x + side * 0.34, y + 0.17), Vector2(x + side * 0.34, y + 0.36), Vector2(x, y + 0.19)], 0.3))
	return out


func _yard_mark(site: StringName, kind: int, local: Array, worn: float) -> Dictionary:
	for s: Dictionary in WayPlan.SITES:
		if s.id == site:
			var front: Vector2 = s.front
			var pts := PackedVector2Array()
			for p: Vector2 in local:
				pts.append(Vector2(s.at) + Vector2(front.y, front.x) * p.x + front * p.y)
			return {"way": ways.of_id(site), "kind": kind, "pts": pts, "wear": worn}
	return {}


# --- Hauswände und Trampelpfade --------------------------------------------------------------------

func _skirts() -> void:
	skirts.append({"rect": HOME, "wide": 0.45, "surface": &"gravel", "cut": GARAGE})
	skirts.append({"rect": GARAGE, "wide": 0.4, "surface": &"gravel", "cut": HOME})
	skirts.append({"rect": Rect2(TownPlan.HALL.x - 8.25, TownPlan.HALL.z - 6.25, 16.5, 12.5), "wide": 0.6, "surface": &"earth"})
	skirts.append({"rect": Rect2(TownPlan.SHOP.x - 6.0, TownPlan.SHOP.z + 4.1, 12.0, 9.2), "wide": 0.5, "surface": &"gravel"})
	for lot in town.lots:
		if lot.kind in SKIRT_KINDS:
			skirts.append({"rect": TownPlan.footprint(lot), "wide": _rng.randf_range(SKIRT.x, SKIRT.y),
				"surface": &"gravel" if _rng.randf() < 0.5 else &"earth"})


func _is_open(p: Vector2, margin := 0.6) -> bool:
	if layout.roads.on_road(p.x, p.y, StreetPlan.WALK + 0.1) or layout.height(p.x, p.y) < ValleyLayout.WATER_LEVEL + 0.3:
		return false
	for r in TownPlan.RESERVED:
		if r.has_point(p):
			return false
	for lot in town.lots:
		if TownPlan.footprint(lot).grow(margin).has_point(p):
			return false
	return ways.at(p, 0.2).is_empty()


## Legt einen Pfad an, wenn unterwegs nichts steht. fades: Er verliert sich zum Ende hin in der Wiese.
func _trail(from: Vector2, to: Vector2, sway: float, fades := false) -> bool:
	var length := from.distance_to(to)
	var dir := (to - from) / length
	var line := PackedVector2Array([from])
	var n := maxi(2, roundi(length / 7.0))
	for i in range(1, n):
		line.append(from.lerp(to, float(i) / n) + Vector2(-dir.y, dir.x) * _rng.randf_range(-sway, sway))
	line.append(to)
	line = RoadNetwork.chaikin(line, 3)
	var last := layout.height(from.x, from.y)
	for i in range(2, line.size() - 1):
		var h := layout.height(line[i].x, line[i].y)
		if not _is_open(line[i]) or absf(h - last) > 0.5 * line[i].distance_to(line[i - 1]) + 0.1:
			return false
		last = h
	trails.append({"line": line, "half": TRAIL_HALF * _rng.randf_range(0.8, 1.3), "fades": fades})
	return true


## Abkürzungen über den Rasen an Straßenecken: Niemand läuft außen herum.
func _corner_trails() -> void:
	var net := layout.roads
	for j in net.junctions:
		if j.link or net.roads[j.host].kind != RoadNetwork.TOWN:
			continue
		var host: int = j.host
		var s: float = net.nearest_on(host, j.pos).s
		for bi: int in j.roads:
			if bi == host or net.roads[bi].kind != RoadNetwork.TOWN:
				continue
			var sb: float = net.nearest_on(bi, j.pos).s
			var out := net.direction_at(bi, sb) * (1.0 if sb < 1.0 else -1.0)
			for side: float in [-1.0, 1.0]:
				if _rng.randf() < 0.4:
					continue
				var along := net.direction_at(host, s) * side
				var a: float = float(net.roads[bi].half) + StreetPlan.WALK + _rng.randf_range(6.0, 9.0)
				var b: float = float(net.roads[host].half) + StreetPlan.WALK + _rng.randf_range(5.0, 8.0)
				var pos: Vector2 = j.pos
				_trail(pos + along * a + out * (float(net.roads[host].half) + StreetPlan.WALK - 0.1),
					pos + along * (float(net.roads[bi].half) + StreetPlan.WALK - 0.1) + out * b, 0.35)


## Wo eine Ortsstraße im Grünen endet, läuft ein Pfad ins Tal weiter.
func _end_trails() -> void:
	var net := layout.roads
	for ri in net.roads.size():
		var r: Dictionary = net.roads[ri]
		if r.kind != RoadNetwork.TOWN:
			continue
		for end: float in [0.0, r.length]:
			var p := net.point_at(ri, end)
			var joined := false
			for j in net.junctions:
				joined = joined or (ri in j.roads and p.distance_to(j.pos) < 2.0)
			if joined:
				continue
			var out := net.direction_at(ri, end) * (-1.0 if end == 0.0 else 1.0)
			for _try in 6:
				var dir := out.rotated(_rng.randf_range(-0.7, 0.7))
				if _trail(p + out * (float(r.half) + StreetPlan.WALK - 0.1), p + dir * _rng.randf_range(35.0, 70.0), 3.0, true):
					break
