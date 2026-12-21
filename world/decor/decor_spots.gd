class_name DecorSpots
extends RefCounted
## Freie Plätze für Deko im Freien, ohne Szene testbar. Hält Abstand zu Straßen, Parzellen, Wasser,
## Bäumen und zu allem, was andere Deko schon belegt hat. Dieselben Daten auf Host und Gast ergeben
## dieselben Plätze; Zufall deshalb nur mit festem Seed.

const CELL := 8.0

var town: TownPlan
var layout: ValleyLayout
var _taken := {}                 ## Vector2i → Array[Vector3] (x, z, Radius)


func _init(plan: TownPlan, nature: NaturePlan = null) -> void:
	town = plan
	layout = plan.layout
	if nature:
		for it in nature.items:
			if it.kind != &"bush":
				claim(Vector2(it.pos.x, it.pos.z), 0.6 * float(it.scale))


## Ist hier ein Kreis frei? road_gap: Abstand zum Fahrbahnrand. lot_gap < 0 erlaubt Plätze auf Parzellen.
func is_free(p: Vector2, radius: float, road_gap := 0.6, lot_gap := 0.5) -> bool:
	if layout.roads.on_road(p.x, p.y, radius + road_gap):
		return false
	if layout.water_weight(p.x, p.y) > 0.01 or layout.height(p.x, p.y) < ValleyLayout.WATER_LEVEL + 0.2:
		return false
	var box := Rect2(p - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
	for r in TownPlan.RESERVED:
		if r.intersects(box):
			return false
	if lot_gap >= 0.0:
		for lot in town.lots:
			if TownPlan.footprint(lot).grow(lot_gap).intersects(box):
				return false
	return not is_taken(p, radius)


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
