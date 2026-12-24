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

## Casino „The Lucky Token“ in der Altstadt neben dem Rathaus (Casino.position, Eingang nach -Z)
const CASINO := Vector3(-41.0, 0.0, 211.5)
## Bar „The Stand-up“ an der Birch Road (Bar.position, um 90° gedreht: Eingang nach Westen zur Straße)
const BAR := Vector3(-36.0, 0.0, -44.0)
## … ihr Grundstück mit Biergarten und Parkplatz (Gehweg und Straße bleiben draußen)
const BAR_LOT := Rect2(-56.0, -56.0, 32.0, 24.0)

## Altes Atomkraftwerk hinter dem Umspannwerk (PowerStation.position, Tor nach +X zum Foundry Loop)
const POWER_STATION := Vector3(-430.0, 0.0, -600.0)
## Sein Gelände ohne die Parzellen der beiden Kühltürme und ohne den ersten Strommast im Südosten
const STATION_GROUNDS: Array[Rect2] = [
	Rect2(-480.0, -612.9, 94.0, 46.9), Rect2(-480.0, -566.0, 83.0, 10.0), Rect2(-450.9, -640.0, 7.8, 27.1), Rect2(-416.9, -636.0, 18.0, 23.1),
]

## Bogenplatz „Moving Targets“ am Westufer: Mitte der Schießlinie, geschossen wird nach +X zum See
const ARCHERY := Vector3(331.0, 1.0, 470.0)
## Curlingbahn „Rolling Release“ hinter den Hallen im Gewerbegebiet: Abwurflinie, gerollt wird nach +Z
const CURLING := Vector3(-352.0, 0.0, 78.0)
## … ihr Platz samt Vorplatz im Norden und Container im Süden
const CURLING_LOT := Rect2(-360.5, 64.0, 16.5, 35.0)
const CURLING_ROOF := Rect2(-356.0, 74.6, 8.0, 20.0)
## Pfannkuchenturm „Full Stack“ vor dem Mesa Diner: Mitte des Tellers, die Spieler stehen auf der Seite nach +X
const STACK := Vector3(792.1, 32.0, -494.8)
const STACK_LOT := Rect2(788.3, -498.7, 8.6, 11.2)

## Flächen, die nicht bebaut werden (x, z, Breite, Tiefe): Garage mit Nachbarhaus und Hecke,
## Hof der Gewerbehalle, Händler mit Parkplatz, Casino mit Vorplatz und Parkplatz, Gelände des Kraftwerks.
const RESERVED: Array[Rect2] = [
	Rect2(-14.0, -8.0, 30.0, 22.0),
	Rect2(HALL.x - 11.0, HALL.z - 7.0, 22.0, 22.0),
	Rect2(SHOP.x - 10.0, SHOP.z - 0.5, 20.0, 14.5),
	Rect2(CASINO.x - 15.0, CASINO.z - 6.5, 22.0, 17.0),
	Rect2(-415.0, -35.0, 18.0, 26.0),   # Verleih „Megawatt Mike“, siehe TurbinePlan.YARD
	STATION_GROUNDS[0], STATION_GROUNDS[1], STATION_GROUNDS[2], STATION_GROUNDS[3],
	BAR_LOT,
	Rect2(ARCHERY.x - 5.6, ARCHERY.z - 4.7, 6.0, 9.4),      ## Unterstand am Bogenplatz
	CURLING_LOT, STACK_LOT,
]
## Sprungschneise „Park & Fly“: Anlauf, Rampe und Landebahn. Hier steht auch kein Baum und keine Laterne.
const JUMP := Rect2(62.0, 60.0, 16.0, 101.0)
## Freie Flächen in der Stadt: Achse der Freitreppen, Marktplatz, Aussicht, Sprungschneise
const OPEN: Array[Rect2] = [
	Rect2(-1.0, 23.0, 6.0, 181.0), Rect2(-24.0, 204.0, 48.0, 22.0), Rect2(26.0, 244.0, 44.0, 18.0), JUMP,
	Rect2(ARCHERY.x - 17.0, ARCHERY.z - 24.0, 52.0, 48.0),      ## Bogenplatz bis ans Wasser
	CURLING_LOT, STACK_LOT,
]
const PARK := Rect2(38.0, -72.0, 56.0, 40.0)      ## Bäume ja, Häuser nein

## Ebene Bauplätze für später: {id, name, zone, center, size (x, z), access (Zufahrt an der Straße)}.
## Bis dort gebaut wird, stecken Pflöcke und ein Schild den Platz ab (Landmarks).
const PLOTS: Array[Dictionary] = [
	{"id": &"datacenter", "name": "Data Center Site", "zone": &"industrie", "center": Vector2(-448, -524), "size": Vector2(90, 60),
		"access": Vector2(-448, -474)},
	{"id": &"logistics", "name": "Logistics Hub Site", "zone": &"hafen", "center": Vector2(560, 713), "size": Vector2(80, 50),
		"access": Vector2(560, 672)},
	{"id": &"campus", "name": "Desert Campus Site", "zone": &"wueste", "center": Vector2(652, -628), "size": Vector2(150, 100),
		"access": Vector2(650, -706)},
	{"id": &"terrace_lot", "name": "Terrace Lot", "zone": &"hang_2", "center": Vector2(-34, 129), "size": Vector2(30, 13),
		"access": Vector2(-34, 142)},
]

## Bis Etappe 3 standen Händler und Halle im Wohngebiet (für alte Spielstände)
const OLD_SHOP := Vector3(36.0, 0.0, 23.3)
const OLD_HALL := Vector3(-40.0, 0.0, 1.0)
## 1 = alles im Wohngebiet, 2 = Gewerbegebiet, 3 = Stadt am Hang (Höhen, neues Straßennetz)
const LAYOUT_VERSION := 3

## Sanfte Pastelltöne für Kulissen
const HOUSE_WALLS: Array[Color] = [Color("f6d3b0"), Color("f7c4bc"), Color("c3d8f0"), Color("cfe6bf"), Color("f3e3c7"), Color("d9caf0")]
const HOUSE_ROOFS: Array[Color] = [Color("e8a598"), Color("b5a1e3"), Color("8eaedb"), Color("eea767"), Color("98c787")]
const HALL_WALLS: Array[Color] = [Color("a9c4e0"), Color("c4b5ea"), Color("bcd9a6"), Color("efc79a"), Color("9fd0dc"), Color("f2b7b0")]
const CONTAINERS: Array[Color] = [Color("ff9aa2"), Color("8fd8d2"), Color("b5a6f0"), Color("ffd28a"), Color("8ec5e8"), Color("a8d5a2")]
const CRANE := Color("f7b267")

## Arten, die auch neben ebenen Flächen stehen dürfen (Fuß sinkt ins Gelände)
const LOOSE := [&"pylon", &"turbine", &"arch"]

var layout: ValleyLayout
var lots: Array[Dictionary] = []
var junctions: JunctionPlan    ## Kreuzungen, Spuren, Tempolimits (trägt auch die Aufweitungen ins Straßennetz ein)
var signals: SignalPlan        ## Ampelschaltung dazu, mit der gemeinsamen Zeit
var _rng := RandomNumberGenerator.new()


func _init(valley: ValleyLayout, seed_value := 31) -> void:
	layout = valley
	_rng.seed = seed_value
	_wohngebiet()
	_altstadt()
	_gewerbegebiet()
	_industrie()
	_hafen()
	_wueste()
	_windpark()
	junctions = JunctionPlan.new(layout.roads, self)
	signals = SignalPlan.new(junctions)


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


## Spielstand der Version 1: Gegenstände (und Van), die in der alten Halle oder beim alten Händler
## lagen, ziehen mit an den neuen Ort. Alles Weitere erledigt LayoutMigration.
static func moved(xf: Transform3D, version: int) -> Transform3D:
	if version >= 2:
		return xf
	var p := xf.origin
	if absf(p.x - OLD_HALL.x) < 10.5 and p.z > OLD_HALL.z - 7.0 and p.z < Street.Z - Street.WIDTH * 0.5:
		xf.origin += HALL - OLD_HALL
	elif absf(p.x - OLD_SHOP.x) < 10.0 and p.z > Street.Z + Street.WIDTH * 0.5 and p.z < OLD_SHOP.z + 14.0:
		xf.origin += SHOP - OLD_SHOP
	return xf


static func plot(id: StringName) -> Dictionary:
	for p in PLOTS:
		if p.id == id:
			return p
	return {}


static func plot_rect(p: Dictionary) -> Rect2:
	return Rect2(Vector2(p.center) - Vector2(p.size) * 0.5, p.size)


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
	for r: Rect2 in RESERVED + OPEN + ([PARK] as Array[Rect2]):
		if r.intersects(rect):
			return false
	for p in PLOTS:
		if plot_rect(p).grow(2.0).intersects(rect):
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

## Wahrzeichen: steht genau dort, auch auf einer reservierten Fläche (Rathaus am Marktplatz).
func _landmark(zone: StringName, kind: StringName, pos: Vector2, size: Vector2, yaw := 0.0, sink := 0.0) -> void:
	lots.append({
		"id": "%s_%d" % [kind, lots.size()], "zone": zone, "kind": kind, "pos": pos, "size": size, "yaw": yaw,
		"floors": 1, "height": layout.height(pos.x, pos.y) - sink, "color": Color.WHITE, "roof": Color.WHITE, "seed": lots.size(),
	})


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


## Begehbarer Laden (id wie in StoreShelf): Das Haus stellt Store auf, nicht Scenery.
## look würfelt weiter mit, damit alles, was danach geplant wird, an seinem Platz bleibt.
func _store(zone: StringName, id: StringName, pos: Vector2, size: Vector2, yaw: float, look: Dictionary) -> void:
	look.merge({"store": id, "floors": 1}, true)
	_place(zone, &"store", pos, size, yaw, look)


## Parzelle eines begehbaren Ladens; leer = Blitzbyte (feste Lage SHOP) oder unbekannt
func store_lot(id: StringName) -> Dictionary:
	for lot in lots:
		if lot.kind == &"store" and lot.store == id:
			return lot
	return {}


## Häuserzeile an einer Straße entlang X (side -1 = Nordseite, +1 = Südseite).
func _house_row_x(zone: StringName, road_z: float, half: float, side: float, x0: float, x1: float, gap := Vector2(5, 9), setback := SETBACK) -> void:
	var x := x0
	while x < x1:
		var w := MODULE * _rng.randi_range(3, 4)
		var depth := MODULE * 3.0
		var cz := road_z + side * (half + setback + depth * 0.5)
		var lot := _place(zone, &"house", Vector2(x + w * 0.5, cz), Vector2(w, depth), 0.0 if side < 0.0 else PI, _house_look())
		x += w + _rng.randf_range(gap.x, gap.y) if not lot.is_empty() else 1.5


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
	const Z := &"wohngebiet"
	for side: float in [-1.0, 1.0]:
		_house_row_x(Z, Street.Z, Street.WIDTH * 0.5, side, -92.0, 118.0)
		_house_row_z(Z, -62.0, 3.25, side, -44.0, 2.0)
		_house_row_z(Z, 146.0, 3.5, side, -66.0, 0.0)


## Altstadt am Hang: enge Zeilen auf den Terrassen, oben Marktplatz und Rathaus auf der Achse
## der Freitreppe (genau gegenüber der Garage).
func _altstadt() -> void:
	const TIGHT := Vector2(1.5, 4.0)
	for t: Array in [[&"hang_1", 84.0], [&"hang_2", 142.0], [&"altstadt", 200.0]]:
		for side: float in [-1.0, 1.0]:
			_house_row_x(t[0], t[1], 3.25, side, -54.0, 99.0, TIGHT, 2.6)
	const Z := &"altstadt"
	_landmark(Z, &"townhall", Vector2(2, 239), Vector2(26, 16), PI)
	_landmark(Z, &"fountain", Vector2(-14, 215), Vector2(7, 7))
	_landmark(Z, &"pavilion", Vector2(48, 252), Vector2(9, 9))
	_landmark(&"wohngebiet", &"pavilion", Vector2(42.6, -43.5), Vector2(9, 9))
	_landmark(&"hang_2", &"park_fly", Vector2(70, 128), Vector2(12, 18))


func _gewerbegebiet() -> void:
	const Z := &"gewerbegebiet"
	var north := Street.Z - Street.WIDTH * 0.5 - SETBACK      # Vorderkante Nordseite
	var south := Street.Z + Street.WIDTH * 0.5 + SETBACK      # Vorderkante Südseite
	const BIRCH := -66.0 + 3.25 + SETBACK                     # Vorderkante zur Birch Road
	# Nordseite: leere Hallen links und rechts der Gewerbehalle, dahinter Büros an der Birch Road
	_store(Z, &"frostbyte", Vector2(-308, north - 9.0), Vector2(24, 18), 0.0, _hall_look())
	_place(Z, &"warehouse", Vector2(-391.5, north - 7.5), Vector2(27, 15), 0.0, _hall_look())
	_place(Z, &"warehouse", Vector2(-454.5, north - 9.0), Vector2(21, 18), 0.0, _hall_look())
	_place(Z, &"office", Vector2(-303, BIRCH + 6.0), Vector2(21, 12), PI, _hall_look(3))
	_place(Z, &"office", Vector2(-340, BIRCH + 6.0), Vector2(27, 12), PI, _hall_look(4))
	_store(Z, &"bliss", Vector2(-386, BIRCH + 9.0), Vector2(36, 18), PI, _hall_look())
	_place(Z, &"office", Vector2(-454.5, -45), Vector2(15, 12), PI * 0.5, _hall_look(2))
	# Südseite: Café neben dem Händler, Hallen, ein Bürohaus am Ortsrand
	_place(Z, &"cafe", Vector2(-330, south + 4.5), Vector2(12, 9), PI, {"color": Color("fbe0d4"), "roof": Color("f6efe6")})
	_place(Z, &"warehouse", Vector2(-373.5, south + 10.5), Vector2(30, 21), PI, _hall_look())
	_place(Z, &"warehouse", Vector2(-430.5, south + 9.0), Vector2(24, 18), PI, _hall_look())
	_store(Z, &"racklord", Vector2(-268, south + 6.0), Vector2(15, 12), PI, _hall_look(2))
	_place(Z, &"warehouse", Vector2(-400, 92), Vector2(36, 21), PI, _hall_look())
	_place(Z, &"warehouse", Vector2(-330, 92), Vector2(27, 18), PI, _hall_look())
	_landmark(Z, &"gas_station", Vector2(-262, -44), Vector2(16, 20), -PI * 0.5)


func _industrie() -> void:
	const Z := &"industrie"
	var mill := layout.roads.road_index(&"mill")
	# Fabriken westlich der Mill Road, Vorderseite zur Straße (+X)
	for z: float in [-445.0, -510.0, -585.0]:
		var depth := MODULE * _rng.randi_range(8, 10)
		var width := MODULE * _rng.randi_range(10, 14)
		var rx := _road_x_at(mill, z)
		_place(Z, &"factory", Vector2(rx - 3.5 - SETBACK - 4.0 - depth * 0.5, z), Vector2(width, depth), PI * 0.5, _hall_look(2))
	_place(Z, &"smokestack", Vector2(-632, -476), Vector2(5, 5), 0.0)
	_place(Z, &"smokestack", Vector2(-632, -548), Vector2(5, 5), 0.0)
	# Umspannwerk neben dem Bauplatz fürs Rechenzentrum, dahinter Kühltürme
	_place(Z, &"substation", Vector2(-505, -600), Vector2(48, 39), 0.0)
	for x: float in [-464.0, -430.0]:              # gebaut von PowerStation (PowerStationPlan.TOWERS)
		_landmark(Z, &"cooling_tower", Vector2(x, -626), Vector2(26, 26))
	_place(Z, &"warehouse", Vector2(-450, -446), Vector2(36, 21), 0.0, _hall_look())
	# Strommasten vom Umspannwerk Richtung Gewerbegebiet
	var a := Vector2(-392, -560)
	var b := Vector2(-352, -84)
	var n := 10
	for i in n:
		var p := a.lerp(b, float(i) / float(n - 1))
		_place(Z if i < 3 else &"", &"pylon", p, Vector2(6, 6), atan2(b.x - a.x, b.y - a.y))


func _hafen() -> void:
	const Z := &"hafen"
	# Kräne am Kai, Ausleger über das Becken (-Z)
	for x: float in [486.0, 536.0, 586.0]:
		_place(Z, &"crane", Vector2(x, 645), Vector2(18, 12), PI, {"color": CRANE})
	for i in 4:
		_place(Z, &"containers", Vector2(396 + i * 16.0, 645), Vector2(13, 6), PI)
		_place(Z, &"containers", Vector2(396 + i * 16.0, 655), Vector2(13, 6), PI)
	_place(Z, &"containers", Vector2(511, 652), Vector2(13, 6), PI)
	_place(Z, &"containers", Vector2(561, 652), Vector2(13, 6), PI)
	_place(Z, &"office", Vector2(396, 690), Vector2(12, 9), PI, _hall_look(2))
	_place(Z, &"warehouse", Vector2(432, 698), Vector2(36, 21), PI, _hall_look())
	_place(Z, &"warehouse", Vector2(481, 698), Vector2(30, 21), PI, _hall_look())
	_place(Z, &"warehouse", Vector2(640, 698), Vector2(36, 21), PI, _hall_look())
	for i in 5:
		_place(Z, &"containers", Vector2(400 + i * 20.0, 732), Vector2(13, 6), PI)
	_landmark(&"", &"lighthouse", Vector2(648, 550), Vector2(9, 9))
	lots[-1].height = RoadNetwork.PIER_TOP          # steht am Kopf der Mole, nicht auf dem Grund


func _wueste() -> void:
	const Z := &"wueste"
	_place(Z, &"diner", Vector2(782, -500), Vector2(15, 9), PI * 0.5, {"color": Color("dfe9f5"), "roof": Color("f6efe6")})
	_place(Z, &"water_tower", Vector2(764, -522), Vector2(8, 8), 0.0, {"color": Color("c7b8ea")})
	_place(Z, &"shack", Vector2(552, -560), Vector2(9, 6), -PI * 0.5, {"color": Color("f0e2cf"), "roof": Color("e8a598")})
	_landmark(Z, &"solar_field", Vector2(657, -508), Vector2(116, 72))       # westlich davor liegt der Hof (RenewablesPlan)
	# Felsbogen über der Mesa Road am Eingang der Schlucht
	var mesa := layout.roads.road_index(&"mesa")
	var at := _road_point(mesa, func(p: Vector2) -> float: return p.distance_to(Vector2(552, -292)))
	var d := layout.roads.direction_at(mesa, float(layout.roads.nearest_on(mesa, at).s))
	_landmark(&"", &"arch", at, Vector2(34, 12), atan2(d.x, d.y))


## Windräder auf dem Kamm nördlich der Ridge Road.
func _windpark() -> void:
	for p: Vector2 in [Vector2(-44, -462), Vector2(44, -474), Vector2(132, -484), Vector2(218, -494), Vector2(300, -492)]:
		_landmark(&"", &"turbine", p, Vector2(6, 6), 0.35, 0.6)


## x der Straße an einer z-Koordinate (für Straßen, die grob nach Norden laufen).
func _road_x_at(ri: int, z: float) -> float:
	return _road_point(ri, func(p: Vector2) -> float: return absf(p.y - z)).x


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
