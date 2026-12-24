class_name CityPlan
extends RefCounted
## Wo in der Stadt welche Deko steht, ohne Nodes und reproduzierbar (fester Seed, gleiche Karte =
## gleiche Stadt bei allen). Sucht sich die Orte selbst: gerade Stücke und Kreuzungen aus dem
## Straßennetz, ebene freie Flächen neben der Straße, Parzellen nach ihrer Art. Was eine Karte nicht
## hat (Marktplatz, Park, Büros), fehlt einfach oder zieht woanders hin.
##
## Aufgestellt wird in Gruppen mit Zusammenhang. Jede Gruppe hat einen Rahmen: -Z zeigt zur Straße,
## +X nach rechts. Frei bleiben Fahrbahn, Gehweg, Zufahrten, Tore, Haustüren und Kreuzungen.
##
## groups: {"kind", "pos" (Mitte), "yaw", "size" (Breite × Tiefe)}
## items:  {"model", "xf", "solid" (Box auf dem Boden), "color", "group"}
## blocks: {"xf", "size"} zusätzliche Kollision
## people, flocks: Blobs und Tauben, die CityDecor nur in der Nähe zeigt

const SEED := 2019                 ## seit damals kommt das Glasfaser
const WALK := 1.8                  ## Bordstein und Gehweg ab Fahrbahnrand, bleiben frei
const STEP := 1.1                  ## Abstand der Prüfpunkte in einer Fläche
const STRAIGHT := 0.997            ## Kosinus der erlaubten Krümmung über die Länge einer Gruppe
const STOP_GAP := 150.0            ## Mindestabstand zweier Haltestellen
const MAX_STOPS := 4
const CABINET_STEP := 85.0
const PLAZA_MIN := 18.0            ## schmalere freizuhaltende Flächen sind Wege, keine Plätze

const BIKES: Array[Color] = [Color("d1495b"), Color("3f7cac"), Color("e9a23b"), Color("4a8f6d"), Color("5b5870")]
const CABINETS: Array[Color] = [Color("9aa89a"), Color("a9a9b4"), Color("b3a58c")]
const FLAGS: Array[Color] = [Color("3f7cac"), Color("e9a23b"), Color("4a8f6d")]
const FLOWERS: Array[Color] = [Color("e76f7a"), Color("f2c14e"), Color("c77dba")]
const BACKDROPS: Array[Color] = [Color("e8b04a"), Color("5f9ec4"), Color("d98a7a")]
const BUS_ROOF := Color("4a8f6d")
const SCOOTER := Color("5fb89a")
const MACHINE := Color("f0a93c")
const RED := Color("c8453f")
const CHARGER := Color("4f9fc0")
const PIGEON := Color("9aa3b8")

## Bauten ohne Eingang, vor denen etwas stehen darf
const QUIET: Array[StringName] = [&"pylon", &"smokestack", &"containers", &"crane", &"water_tower", &"turbine",
	&"cooling_tower", &"solar_field", &"lighthouse", &"fountain", &"pavilion", &"arch"]
## Hier will jemand hin: Haltestellen nur in ihrer Nähe
const BUSY: Array[StringName] = [&"house", &"office", &"cafe", &"diner", &"townhall", &"warehouse", &"store"]

var spots: DecorSpots
var town: TownPlan
var layout: ValleyLayout
var net: RoadNetwork
var groups: Array[Dictionary] = []
var items: Array[Dictionary] = []
var blocks: Array[Dictionary] = []
var people: Array[Dictionary] = []      ## {"role", "xf"}
var flocks: Array[Dictionary] = []      ## {"pos" (Vector3), "radius", "count"}
var _rng := RandomNumberGenerator.new()
var _crossings := {}                    ## Straße → PackedVector2Array, siehe _crossings_of()
var _lanes: Array[Dictionary] = []      ## Wege, die frei bleiben: {"from", "dir", "length", "half"}
var _keep: Array[Rect2] = []            ## Flächen, die frei bleiben
var _solid_rects: Array[Rect2] = []     ## Parzellen und feste Orte
var _plazas: Array[Rect2] = []          ## Plätze der Karte (TownPlan.OPEN, falls vorhanden)
var _parks: Array[Rect2] = []


func _init(free_spots: DecorSpots, seed_value := SEED) -> void:
	spots = free_spots
	town = spots.town
	layout = spots.layout
	net = layout.roads
	_rng.seed = seed_value
	WorldBake.plan("city", self, [&"groups", &"items", &"blocks", &"people", &"flocks", &"_keep", &"_lanes", &"_solid_rects"], _place_all, spots)


func _place_all() -> void:
	_read_map()
	_bus_stops()
	_cloud_plaza()
	_founder_plaza()
	_playground()
	_roadworks()
	_advertising()
	_meters()
	_cargo_bike()
	_posters()
	_cabinets()


func of_kind(kind: StringName) -> Array[Dictionary]:
	return groups.filter(func(g: Dictionary) -> bool: return g.kind == kind)


## Konstante der Karte, die es vielleicht noch nicht gibt.
static func map_const(name: String, fallback: Variant) -> Variant:
	return (TownPlan as GDScript).get_script_constant_map().get(name, fallback)


# --- Was frei bleibt ----------------------------------------------------------------------------

func _read_map() -> void:
	for r: Rect2 in map_const("OPEN", []):
		if minf(r.size.x, r.size.y) >= PLAZA_MIN:
			_plazas.append(r)
		else:
			_keep.append(r.grow(0.5))
	var park: Variant = map_const("PARK", null)
	if park is Rect2:
		_parks.append(park)
	for p: Dictionary in map_const("PLOTS", []):
		_keep.append(Rect2(Vector2(p.center) - Vector2(p.size) * 0.5, p.size).grow(1.0))
		if p.has("access"):
			_keep.append(Rect2(Vector2(p.access) - Vector2.ONE * 6.0, Vector2.ONE * 12.0))
	_solid_rects.append_array(TownPlan.RESERVED)
	for lot in town.lots:
		_solid_rects.append(TownPlan.footprint(lot))
	# Garage, Halle, Händler: volle Breite bis über die Straße, dort schwenkt der Van ein
	for r in TownPlan.RESERVED:
		var c := r.get_center()
		var n := net.nearest(c.x, c.y)
		if n.road < 0:
			continue
		var hit := net.point_at(n.road, n.s)
		var dir := (hit - c).normalized()
		var side := absf(dir.y) * r.size.x * 0.5 + absf(dir.x) * r.size.y * 0.5
		_lane(c, dir, c.distance_to(hit) + float(net.roads[n.road].half) + 5.0, side)
	for lot in town.lots:
		if lot.kind in QUIET:
			continue
		var front := TownPlan.front(lot)
		var right := Vector2(front.y, -front.x)
		var n := int(float(lot.size.x) / TownPlan.MODULE)
		var at := 0.0
		var half := float(lot.size.x) * 0.5
		var length := 10.0
		match lot.kind:
			&"cafe", &"diner":                             # davor stehen Tische
				length = 5.6
			&"house", &"office":                          # Tür im mittleren Modul, wie Scenery sie baut
				at = -float(lot.size.x) * 0.5 + TownPlan.MODULE * (n / 2 + 0.5)
				half = 1.1 if lot.kind == &"house" else 2.2
				length = 8.0
			&"store":                                       # Schiebetür in der Mitte
				half = 2.4
				length = 9.0
			&"warehouse", &"factory":                        # Tor im Doppelmodul
				at = -float(lot.size.x) * 0.5 + TownPlan.MODULE * (maxi(0, n / 2 - 1) + 1.0)
				half = 3.8
				length = 14.0
		_lane(Vector2(lot.pos) + front * float(lot.size.y) * 0.5 + right * at, front, length, half)


func _lane(from: Vector2, dir: Vector2, length: float, half: float) -> void:
	var box := Rect2(from, Vector2.ZERO).expand(from + dir * length).grow(half)
	_lanes.append({"from": from, "dir": dir, "length": length, "half": half, "box": box})


## Liegt der Punkt auf einer Zufahrt, vor einer Tür oder auf einem Weg?
func in_the_way(p: Vector2) -> bool:
	return _blocked(p, _lanes)


func _blocked(p: Vector2, ways: Array[Dictionary]) -> bool:
	for r in _keep:
		if r.has_point(p):
			return true
	for l in ways:
		var rel: Vector2 = p - Vector2(l.from)
		var along := rel.dot(l.dir)
		if along >= 0.0 and along <= float(l.length) and absf(rel.cross(l.dir)) < float(l.half):
			return true
	return false


static func to_world(center: Vector2, yaw: float, local: Vector2) -> Vector2:
	return center + local.rotated(-yaw)


## Drehung, bei der die Vorderseite (-Z) in Richtung dir (x, z) zeigt.
static func facing(dir: Vector2) -> float:
	return atan2(-dir.x, -dir.y)


## Prüfpunkte einer gedrehten Fläche, Ränder eingeschlossen.
static func samples(center: Vector2, yaw: float, size: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var nx := maxi(1, ceili(size.x / STEP))
	var nz := maxi(1, ceili(size.y / STEP))
	for i in nx + 1:
		for k in nz + 1:
			out.append(to_world(center, yaw, Vector2((float(i) / nx - 0.5) * size.x, (float(k) / nz - 0.5) * size.y)))
	return out


## Ist die ganze Fläche frei und eben genug (level: erlaubter Höhenunterschied in Metern)?
## Billige Prüfungen zuerst, Parzellen und Wege vorab auf die Umgebung eingegrenzt: Beim Laden
## werden Hunderte Flächen geprüft.
func area_free(center: Vector2, yaw: float, size: Vector2, level: float, road_gap := WALK, lot_gap := 0.4) -> bool:
	BuildPulse.beat()
	var reach := size.length() * 0.5 + 1.0
	var box := Rect2(center - Vector2.ONE * reach, Vector2.ONE * reach * 2.0)
	var near: Array[Rect2] = []
	for r in _solid_rects:
		if r.intersects(box):
			near.append(r.grow(lot_gap))
	var ways: Array[Dictionary] = []
	for l in _lanes:
		if (l.box as Rect2).intersects(box):
			ways.append(l)
	# Erst Mitte, Ecken und Kanten: Die meisten Flächen scheitern schon hier
	var probe := PackedVector2Array([center])
	for x in [-0.5, 0.0, 0.5]:
		for z in [-0.5, 0.0, 0.5]:
			probe.append(to_world(center, yaw, Vector2(size.x * x, size.y * z)))
	return _points_free(probe, near, ways, level, road_gap) and _points_free(samples(center, yaw, size), near, ways, level, road_gap)


func _points_free(points: PackedVector2Array, near: Array[Rect2], ways: Array[Dictionary], level: float, road_gap: float) -> bool:
	for p in points:
		for r in near:
			if r.has_point(p):
				return false
		if _blocked(p, ways):
			return false
	for p in points:
		if spots.is_taken(p, 0.3) or net.on_road(p.x, p.y, road_gap + 0.3):
			return false
	var low := INF
	var high := -INF
	for p in points:
		var h := layout.height(p.x, p.y)
		low = minf(low, h)
		high = maxf(high, h)
		if high - low > level or h < ValleyLayout.WATER_LEVEL + 0.2 or layout.water_weight(p.x, p.y) > 0.01:
			return false
	return true


# --- Gruppen und Teile --------------------------------------------------------------------------

func _group(kind: StringName, center: Vector2, yaw: float, size: Vector2) -> int:
	groups.append({"kind": kind, "pos": center, "yaw": yaw, "size": size})
	for p in samples(center, yaw, size):
		spots.claim(p, STEP * 0.5)
	return groups.size() - 1


## Teil einer Gruppe auf das Gelände stellen (x, z im Rahmen der Gruppe).
func _put(gi: int, model: StringName, x: float, z: float, yaw := 0.0, color := Color.WHITE, solid := Vector3.ZERO, lift := 0.0) -> Transform3D:
	var g := groups[gi]
	var xf := spots.ground(to_world(g.pos, g.yaw, Vector2(x, z)), float(g.yaw) + yaw)
	xf.origin.y += lift
	items.append({"model": model, "xf": xf, "solid": solid, "color": color, "group": gi})
	if solid != Vector3.ZERO and lift == 0.0:
		_cover(xf, Vector2(solid.x, solid.z))
	return xf


## Unter diesem Teil wächst kein Gras.
func _cover(xf: Transform3D, size: Vector2) -> void:
	spots.cover(Vector2(xf.origin.x, xf.origin.z), size * 0.5, Vector2(xf.basis.x.x, xf.basis.x.z).normalized())


## Kollision an einem aufgestellten Teil: Mitte und Maße in dessen Koordinaten.
func _wall(xf: Transform3D, at: Vector3, size: Vector3, yaw := 0.0) -> void:
	blocks.append({"xf": xf * Transform3D(Basis(Vector3.UP, yaw), at), "size": size})


func _person(role: StringName, xf: Transform3D) -> void:
	people.append({"role": role, "xf": xf})


## Umgekippter Roller: liegt auf Lenker und Trittbrett.
func _tipped(gi: int, x: float, z: float, yaw: float) -> void:
	var g := groups[gi]
	var xf := spots.ground(to_world(g.pos, g.yaw, Vector2(x, z)), float(g.yaw) + yaw)
	xf = xf * Transform3D(Basis(Vector3.BACK, 1.39), Vector3(0, 0.055, 0))
	items.append({"model": &"scooter", "xf": xf, "solid": Vector3.ZERO, "color": SCOOTER, "group": gi})


# --- Orte an der Straße ---------------------------------------------------------------------------

func _beside(ri: int, s: float, side: float, out: float) -> Vector2:
	var d := net.direction_at(ri, s)
	return net.point_at(ri, s) + Vector2(-d.y, d.x) * side * (net.half_at(ri, s) + out)


## Drehung für etwas am Straßenrand, das zur Fahrbahn schaut.
func _to_road(ri: int, s: float, side: float) -> float:
	var d := net.direction_at(ri, s)
	return facing(Vector2(-d.y, d.x) * -side)


## Gerade, ohne Kreuzung, Brücke oder Tunnel auf length Metern um s?
func _open_road(ri: int, s: float, length: float, clear: float) -> bool:
	var r := net.roads[ri]
	var a := s - length * 0.5
	var b := s + length * 0.5
	if a < 3.0 or b > float(r.length) - 3.0 or net.direction_at(ri, a).dot(net.direction_at(ri, b)) < STRAIGHT:
		return false
	for c: Vector2 in _crossings_of(ri):
		if c.x > a - c.y - clear and c.x < b + c.y + clear:
			return false
	if net.has_method(&"span_at"):
		for at: float in [a, s, b]:
			if net.call(&"span_at", ri, at) != &"":
				return false
	return true


## Kreuzungen einer Straße als (s, halbe Breite der breitesten Querstraße), einmal gesucht.
func _crossings_of(ri: int) -> PackedVector2Array:
	if not _crossings.has(ri):
		var list := PackedVector2Array()
		for j: Dictionary in net.junctions:
			if ri not in j.roads:
				continue
			var wide := 0.0
			for other: int in j.roads:
				if other != ri:
					wide = maxf(wide, net.roads[other].half)
			list.append(Vector2(net.nearest_on(ri, j.pos).s, wide))
		_crossings[ri] = list
	return _crossings[ri]


## Kandidaten am Straßenrand (out: Mitte der Fläche ab Fahrbahnrand), nach cost(Vector2) sortiert.
## Ungeprüft: Wer sie durchgeht, fragt _fits() erst, wenn der Abstand zu den anderen stimmt.
func _roadside(size: Vector2, out: float, kinds: Array, cost: Callable, step := 2.0) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for ri in net.roads.size():
		if net.roads[ri].kind not in kinds:
			continue
		var s := size.x * 0.5 + 3.0
		while s < float(net.roads[ri].length) - size.x * 0.5 - 3.0:
			for side: float in [-1.0, 1.0]:
				var p := _beside(ri, s, side, out)
				var c := float(cost.call(p))
				if c < INF:
					found.append({"ri": ri, "s": s, "side": side, "pos": p, "yaw": _to_road(ri, s, side), "out": out, "cost": c})
			s += step
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.cost < b.cost)
	return found


## Passt die Gruppe an diesen Kandidaten?
func _fits(f: Dictionary, size: Vector2, level: float, clear: float) -> bool:
	return _open_road(f.ri, f.s, size.x, clear) and area_free(f.pos, f.yaw, size, level, minf(WALK, float(f.out) - size.y * 0.5 - 0.32))


## Bester Platz für eine große Fläche: erst in den bevorzugten Rechtecken, dann neben Straßen, je
## näher an der Fahrbahn und an near, desto besser. Leer, wenn es keinen gibt.
func _find_area(size: Vector2, level: float, rects: Array[Rect2], near: Array[Vector2], reach: float) -> Dictionary:
	for r in rects:
		var found: Array[Dictionary] = []
		var c := r.get_center()
		var x := r.position.x + 1.0
		while x < r.end.x:
			var z := r.position.y + 1.0
			while z < r.end.y:
				var p := Vector2(x, z)
				var hit := net.nearest(x, z)
				var dir := (net.point_at(hit.road, hit.s) - p) if hit.road >= 0 else Vector2.UP
				# An den Achsen des Platzes ausrichten
				dir = Vector2(signf(dir.x), 0) if absf(dir.x) > absf(dir.y) else Vector2(0, signf(dir.y))
				var turned := size if absf(dir.y) > 0.5 else Vector2(size.y, size.x)
				if r.grow(-0.3).encloses(Rect2(p - turned * 0.5, turned)):
					found.append({"pos": p, "yaw": facing(dir), "cost": p.distance_to(c)})
				z += 1.5
			x += 1.5
		found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.cost < b.cost)
		for f in found:
			if area_free(f.pos, f.yaw, size, level):
				return f
	var beside: Array[Dictionary] = []
	for ri in net.roads.size():
		var s := size.x * 0.5 + 3.0
		while s < float(net.roads[ri].length) - size.x * 0.5 - 3.0:
			# Weit weg von allem: ganzes Stück überspringen
			if _nearest_of(near, net.point_at(ri, s)) > reach + 40.0:
				s += 3.0
				continue
			for side: float in [-1.0, 1.0]:
				for k in 5:
					var out := WALK + 0.6 + size.y * 0.5 + k * 4.0
					var p := _beside(ri, s, side, out)
					var far := _nearest_of(near, p)
					if far < reach:
						beside.append({"ri": ri, "s": s, "pos": p, "yaw": _to_road(ri, s, side), "cost": far + k * 14.0})
			s += 3.0
	beside.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.cost < b.cost)
	for f in beside:
		if _open_road(f.ri, f.s, size.x * 0.6, 3.0) and area_free(f.pos, f.yaw, size, level):
			return f
	return {}


func _places_of(kinds: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for lot in town.lots:
		if lot.kind in kinds:
			out.append(lot.pos)
	return out


func _home() -> Vector2:
	return TownPlan.RESERVED[0].get_center()


static func _nearest_of(list: Array[Vector2], p: Vector2) -> float:
	var best := INF
	for q in list:
		best = minf(best, q.distance_to(p))
	return best


# --- Straßenraum ------------------------------------------------------------------------------------

## Ampeln an der größten Kreuzung im Ort: je Einmündung eine, rechts vor der Kreuzung.
## Haltestellen auf geraden Stücken, wo Leute wohnen oder arbeiten; die erste nahe der Garage.
func _bus_stops() -> void:
	var busy := _places_of(BUSY)
	var home := _home()
	var size := Vector2(6.2, 1.86)
	var chosen: Array[Vector2] = []
	var list := _roadside(size, 2.20, [RoadNetwork.TOWN], func(p: Vector2) -> float:
		return maxf(p.distance_to(home), 32.0) if _nearest_of(busy, p) < 40.0 else INF)
	for f in list:
		if chosen.size() >= MAX_STOPS:
			break
		if _nearest_of(chosen, f.pos) < STOP_GAP or not _fits(f, size, 0.14, 9.0):
			continue
		var gi := _group(&"haltestelle", f.pos, f.yaw, size)
		var xf := _put(gi, &"haltestelle", -0.45, 0.0, 0.0, BUS_ROOF)
		_wall(xf, Vector3(0, 1.25, 0.70), Vector3(3.6, 2.5, 0.10))
		_wall(xf, Vector3(-1.80, 1.1, 0.10), Vector3(0.18, 2.1, 1.24))
		_wall(xf, Vector3(0.28, 0.25, 0.43), Vector3(2.15, 0.50, 0.40))
		_put(gi, &"haltestellenschild", 2.35, -0.55, 0.0, BUS_ROOF, Vector3(0.08, 2.8, 0.08))
		if chosen.size() % 2 == 0:
			_person(&"wait", xf * Transform3D(Basis(Vector3.UP, -0.25), Vector3(0.95, 0.05, -0.32)))
			_person(&"sit", xf * Transform3D(Basis(), Vector3(-0.35, 0.40, 0.36)))
		else:
			_tipped(gi, 2.25, 0.35, 1.2)
		chosen.append(f.pos)


## Fußpunkte der Ampeln an der Kreuzung, die der Garage am nächsten liegt.
func _signals() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var best := INF
	var home := _home()
	for ji: int in town.signals.programs:
		var at: Vector2 = town.junctions.nodes[ji].pos
		if at.distance_to(home) < best:
			best = at.distance_to(home)
			out.clear()
			for s in town.signals.stands:
				if s.ji == ji and s.part == SignalPlan.Part.POLE:
					out.append(s.pos)
	return out


## Litfaßsäule nahe der Ampelkreuzung, sonst an der ersten Haltestelle.
func _advertising() -> void:
	var near := _signals()
	for g in groups:
		if g.kind == &"haltestelle" and near.is_empty():
			near.append(g.pos)
	if near.is_empty():
		return
	var size := Vector2(1.7, 1.7)
	for f in _roadside(size, 3.0, [RoadNetwork.TOWN], func(p: Vector2) -> float:
			var d := _nearest_of(near, p)
			return d if d < 60.0 else INF, 1.5):
		if _fits(f, size, 0.16, 2.0):
			var gi := _group(&"litfass", f.pos, f.yaw, size)
			_put(gi, &"litfass", 0, 0, 0.0, Color.WHITE, Vector3(1.24, 3.2, 1.24))
			return


## Drei Parkuhren in einer Reihe, wo man parken möchte: vor Café, Büros und Rathaus.
func _meters() -> void:
	var goals := _places_of([&"cafe", &"townhall", &"office"])
	var rows: Array[Vector2] = []
	var size := Vector2(11.0, 0.4)
	for f in _roadside(size, 0.55, [RoadNetwork.TOWN], func(p: Vector2) -> float:
			var d := _nearest_of(goals, p)
			return d if d < 34.0 else INF):
		if rows.size() >= 3:
			return
		if _nearest_of(rows, f.pos) < 45.0 or not _fits(f, size, 0.9, 6.0):
			continue
		var gi := _group(&"parkuhren", f.pos, f.yaw, size)
		for k in 3:
			_put(gi, &"parkuhr", (k - 1) * 5.0, 0.0, PI, RED if k == 1 else Color("6f7f94"), Vector3(0.14, 1.4, 0.14))
		rows.append(f.pos)


## Lastenrad vor dem Café (oder dem ersten Büro): Umzug eines Start-ups.
func _cargo_bike() -> void:
	var goals := _places_of([&"cafe"])
	if goals.is_empty():
		goals = _places_of([&"office", &"diner"])
	var size := Vector2(2.7, 1.0)
	for f in _roadside(size, 2.45, [RoadNetwork.TOWN, RoadNetwork.COUNTRY], func(p: Vector2) -> float:
			var d := _nearest_of(goals, p)
			return d if d < 40.0 else INF):
		if _fits(f, size, 0.16, 4.0):
			var gi := _group(&"lastenrad", f.pos, f.yaw, size)
			_put(gi, &"lastenrad", 0.35, 0.0, PI * 0.5, Color("e9a23b"), Vector3(0.6, 0.95, 2.3))
			return


## Wahlplakate zu dritt, damit man vergleichen kann. In der Nähe von Kreuzung und Haltestellen.
func _posters() -> void:
	var near := _signals()
	for g in groups:
		if g.kind == &"haltestelle":
			near.append(g.pos)
	var rows: Array[Vector2] = []
	var size := Vector2(4.0, 0.5)
	for f in _roadside(size, 2.35, [RoadNetwork.TOWN], func(p: Vector2) -> float:
			var d := _nearest_of(near, p)
			return absf(d - 14.0) if d < 45.0 else INF):
		if rows.size() >= 5:
			return
		if _nearest_of(rows, f.pos) < 38.0 or not _fits(f, size, 0.22, 4.0):
			continue
		var gi := _group(&"wahlplakate", f.pos, f.yaw, size)
		for k in 3:
			var turn := _rng.randf_range(-0.10, 0.10)
			_put(gi, [&"wahlplakat_a", &"wahlplakat_b", &"wahlplakat_c"][(k + rows.size()) % 3], (k - 1) * 1.32, 0.0, turn, BACKDROPS[(k + rows.size()) % 3], Vector3(0.95, 1.7, 0.08))
		rows.append(f.pos)


## Verteilerkästen fürs Glasfaser, das nicht kommt: alle CABINET_STEP Meter. Einer steht offen.
func _cabinets() -> void:
	var done: Array[Vector2] = []
	var home := _home()
	var size := Vector2(1.5, 0.62)
	for f in _roadside(size, 2.16, [RoadNetwork.TOWN], func(p: Vector2) -> float:
			return maxf(p.distance_to(home), 24.0), 2.5):
		if _nearest_of(done, f.pos) < CABINET_STEP or not _fits(f, size, 0.14, 5.0):
			continue
		var open := done.size() == 1
		var gi := _group(&"verteiler", f.pos, f.yaw, size)
		_put(gi, &"verteiler_offen" if open else &"verteiler", 0.0, 0.0, 0.0, CABINETS[done.size() % CABINETS.size()], Vector3(1.25, 1.35, 0.42))
		done.append(f.pos)


# --- Plätze -----------------------------------------------------------------------------------------

## „The Cloud“: Brunnen zwischen den Büros, dazu Bäume mit Rundbank, Fahnen, Räder und Ladesäule.
func _cloud_plaza() -> void:
	var size := Vector2(15.0, 13.4)
	var f := _find_area(size, 0.10, [], _places_of([&"office", &"cafe", &"warehouse"]), 90.0)
	if f.is_empty():
		return
	var gi := _group(&"wolkenplatz", f.pos, f.yaw, size)
	_pave(gi, 0.0, 0.6, 1.0)
	var fountain := _put(gi, &"brunnen", 0.0, 0.6)
	for k in 8:                                         # Beckenrand; hineinspringen geht
		var a := TAU * k / 8.0
		_wall(fountain, Vector3(cos(a) * 2.68, 0.27, sin(a) * 2.68), Vector3(0.40, 0.54, 2.25), -a)
	_wall(fountain, Vector3(0, 1.4, 0), Vector3(0.2, 2.8, 0.2))
	_put(gi, &"brunnen_wasser", 0.0, 0.6)
	_put(gi, &"brunnen_regen", 0.0, 0.6)       # baut CityDecor selbst
	for s: float in [-1.0, 1.0]:
		var ring := _put(gi, &"pflanzring", s * 5.75, 2.9, s, FLOWERS[0 if s < 0.0 else 1])
		for k in 3:
			_wall(ring, Vector3(0, 0.24, 0), Vector3(3.0, 0.48, 1.7), k * PI / 3.0)
		_wall(ring, Vector3(0, 1.0, 0), Vector3(0.5, 2.0, 0.5))
	for k in 3:
		_put(gi, &"fahnenmast", (k - 1) * 2.6, 6.0, 0.0, Color.WHITE, Vector3(0.2, 6.0, 0.2))
		_put(gi, &"fahne", (k - 1) * 2.6 + 0.05, 6.0, 0.0, FLAGS[k], Vector3.ZERO, 6.72)
	# Räder: drei, die jemandem gehören, und eines, das einmal jemandem gehörte
	var rack := _put(gi, &"radbuegel", -4.9, -4.6)
	for k in 5:
		_wall(rack, Vector3(-1.40 + k * 0.70, 0.45, 0), Vector3(0.05, 0.9, 0.56))
	for k in 3:
		var i: int = [0, 1, 3][k]
		_put(gi, &"rad", -6.30 + i * 0.70 + 0.13, -4.62, [0.0, PI, 0.0][k] + 0.03 * (k - 1), BIKES[k], Vector3(0.34, 0.95, 1.6))
	_put(gi, &"rad_rest", -4.9 + 1.40 - 0.05, -4.42)
	# Eine Ladesäule für alle
	_put(gi, &"ladesaeule", 5.9, -3.4, 0.0, CHARGER, Vector3(0.5, 1.6, 0.32))
	_put(gi, &"kabelkette", 3.95, -4.05, PI - 0.18)
	_put(gi, &"scooter", 4.9, -2.9, 0.4, SCOOTER, Vector3(0.4, 1.0, 0.9))
	_put(gi, &"scooter", 6.7, -3.9, -0.3, SCOOTER, Vector3(0.4, 1.0, 0.9))
	_tipped(gi, 6.5, -5.3, 1.9)
	_tipped(gi, 2.2, -5.7, -0.7)
	_flock(gi, -1.2, -4.0, 1.5, 6)


## Der Gründer in Bronze mit Publikum: Tauben, Straßenmusik, Schach, Bücherzelle und Aushang.
func _founder_plaza() -> void:
	var size := Vector2(13.6, 11.0)
	var f := _find_area(size, 0.10, _plazas, [_home()], 420.0)
	if f.is_empty():
		return
	var gi := _group(&"gruenderplatz", f.pos, f.yaw, size)
	_pave(gi, 0.0, 0.7, 0.78)
	var statue := _put(gi, &"denkmal", 0.0, 1.1)
	_wall(statue, Vector3(0, 0.15, 0), Vector3(2.5, 0.32, 2.5))
	_wall(statue, Vector3(0, 1.5, 0), Vector3(1.6, 3.0, 1.6))
	_put(gi, &"taube", 0.03, 1.06, 0.5, PIGEON, Vector3.ZERO, 3.115)      # auf dem Kopf, fliegt nie weg
	_put(gi, &"buecherzelle", 5.7, 3.2, -0.35, RED, Vector3(1.05, 2.5, 1.05))
	_put(gi, &"aushang", -5.3, 3.4, 0.35, Color.WHITE, Vector3(1.95, 2.2, 0.16))
	var table := _put(gi, &"schachtisch", 4.4, -2.2, PI * 0.5 + 0.2)
	_wall(table, Vector3(0, 0.38, 0), Vector3(0.92, 0.76, 0.92))
	for z: float in [-0.88, 0.88]:
		_wall(table, Vector3(0, 0.24, z), Vector3(0.4, 0.48, 0.4))
	# Der Computer sitzt hinten und wartet auf den nächsten Zug
	items.append({"model": &"schachcomputer", "xf": table * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.49, -0.88)), "solid": Vector3.ZERO, "color": Color("8d93ab"), "group": gi})
	_person(&"chess", table * Transform3D(Basis(), Vector3(0, 0.42, 0.90)))
	var case := _put(gi, &"koffer", -4.1, -3.9, 0.12)
	_put(gi, &"verstaerker", -5.5, -2.3, -0.3, Color.WHITE, Vector3(0.44, 0.42, 0.26))
	_person(&"music", Transform3D(case.basis, spots.ground(to_world(f.pos, f.yaw, Vector2(-4.2, -2.6))).origin))
	_flock(gi, 0.2, -3.0, 1.7, 9)


## Runde Pflasterfläche, wo die Karte keinen Belag hat.
func _pave(gi: int, x: float, z: float, scale: float) -> void:
	var g := groups[gi]
	var p := to_world(g.pos, g.yaw, Vector2(x, z))
	if layout.has_method(&"paving") and (layout.call(&"paving", p.x, p.y) as Color).a > 0.5:
		return
	var xf := spots.ground(p, float(g.yaw))
	xf.basis = xf.basis.scaled_local(Vector3(scale, 1.0, scale))
	items.append({"model": &"pflaster", "xf": xf, "solid": Vector3.ZERO, "color": Color.WHITE, "group": gi})


func _flock(gi: int, x: float, z: float, radius: float, count: int) -> void:
	var p := to_world(groups[gi].pos, groups[gi].yaw, Vector2(x, z))
	flocks.append({"pos": spots.ground(p).origin, "radius": radius, "count": count, "yaw": float(groups[gi].yaw), "group": gi})


## Spielplatz im Park, sonst im Wohngebiet.
func _playground() -> void:
	var size := Vector2(13.4, 10.6)
	var f := _find_area(size, 0.12, _parks, [_home()], 420.0)
	if f.is_empty():
		return
	var gi := _group(&"spielplatz", f.pos, f.yaw, size)
	var swing := _put(gi, &"schaukel", -4.2, 2.9, 0.0, Color("3f7cac"))
	for s: float in [-1.0, 1.0]:
		_wall(swing, Vector3(s * 1.62, 1.1, 0), Vector3(0.14, 2.2, 1.5))
	for x: float in [-0.72, 0.72]:
		_put(gi, &"schaukel_sitz", -4.2 + x, 2.9, 0.0, Color.WHITE, Vector3.ZERO, 2.22)
	var slide := _put(gi, &"rutsche", 4.9, 2.7, 0.0, RED)
	_wall(slide, Vector3(0, 1.31, 0.63), Vector3(1.12, 0.10, 1.16))
	for s: float in [-1.0, 1.0]:
		_wall(slide, Vector3(s * 0.53, 1.3, 0.63), Vector3(0.10, 2.6, 1.16))
	blocks.append({"xf": slide * Transform3D(Basis(Vector3.RIGHT, 0.56), Vector3(0, 0.72, -0.90)), "size": Vector3(0.72, 0.10, 2.15)})
	blocks.append({"xf": slide * Transform3D(Basis(Vector3.RIGHT, 0.06), Vector3(0, 0.23, -2.15)), "size": Vector3(0.72, 0.10, 0.95)})
	blocks.append({"xf": slide * Transform3D(Basis(Vector3.RIGHT, -0.86), Vector3(0, 0.66, 1.52)), "size": Vector3(0.6, 0.08, 1.75)})
	var sand := _put(gi, &"sandkasten", 0.7, 3.0, 0.0, Color("e9a23b"))
	_cover(sand, Vector2(2.65, 2.65))
	for s: float in [-1.0, 1.0]:
		_wall(sand, Vector3(s * 1.24, 0.09, 0), Vector3(0.17, 0.20, 2.6))
		_wall(sand, Vector3(0, 0.09, s * 1.24), Vector3(2.6, 0.20, 0.17))
	_put(gi, &"wippe", -3.7, -2.9, 0.12, Color.WHITE, Vector3(0.5, 0.6, 0.4))
	_put(gi, &"wippe_balken", -3.7, -2.9, 0.12, Color("4a8f6d"), Vector3.ZERO, 0.50)
	_put(gi, &"federtier", 0.4, -2.4, 0.25, Color("4a8f6d"), Vector3(0.3, 0.8, 0.9))
	_put(gi, &"federtier", 2.5, -3.2, -0.30, Color("e76f7a"), Vector3(0.3, 0.8, 0.9))
	_person(&"kid", swing)


## Die ewige Glasfaser-Baustelle: abseits des Gehwegs, mit Loch, Bagger, Trommel und Schild.
func _roadworks() -> void:
	var size := Vector2(14.4, 5.0)
	var home := _home()
	for f in _roadside(size, WALK + 0.35 + size.y * 0.5, [RoadNetwork.TOWN, RoadNetwork.COUNTRY], func(p: Vector2) -> float:
			return maxf(p.distance_to(home), 45.0), 3.0):
		if not _fits(f, size, 0.16, 5.0):
			continue
		var gi := _group(&"baustelle", f.pos, f.yaw, size)
		var hole := _put(gi, &"baugrube", -1.5, -0.45)
		_put(gi, &"grube", -1.5, -0.45, 0.0, Color.WHITE, Vector3.ZERO, 0.035)
		_wall(hole, Vector3(0, 0.4, 0), Vector3(2.8, 0.8, 1.6))
		for x: float in [-2.65, -0.45]:
			_put(gi, &"absperrung", x, -2.05, _rng.randf_range(-0.05, 0.05), Color.WHITE, Vector3(2.0, 1.15, 0.25))
		_put(gi, &"absperrung", -3.75, -0.85, PI * 0.5 + 0.08, Color.WHITE, Vector3(2.0, 1.15, 0.25))
		_put(gi, &"erdhaufen", -1.7, 1.45, 0.3, Color.WHITE, Vector3(1.6, 0.6, 1.2))
		_put(gi, &"minibagger", 2.75, 0.0, PI * 0.5, MACHINE, Vector3(1.4, 2.2, 2.0))
		_put(gi, &"kabeltrommel", 5.9, 1.05, 0.55, Color.WHITE, Vector3(1.0, 1.45, 1.4))
		_put(gi, &"bauschild", -5.75, 0.35, 0.10, Color.WHITE, Vector3(2.5, 2.4, 0.2))
		for at: Vector2 in [Vector2(1.05, -2.0), Vector2(2.7, -2.15), Vector2(4.4, -2.0), Vector2(6.1, -1.7), Vector2(6.8, -0.4)]:
			_put(gi, &"kegel", at.x, at.y, _rng.randf() * TAU, Color.WHITE, Vector3(0.28, 0.55, 0.28))
		_person(&"digger", hole * Transform3D(Basis(Vector3.UP, 0.5), Vector3(-0.62, -0.62, 0.12)))
		return
