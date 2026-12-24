class_name DecorSpots
extends RefCounted
## Freie Plätze für Deko im Freien, ohne Szene testbar. Hält Abstand zu Straßen, Wegen, Parzellen,
## Wasser, Bäumen und zu allem, was andere Deko schon belegt hat. Dieselben Daten auf Host und Gast ergeben
## dieselben Plätze; Zufall deshalb nur mit festem Seed.

const CELL := 8.0

var town: TownPlan
var layout: ValleyLayout
var paving: Material             ## damit malen Deko-Gruppen eigenen Boden (GroundLook.paved), in Tests leer
var ways: WayPlan                ## Auffahrten und Wege, bleiben frei
var nature: NaturePlan           ## in manchen Tests leer
var street: StreetPlan           ## in manchen Tests leer
var feet: Array[Rect2] = []      ## Grundflächen aller Parzellen (TownPlan.footprint)
var _taken := {}                 ## Vector2i → Array[Vector3] (x, z, Radius)
var _low: Array[Vector3] = []    ## Deko ohne Kollision (x, z, Radius), siehe mark_low()


func _init(plan: TownPlan, wild: NaturePlan = null, street_plan: StreetPlan = null) -> void:
	town = plan
	nature = wild
	street = street_plan
	for lot in town.lots:
		feet.append(TownPlan.footprint(lot))
	layout = plan.layout
	for t in Landmarks.taken(town):
		claim(Vector2(t.x, t.y), t.z)
	for land in HarborPlan.LAND:              # Anlegestellen
		cover(land.get_center(), land.size * 0.5)
		for x in range(0, int(land.size.x) + 1, 3):
			for z in range(0, int(land.size.y) + 1, 3):
				claim(land.position + Vector2(x, z), 2.0)
	ways = street.ground.ways if street else WayPlan.new(plan)
	if nature:
		for it in nature.items:
			if it.kind != &"bush":
				claim(Vector2(it.pos.x, it.pos.z), 0.6 * float(it.scale))
	if street:
		for p in street.posts:
			claim(Vector2(p.x, p.y), p.z)
		for s in street.solids:
			var r: float = s.radius if s.has("radius") else maxf(s.size.x, s.size.z) * 0.5
			if s.has("size"):
				var side := Vector2(s.xf.basis.x.x, s.xf.basis.x.z).normalized()
				cover(Vector2(s.xf.origin.x, s.xf.origin.z), Vector2(s.size.x, s.size.z) * 0.5, side)
			if r < 1.0:   # Laternen, Bäume, Bänke; an Zäune und Hecken hält sich GardenPlan selbst
				claim(Vector2(s.xf.origin.x, s.xf.origin.z), r + 0.1)


## Ist hier ein Kreis frei? road_gap: Abstand zum Fahrbahnrand. lot_gap < 0 erlaubt Plätze auf Parzellen.
func is_free(p: Vector2, radius: float, road_gap := 0.6, lot_gap := 0.5) -> bool:
	BuildPulse.beat()
	# Die billigen Prüfungen zuerst, die Geländehöhe zuletzt
	var box := Rect2(p - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
	for r in TownPlan.RESERVED:
		if r.intersects(box):
			return false
	if is_taken(p, radius):
		return false
	if lot_gap >= 0.0:
		for foot in feet:
			if foot.grow(lot_gap).intersects(box):
				return false
	if layout.roads.on_road(p.x, p.y, radius + road_gap) or not ways.at(p, radius).is_empty():
		return false
	return layout.water_weight(p.x, p.y) <= 0.01 and layout.height(p.x, p.y) >= ValleyLayout.WATER_LEVEL + 0.2


## Steht hier schon andere Deko oder ein Baum?
func is_taken(p: Vector2, radius: float) -> bool:
	var reach := ceili((radius + CELL) / CELL)
	var c := _cell(p)
	for x in range(c.x - reach, c.x + reach + 1):
		for y in range(c.y - reach, c.y + reach + 1):
			for t: Vector3 in _taken.get(Vector2i(x, y), []):
				if p.distance_to(Vector2(t.x, t.y)) < radius + t.z:
					return true
	return false


func claim(p: Vector2, radius: float) -> void:
	var c := _cell(p)
	if not _taken.has(c):
		_taken[c] = []
	_taken[c].append(Vector3(p.x, p.y, radius))


## Ein Stück ohne Kollision merken, damit der Paketbote außen herum geht. foot: Grundfläche im Modell
## (x, z), längliche Stücke werden zu einer Reihe von Kreisen.
func mark_low(xf: Transform3D, foot: Rect2) -> void:
	var small := maxf(minf(foot.size.x, foot.size.y), 0.1)
	var steps := (foot.size / small).ceil()
	for x in int(steps.x):
		for y in int(steps.y):
			var at := foot.position + foot.size * (Vector2(x, y) + Vector2.ONE * 0.5) / steps
			var p := xf * Vector3(at.x, 0.0, at.y)
			_low.append(Vector3(p.x, p.z, small * 0.6 * xf.basis.get_scale().x))


## Büsche und Deko ohne Kollision in diesem Rechteck (x, z, Radius): Man kann hindurchlaufen, sollte es aber nicht.
func low_in(area: Rect2) -> Array[Vector3]:
	var near := area.grow(1.0)
	var out := _low.filter(func(s: Vector3) -> bool: return near.has_point(Vector2(s.x, s.y)))
	if nature:
		for it in nature.items:
			var p := Vector2(it.pos.x, it.pos.z)
			if it.kind == &"bush" and near.has_point(p):
				out.append(Vector3(p.x, p.y, 0.6 * float(it.scale)))
	return out


## Hier wächst kein Gras durch (siehe NaturePlan.cover).
func cover(p: Vector2, half: Vector2, u := Vector2.RIGHT) -> void:
	if nature:
		nature.cover(p, half, u)


## Für WorldBake: Wie viel ist belegt, was kam seither dazu, und dasselbe wieder eintragen. Alle drei Listen
## wachsen nur hinten.
func count_places() -> Array:
	var sizes := func(cells: Dictionary) -> Dictionary:
		var out := {}
		for c: Vector2i in cells:
			out[c] = cells[c].size()
		return out
	return [sizes.call(_taken), sizes.call(nature._covers) if nature else {}, _low.size()]


func places_since(before: Array) -> Array:
	var added := func(cells: Dictionary, sizes: Dictionary) -> Dictionary:
		var out := {}
		for c: Vector2i in cells:
			var from: int = sizes.get(c, 0)
			if cells[c].size() > from:
				out[c] = cells[c].slice(from)
		return out
	return [added.call(_taken, before[0]), added.call(nature._covers, before[1]) if nature else {}, _low.slice(before[2])]


func add_places(places: Array) -> void:
	for c: Vector2i in places[0]:
		(_taken.get_or_add(c, []) as Array).append_array(places[0][c])
	for c: Vector2i in places[1]:
		(nature._covers.get_or_add(c, []) as Array).append_array(places[1][c])
	_low.append_array(places[2])


## Prüft und belegt in einem Schritt.
func take(p: Vector2, radius: float, road_gap := 0.6, lot_gap := 0.5) -> bool:
	if not is_free(p, radius, road_gap, lot_gap):
		return false
	claim(p, radius)
	return true


## Lage auf dem Gelände. yaw 0 = Vorderseite (-Z im Modell) nach -Z.
func ground(p: Vector2, yaw := 0.0, scale := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale), Vector3(p.x, layout.height(p.x, p.y), p.y))


static func _cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.y / CELL))
