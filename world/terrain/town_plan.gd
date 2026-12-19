class_name TownPlan
extends RefCounted
## Wo in Valley County was steht, ohne Nodes: feste Orte (Garage, Händler, Gewerbehalle) und
## Parzellen für die Kulisse je Zone. Scenery baut daraus die Gebäude aus dem Bausatz; die Tests
## prüfen, dass alles auf ebenem Boden steht, keine Straße zubaut und sich nichts überlappt.
##
## Parzelle: {"id", "zone", "kind", "pos" (Mitte, Vector2 x/z), "size" (Breite entlang der
## Vorderseite × Tiefe), "yaw" (Vielfaches von PI/2; 0 = Vorderseite nach +Z), "floors",
## "height" (Boden), "color", "roof", "seed"}

const MODULE := 3.0            ## Rastermaß des Bausatzes
const SETBACK := 6.0           ## Abstand der Vorderseite vom Fahrbahnrand
const ROAD_CLEAR := 2.0        ## Mindestabstand jeder Parzelle zum Fahrbahnrand

## Händler „Blitzbyte“ im Gewerbegebiet, Südseite der Main Street (Shop.position, Laden nach -Z)
const SHOP := Vector3(-300.0, 0.0, 23.3)
## Gewerbehalle auf eigener Parzelle im Gewerbegebiet, Nordseite (Hall.ORIGIN, Tor nach +Z)
const HALL := Vector3(-345.0, 0.0, 1.0)

## Flächen, die nicht bebaut werden (x, z, Breite, Tiefe): Garage mit Nachbarhaus und Hecke,
## Hof der Gewerbehalle, Händler mit Parkplatz.
const RESERVED: Array[Rect2] = [
	Rect2(-14.0, -8.0, 30.0, 22.0),
	Rect2(HALL.x - 11.0, HALL.z - 7.0, 22.0, 22.0),
	Rect2(SHOP.x - 10.0, SHOP.z - 0.5, 20.0, 14.5),
]

## Bis Etappe 3 standen Händler und Halle im Wohngebiet (für alte Spielstände)
const OLD_SHOP := Vector3(36.0, 0.0, 23.3)
const OLD_HALL := Vector3(-40.0, 0.0, 1.0)
const LAYOUT_VERSION := 2

## Sanfte Pastelltöne für Kulissen
const HOUSE_WALLS: Array[Color] = [Color("f6d3b0"), Color("f7c4bc"), Color("c3d8f0"), Color("cfe6bf"), Color("f3e3c7"), Color("d9caf0")]
const HOUSE_ROOFS: Array[Color] = [Color("e8a598"), Color("b5a1e3"), Color("8eaedb"), Color("eea767"), Color("98c787")]
const HALL_WALLS: Array[Color] = [Color("a9c4e0"), Color("c4b5ea"), Color("bcd9a6"), Color("efc79a"), Color("9fd0dc"), Color("f2b7b0")]
const CONTAINERS: Array[Color] = [Color("ff9aa2"), Color("8fd8d2"), Color("b5a6f0"), Color("ffd28a"), Color("8ec5e8"), Color("a8d5a2")]
const CRANE := Color("f7b267")

## Arten, die auch neben ebenen Flächen stehen dürfen (Fuß sinkt ins Gelände)
const LOOSE := [&"pylon"]

var layout: ValleyLayout
var lots: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _init(valley: ValleyLayout, seed_value := 31) -> void:
	layout = valley
	_rng.seed = seed_value
	_wohngebiet()
	_gewerbegebiet()
	_industrie()
	_hafen()
	_wueste()


# --- Abfragen ---------------------------------------------------------------------------

## Grundfläche in Weltkoordinaten (Achsen-parallel, da yaw ein Vielfaches von PI/2 ist).
static func footprint(lot: Dictionary) -> Rect2:
	var s: Vector2 = lot.size
	if absf(sin(float(lot.yaw))) > 0.5:
		s = Vector2(s.y, s.x)
	return Rect2(Vector2(lot.pos) - s * 0.5, s)


## Richtung der Vorderseite als Vektor (x, z).
static func front(lot: Dictionary) -> Vector2:
	return Vector2(sin(float(lot.yaw)), cos(float(lot.yaw)))


## Alter Spielstand: Gegenstände (und Kombi), die in der alten Halle oder beim alten Händler
## lagen, ziehen mit an den neuen Ort. Alles andere bleibt, wo es ist.
static func moved(xf: Transform3D, version: int) -> Transform3D:
	if version >= LAYOUT_VERSION:
		return xf
	var p := xf.origin
	if absf(p.x - OLD_HALL.x) < 10.5 and p.z > OLD_HALL.z - 7.0 and p.z < Street.Z - Street.WIDTH * 0.5:
		xf.origin += HALL - OLD_HALL
	elif absf(p.x - OLD_SHOP.x) < 10.0 and p.z > Street.Z + Street.WIDTH * 0.5 and p.z < OLD_SHOP.z + 14.0:
		xf.origin += SHOP - OLD_SHOP
	return xf


func of_kind(kind: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for l in lots:
		if l.kind == kind:
			out.append(l)
	return out


func in_zone(zone: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for l in lots:
		if l.zone == zone:
			out.append(l)
	return out


## Ist die Fläche frei: eben (sofern nötig), abseits der Straßen, nicht reserviert, nicht belegt?
func fits(rect: Rect2, kind: StringName, zone: StringName) -> bool:
	for r in RESERVED:
		if r.intersects(rect):
			return false
	for l in lots:
		if footprint(l).grow(1.0).intersects(rect):
			return false
	var f := layout.flat(zone)
	var inner := rect.grow(-0.01)
	for p in _samples(inner):
		if kind not in LOOSE:
			if f.is_empty() or absf(layout.height(p.x, p.y) - float(f.height)) > 0.005:
				return false
		var n := layout.roads.nearest(p.x, p.y)
		if n.road >= 0 and float(n.dist) < float(layout.roads.roads[n.road].half) + ROAD_CLEAR:
			return false
	return true


## Prüfpunkte über eine Fläche (Ecken, Kanten und Inneres alle 2 m).
static func _samples(rect: Rect2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var nx := maxi(1, ceili(rect.size.x / 2.0))
	var nz := maxi(1, ceili(rect.size.y / 2.0))
	for i in nx + 1:
		for j in nz + 1:
			out.append(rect.position + Vector2(rect.size.x * i / nx, rect.size.y * j / nz))
	return out


# --- Zonen ------------------------------------------------------------------------------

## Legt eine Parzelle an, wenn sie passt. Gibt sie zurück (leer, wenn nicht).
func _place(zone: StringName, kind: StringName, pos: Vector2, size: Vector2, yaw: float, extra := {}) -> Dictionary:
	var lot := {
		"id": "%s_%d" % [kind, lots.size()], "zone": zone, "kind": kind, "pos": pos, "size": size,
		"yaw": yaw, "floors": 1, "height": 0.0, "color": Color.WHITE, "roof": Color.WHITE,
		"seed": _rng.randi(),
	}
	lot.merge(extra, true)
	if not fits(footprint(lot), kind, zone):
		return {}
	var f := layout.flat(zone)
	lot.height = float(f.height) if not f.is_empty() and kind not in LOOSE else layout.height(pos.x, pos.y)
	lots.append(lot)
	return lot


## Häuserzeile an einer Straße entlang X (side -1 = Nordseite, +1 = Südseite).
func _house_row_x(zone: StringName, road_z: float, half: float, side: float, x0: float, x1: float) -> void:
	var x := x0
	while x < x1:
		var w := MODULE * _rng.randi_range(3, 4)
		var depth := MODULE * 3.0
		var cz := road_z + side * (half + SETBACK + depth * 0.5)
		var lot := _place(zone, &"house", Vector2(x + w * 0.5, cz), Vector2(w, depth), 0.0 if side < 0.0 else PI, _house_look())
		x += (w if not lot.is_empty() else MODULE) + _rng.randf_range(5.0, 9.0)


## Häuserzeile an einer Straße entlang Z (side -1 = Westseite, +1 = Ostseite).
func _house_row_z(zone: StringName, road_x: float, half: float, side: float, z0: float, z1: float) -> void:
	var z := z0
	while z < z1:
		var w := MODULE * _rng.randi_range(3, 4)
		var depth := MODULE * 3.0
		var cx := road_x + side * (half + SETBACK + depth * 0.5)
		var lot := _place(zone, &"house", Vector2(cx, z + w * 0.5), Vector2(w, depth), PI * 0.5 if side < 0.0 else -PI * 0.5, _house_look())
		z += (w if not lot.is_empty() else MODULE) + _rng.randf_range(5.0, 9.0)


func _house_look() -> Dictionary:
	return {
		"floors": 1 if _rng.randf() < 0.45 else 2,
		"color": HOUSE_WALLS[_rng.randi() % HOUSE_WALLS.size()],
		"roof": HOUSE_ROOFS[_rng.randi() % HOUSE_ROOFS.size()],
	}


func _hall_look(floors := 1) -> Dictionary:
	return {"floors": floors, "color": HALL_WALLS[_rng.randi() % HALL_WALLS.size()], "roof": Color("eef0f2")}


func _wohngebiet() -> void:
	var main := Vector2(Street.Z, Street.WIDTH * 0.5)
	for side: float in [-1.0, 1.0]:
		_house_row_x(&"wohngebiet", main.x, main.y, side, -118.0, 118.0)
	var birch := layout.roads.roads[layout.roads.road_index(&"birch_n")]
	var bx: float = (birch.line as PackedVector2Array)[0].x
	var bh: float = birch.half
	for side: float in [-1.0, 1.0]:
		_house_row_z(&"wohngebiet", bx, bh, side, -56.0, 0.0)
		_house_row_z(&"wohngebiet", bx, bh, side, 40.0, 66.0)


func _gewerbegebiet() -> void:
	const Z := &"gewerbegebiet"
	var north := Street.Z - Street.WIDTH * 0.5 - SETBACK      # Vorderkante Nordseite
	var south := Street.Z + Street.WIDTH * 0.5 + SETBACK      # Vorderkante Südseite
	# Nordseite: leere Hallen links und rechts der Gewerbehalle, dahinter Büros
	_place(Z, &"warehouse", Vector2(-300, north - 9.0), Vector2(24, 18), 0.0, _hall_look())
	_place(Z, &"warehouse", Vector2(-391.5, north - 7.5), Vector2(27, 15), 0.0, _hall_look())
	_place(Z, &"warehouse", Vector2(-454.5, north - 9.0), Vector2(21, 18), 0.0, _hall_look())
	_place(Z, &"office", Vector2(-300, -40), Vector2(21, 12), 0.0, _hall_look(3))
	_place(Z, &"warehouse", Vector2(-382.5, -42), Vector2(30, 21), 0.0, _hall_look())
	_place(Z, &"office", Vector2(-454.5, -45), Vector2(15, 12), PI * 0.5, _hall_look(2))
	# Südseite: Café neben dem Händler, Hallen, ein Bürohaus am Ortsrand
	_place(Z, &"cafe", Vector2(-330, south + 4.5), Vector2(12, 9), PI, {"color": Color("fbe0d4"), "roof": Color("f6efe6")})
	_place(Z, &"warehouse", Vector2(-373.5, south + 10.5), Vector2(30, 21), PI, _hall_look())
	_place(Z, &"warehouse", Vector2(-430.5, south + 9.0), Vector2(24, 18), PI, _hall_look())
	_place(Z, &"office", Vector2(-270, south + 6.0), Vector2(15, 12), PI, _hall_look(2))
	_place(Z, &"warehouse", Vector2(-400, 85), Vector2(36, 21), PI, _hall_look())
	_place(Z, &"warehouse", Vector2(-315, 85), Vector2(27, 18), PI, _hall_look())


func _industrie() -> void:
	const Z := &"industrie"
	var mill := layout.roads.road_index(&"mill")
	# Fabriken westlich der Mill Road, Vorderseite zur Straße (+X)
	for z: float in [-445.0, -510.0, -585.0]:
		var depth := MODULE * _rng.randi_range(8, 10)
		var width := MODULE * _rng.randi_range(10, 14)
		var rx := _road_x_at(mill, z)
		_place(Z, &"factory", Vector2(rx - 3.5 - SETBACK - 4.0 - depth * 0.5, z), Vector2(width, depth), PI * 0.5, _hall_look(2))
	_place(Z, &"smokestack", Vector2(-655, -510), Vector2(5, 5), 0.0)
	_place(Z, &"smokestack", Vector2(-655, -585), Vector2(5, 5), 0.0)
	# Umspannwerk östlich der Straße, dazu eine Lagerhalle
	_place(Z, &"substation", Vector2(-465, -545), Vector2(48, 39), -PI * 0.5)
	var rx2 := _road_x_at(mill, -430.0)
	_place(Z, &"warehouse", Vector2(rx2 + 3.5 + SETBACK + 4.0 + 10.5, -430), Vector2(36, 21), -PI * 0.5, _hall_look())
	_place(Z, &"warehouse", Vector2(-450, -610), Vector2(30, 18), -PI * 0.5, _hall_look())
	# Strommasten vom Umspannwerk Richtung Gewerbegebiet
	var a := Vector2(-440, -545)
	var b := Vector2(-345, -60)
	var n := 9
	for i in n:
		var p := a.lerp(b, float(i) / float(n - 1))
		_place(Z if i < 2 else &"", &"pylon", p, Vector2(6, 6), atan2(b.x - a.x, b.y - a.y))


func _hafen() -> void:
	const Z := &"hafen"
	# Kräne an der Nordkante zum See, Ausleger über das Wasser (-Z)
	for x: float in [455.0, 500.0, 545.0]:
		_place(Z, &"crane", Vector2(x, 576), Vector2(18, 12), PI, {"color": CRANE})
	# Containerstapel und Lagerhallen südlich der Straße
	for i in 4:
		_place(Z, &"containers", Vector2(415 + i * 16.0, 628), Vector2(13, 6), PI)
		_place(Z, &"containers", Vector2(415 + i * 16.0, 642), Vector2(13, 6), PI)
	_place(Z, &"warehouse", Vector2(510, 635), Vector2(36, 21), PI, _hall_look())
	_place(Z, &"warehouse", Vector2(560, 635), Vector2(27, 21), PI, _hall_look())
	_place(Z, &"office", Vector2(372, 640), Vector2(12, 9), PI, _hall_look(2))


func _wueste() -> void:
	const Z := &"wueste"
	var mesa := layout.roads.road_index(&"mesa")
	var rz := _road_z_at(mesa, 595.0)
	_place(Z, &"diner", Vector2(595, rz - 3.25 - SETBACK - 4.5), Vector2(15, 9), 0.0, {"color": Color("dfe9f5"), "roof": Color("f6efe6")})
	_place(Z, &"water_tower", Vector2(625, rz - 22.0), Vector2(8, 8), 0.0, {"color": Color("c7b8ea")})
	var rz2 := _road_z_at(mesa, 548.0)
	_place(Z, &"shack", Vector2(548, rz2 + 3.25 + SETBACK + 3.0), Vector2(9, 6), PI, {"color": Color("f0e2cf"), "roof": Color("e8a598")})


## x der Straße an einer z-Koordinate (für Straßen, die grob nach Norden laufen).
func _road_x_at(ri: int, z: float) -> float:
	return _road_point(ri, func(p: Vector2) -> float: return absf(p.y - z)).x


## z der Straße an einer x-Koordinate (für Straßen, die grob nach Osten laufen).
func _road_z_at(ri: int, x: float) -> float:
	return _road_point(ri, func(p: Vector2) -> float: return absf(p.x - x)).y


## Punkt auf der Straßenmitte, der das Maß cost am kleinsten macht (in 1-m-Schritten).
func _road_point(ri: int, cost: Callable) -> Vector2:
	var length: float = layout.roads.roads[ri].length
	var best := layout.roads.point_at(ri, 0.0)
	var s := 0.0
	while s <= length:
		var p := layout.roads.point_at(ri, s)
		if float(cost.call(p)) < float(cost.call(best)):
			best = p
		s += 1.0
	return best
