class_name ValleyLayout
extends RefCounted
## Valley County ohne Nodes: Höhe, Bodenart und Farbe für jeden Punkt der Karte.
## tools/build_terrain.gd schreibt daraus die Terrain3D-Daten; die Tests prüfen,
## dass bebaute Flächen eben bleiben, die Ränder ansteigen und alles befahrbar ist.
## Ursprung = Garage, -Z ist Norden.

const HALF := 1024.0           ## Karte reicht auf X und Z von -HALF bis +HALF
const SPACING := 2.0           ## Meter zwischen zwei Höhenpunkten
const BORDER := 230.0          ## Breite des Randgebirges
const BORDER_HEIGHT := 68.0
const HILL_AMP := 7.0
const WATER_LEVEL := -1.2      ## Wasserspiegel von See und Fluss

enum Ground { GRASS, SAND, ROCK, SHORE, LAKEBED }

## Ebene Flächen (Rechteck mit Mitte und halber Größe): hier stehen Gebäude, Racks und Kisten.
const FLATS := [
	{"id": &"wohngebiet", "center": Vector2(0, 5), "half": Vector2(120, 62), "height": 0.0, "margin": 50.0},
	{"id": &"gewerbegebiet", "center": Vector2(-370, 20), "half": Vector2(110, 90), "height": 0.0, "margin": 70.0},
	{"id": &"industrie", "center": Vector2(-540, -500), "half": Vector2(150, 130), "height": 6.0, "margin": 90.0},
	{"id": &"hafen", "center": Vector2(470, 610), "half": Vector2(120, 45), "height": 1.0, "margin": 45.0},
	{"id": &"wueste", "center": Vector2(520, -500), "half": Vector2(210, 190), "height": 16.0, "margin": 120.0},
]
## See als ovale Senke; der Hafen liegt an seinem Südufer.
const LAKE := {"center": Vector2(520, 380), "radius": Vector2(200, 150), "depth": -9.0}
## Fluss vom See nach Südosten bis an den Kartenrand (Polylinie).
const RIVER: Array[Vector2] = [Vector2(690, 430), Vector2(760, 600), Vector2(800, 800), Vector2(860, 1030)]
const RIVER_WIDTH := 12.0      ## halbe Breite der Rinne
const RIVER_BANK := 26.0       ## Böschung bis zum Gelände
const RIVER_DEPTH := -4.0
## Hafenbecken: Bucht vom See bis an die Kaimauer (Nordkante des Hafens), steil abfallend.
const BASIN := {"center": Vector2(510, 520), "half": Vector2(80, 44), "depth": -6.0, "edge": 3.0}

const GRASS := Color("a8d5a2")
const GRASS_LIGHT := Color("bfe3a6")
const GRASS_DARK := Color("8fc49a")
const SAND := Color("f1dca6")
const SHORE := Color("ead9b5")
const LAKEBED := Color("8fbfbf")
const ROCK := Color("c8c2d4")
const ROAD_SHOULDER := Color("ddd3bd")   ## heller Kiesstreifen neben der Fahrbahn

var roads: RoadNetwork          ## Straßennetz; das Gelände darunter ist eben
var _hills := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _tint := FastNoiseLite.new()


func _init(seed_value := 7) -> void:
	_hills.seed = seed_value
	_hills.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_hills.frequency = 1.0 / 320.0
	_hills.fractal_octaves = 3
	_detail.seed = seed_value + 1
	_detail.frequency = 1.0 / 90.0
	_detail.fractal_octaves = 2
	_tint.seed = seed_value + 2
	_tint.frequency = 1.0 / 60.0
	_tint.fractal_octaves = 2
	roads = RoadNetwork.new(base_height, _flat_info)


## Geländehöhe in Metern, unter Straßen eben auf Fahrbahnhöhe.
func height(x: float, z: float) -> float:
	var h := base_height(x, z)
	var inf := roads.influence(x, z, h)
	if inf.x > 0.0:
		h = lerpf(h, inf.y, inf.x)
	return h


## Geländehöhe ohne Straßen (Grundlage für deren Höhenprofil).
func base_height(x: float, z: float) -> float:
	var h := _natural(x, z)
	h = lerpf(h, minf(h, LAKE.depth), lake_weight(x, z))
	var rw := river_weight(x, z)
	if rw > 0.0:
		h = lerpf(h, minf(h, RIVER_DEPTH), rw)
	for f: Dictionary in FLATS:
		var w := flat_weight(f, x, z)
		if w > 0.0:
			h = lerpf(h, f.height, w)
	# Hafenbecken zuletzt: schneidet steil in die Hafenfläche (dort steht die Kaimauer)
	var bw := basin_weight(x, z)
	if bw > 0.0:
		h = lerpf(h, minf(h, BASIN.depth), bw)
	return h


## 1 im Hafenbecken, auf BASIN.edge Metern steil auf 0 am Rand.
func basin_weight(x: float, z: float) -> float:
	var d := _rect_distance(Vector2(x, z), BASIN.center, BASIN.half)
	return 1.0 - smoothstep(0.0, BASIN.edge, d)


## Wasser an dieser Stelle: See, Fluss oder Hafenbecken (0 bis 1).
func water_weight(x: float, z: float) -> float:
	return maxf(maxf(lake_weight(x, z), river_weight(x, z)), basin_weight(x, z))


## Bodenart für Fahrphysik und Farbe.
func ground(x: float, z: float) -> Ground:
	var h := height(x, z)
	if h < WATER_LEVEL - 0.4:
		return Ground.LAKEBED
	if h < WATER_LEVEL + 0.6 and water_weight(x, z) > 0.0:
		return Ground.SHORE
	if desert_weight(x, z) > 0.5:
		return Ground.SAND
	if h > BORDER_HEIGHT * 0.55:
		return Ground.ROCK
	return Ground.GRASS


## Farbe für die Farbkarte (Pastell, leicht gesprenkelt).
func color(x: float, z: float) -> Color:
	var h := height(x, z)
	var t := _tint.get_noise_2d(x, z)
	var c := GRASS.lerp(GRASS_LIGHT, clampf(t * 1.6, 0.0, 1.0)).lerp(GRASS_DARK, clampf(-t * 1.6, 0.0, 1.0))
	c = c.lerp(SAND.lerp(SAND.darkened(0.06), clampf(t + 0.5, 0.0, 1.0)), smoothstep(0.25, 0.75, desert_weight(x, z)))
	c = c.lerp(ROCK.lerp(ROCK.lightened(0.15), clampf(t + 0.5, 0.0, 1.0)), smoothstep(BORDER_HEIGHT * 0.45, BORDER_HEIGHT * 0.7, h))
	var wet := water_weight(x, z)
	if wet > 0.0:
		c = c.lerp(SHORE, smoothstep(WATER_LEVEL + 1.6, WATER_LEVEL + 0.3, h))
		c = c.lerp(LAKEBED, smoothstep(WATER_LEVEL - 0.2, WATER_LEVEL - 2.0, h))
	# Kiesstreifen nur an Landstraßen; im Ort reicht das Gras bis an den Bordstein
	var n := roads.nearest(x, z)
	if n.road >= 0 and roads.roads[n.road].kind == RoadNetwork.COUNTRY:
		var half: float = roads.roads[n.road].half
		c = c.lerp(ROAD_SHOULDER, 0.6 * (1.0 - smoothstep(half, half + RoadNetwork.SHOULDER + 1.0, n.dist)))
	return c


## Gewicht und Höhe der stärksten ebenen Fläche an dieser Stelle (für die Straßenprofile).
func _flat_info(x: float, z: float) -> Vector2:
	var best := Vector2.ZERO
	for f: Dictionary in FLATS:
		var w := flat_weight(f, x, z)
		if w > best.x:
			best = Vector2(w, f.height)
	return best


## 1 in einer ebenen Fläche, weich abfallend bis 0 am Ende des Übergangs.
func flat_weight(f: Dictionary, x: float, z: float) -> float:
	var d := _rect_distance(Vector2(x, z), f.center, f.half)
	return 1.0 - smoothstep(0.0, f.margin, d)


func flat_at(x: float, z: float) -> StringName:
	for f: Dictionary in FLATS:
		if _rect_distance(Vector2(x, z), f.center, f.half) <= 0.0:
			return f.id
	return &""


func flat(id: StringName) -> Dictionary:
	for f: Dictionary in FLATS:
		if f.id == id:
			return f
	return {}


## Anteil der Wüste (weiter gefasst als ihre ebene Fläche).
func desert_weight(x: float, z: float) -> float:
	var f := flat(&"wueste")
	var d := _rect_distance(Vector2(x, z), f.center, f.half)
	return 1.0 - smoothstep(0.0, f.margin * 1.4, d)


## Tiefe des Sees als Gewicht: 1 in der Mitte, 0 am Ufer.
func lake_weight(x: float, z: float) -> float:
	var p := (Vector2(x, z) - LAKE.center) / LAKE.radius
	var r := p.length()
	return 1.0 - smoothstep(0.35, 1.0, r)


func river_weight(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var d := INF
	for i in RIVER.size() - 1:
		d = minf(d, _segment_distance(p, RIVER[i], RIVER[i + 1]))
	return 1.0 - smoothstep(RIVER_WIDTH, RIVER_WIDTH + RIVER_BANK, d)


## Hügel, die nach außen größer werden, plus Randgebirge.
func _natural(x: float, z: float) -> float:
	var dist := Vector2(x, z).length()
	var amp := HILL_AMP * clampf(dist / 450.0, 0.35, 1.0)
	var h := _hills.get_noise_2d(x, z) * amp + _detail.get_noise_2d(x, z) * amp * 0.25
	var edge := HALF - maxf(absf(x), absf(z))
	var b := 1.0 - smoothstep(0.0, BORDER, edge)
	h += BORDER_HEIGHT * b * b * (0.75 + 0.25 * _hills.get_noise_2d(x * 2.0 + 500.0, z * 2.0))
	return h


static func _rect_distance(p: Vector2, center: Vector2, half: Vector2) -> float:
	var q := (p - center).abs() - half
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length()


static func _segment_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)
