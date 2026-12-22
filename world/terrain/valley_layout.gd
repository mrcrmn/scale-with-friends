class_name ValleyLayout
extends RefCounted
## Valley County ohne Nodes: Höhe, Bodenart und Farbe für jeden Punkt der Karte.
## tools/build_terrain.gd schreibt daraus die Terrain3D-Daten; die Tests prüfen,
## dass bebaute Flächen eben bleiben, die Ränder ansteigen und alles befahrbar ist.
## Ursprung = Garage, -Z ist Norden.
##
## Aufbau der Höhe: Hügel und Randgebirge → Landformen (Stadtberg, Windrücken, Tafelberg …)
## → See und Fluss → ebene Flächen und Terrassen (FLATS) → Becken (POOLS) → Hafenbecken →
## Straßen. Senkrechte Kanten kann das Gelände nicht (Punktabstand 2 m): Terrassen haben
## eine Kante von genau einer Zelle, die eine Stützmauer aus RoadStructures verdeckt.

const HALF := 1024.0           ## Karte reicht auf X und Z von -HALF bis +HALF
const SPACING := 2.0           ## Meter zwischen zwei Höhenpunkten
const BORDER := 230.0          ## Breite des Randgebirges
const BORDER_HEIGHT := 68.0
const HILL_AMP := 7.0
const WATER_LEVEL := -1.2      ## Wasserspiegel von See und Fluss
const EDGE := 2.0              ## Übergang an einer Stützmauer: genau eine Zelle

enum Ground { GRASS, SAND, ROCK, SHORE, LAKEBED, PAVED }

## Höhen der Stadt: Unterstadt (Garage), zwei Hangstraßen, Oberstadt mit Marktplatz
const TIER_1 := 7.0
const TIER_2 := 14.0
const TIER_3 := 21.0
const PLATEAU := 12.0          ## Industrie
const MESA := 32.0             ## Wüste

## Ebene Flächen (Rechteck mit Mitte und halber Größe): hier stehen Gebäude, Racks und Kisten.
## margin = Übergang zum Gelände; edge = eigener Übergang je Seite (West, Ost, Nord, Süd).
## Spätere Einträge liegen über früheren.
const FLATS := [
	{"id": &"wohngebiet", "center": Vector2(14, -16), "half": Vector2(144, 60), "height": 0.0, "margin": 40.0,
		"edge": Vector4(26, 40, 60, 14)},
	{"id": &"gewerbegebiet", "center": Vector2(-370, 20), "half": Vector2(118, 90), "height": 0.0, "margin": 60.0,
		"edge": Vector4(60, 40, 60, 60)},
	{"id": &"industrie", "center": Vector2(-500, -540), "half": Vector2(140, 120), "height": PLATEAU, "margin": 90.0,
		"edge": Vector4(90, 30, 90, 90)},      # im Osten hält ein Damm den Stausee
	{"id": &"hafen", "center": Vector2(530, 692), "half": Vector2(150, 55), "height": 1.0, "margin": 45.0,
		"edge": Vector4(50, 40, 8, 45)},
	{"id": &"wueste", "center": Vector2(640, -590), "half": Vector2(150, 140), "height": MESA, "margin": 70.0,
		"edge": Vector4(60, 80, 80, 50)},
	# Altstadt: drei Terrassen übereinander, Nordkante jeweils Stützmauer
	{"id": &"hang_1", "center": Vector2(22, 82), "half": Vector2(78, 22), "height": TIER_1, "margin": 30.0,
		"edge": Vector4(34, 30, EDGE, 12)},
	{"id": &"hang_2", "center": Vector2(22, 140), "half": Vector2(78, 22), "height": TIER_2, "margin": 30.0,
		"edge": Vector4(34, 34, EDGE, 12)},
	{"id": &"altstadt", "center": Vector2(22, 219), "half": Vector2(78, 43), "height": TIER_3, "margin": 30.0,
		"edge": Vector4(34, 40, EDGE, EDGE)},
	# Uferplatz am Westufer
	{"id": &"ufer", "center": Vector2(334, 470), "half": Vector2(20, 26), "height": 1.0, "margin": 22.0},
]
## See als ovale Senke; der Hafen liegt an seinem Südufer.
const LAKE := {"center": Vector2(540, 420), "radius": Vector2(190, 150), "depth": -9.0}
## Fluss vom Staudamm um die Altstadt herum in den See und weiter in einen stillen Weiher:
## Ein Durchbruch bis an den Kartenrand risse ein Loch in den Horizont.
const RIVER: Array[Vector2] = [
	Vector2(-230, -396), Vector2(-226, -330), Vector2(-196, -230), Vector2(-182, -110), Vector2(-176, 44),
	Vector2(-196, 160), Vector2(-190, 260), Vector2(-120, 338), Vector2(10, 358), Vector2(130, 350),
	Vector2(250, 342), Vector2(400, 384),
	Vector2(690, 480), Vector2(752, 600), Vector2(772, 720), Vector2(748, 800)]
## Je Flusspunkt: halbe Breite der Rinne und Breite der Böschung
const RIVER_SHAPE: Array[Vector2] = [
	Vector2(9, 30), Vector2(7, 26), Vector2(6, 20), Vector2(6, 14), Vector2(6, 12),
	Vector2(7, 14), Vector2(8, 16), Vector2(8, 22), Vector2(8, 24), Vector2(8, 22),
	Vector2(9, 20), Vector2(12, 26),
	Vector2(12, 26), Vector2(10, 16), Vector2(14, 24), Vector2(42, 34)]
const RIVER_WIDTH := 42.0      ## größte halbe Breite der Rinne
const RIVER_BANK := 34.0       ## größte Böschung bis zum Gelände
const RIVER_DEPTH := -4.0
## Hafenbecken: Bucht vom See bis an die Kaimauer (Nordkante des Hafens), steil abfallend.
const BASIN := {"center": Vector2(580, 580), "half": Vector2(120, 54), "depth": -6.0, "edge": 3.0}
## Stehendes Wasser mit eigenem Spiegel (Ellipsen): Stausee über dem Fluss, Teich im Park.
const POOLS := [
	{"id": &"stausee", "center": Vector2(-218, -520), "radius": Vector2(100, 100), "level": 18.6, "floor": 7.0,
		"wall": Rect2(-262, -470, 68, 54)},
	{"id": &"teich", "center": Vector2(66, -52), "radius": Vector2(19, 13), "level": -0.3, "floor": -1.0},
]
## Staumauer: gerade Krone zwischen zwei Talschultern (West → Ost)
const DAM := {"from": Vector2(-292, -414), "to": Vector2(-184, -414), "crest": 21.0, "width": 9.0}

const GRASS := Color("a8d5a2")
const GRASS_LIGHT := Color("bfe3a6")
const GRASS_DARK := Color("8fc49a")
const FOREST_FLOOR := Color("93bd8c")
const SAND := Color("f1dca6")
const TERRACOTTA: Array[Color] = [Color("ecc2a0"), Color("f3dcb4"), Color("e4b094"), Color("f0d0aa"), Color("dfbf9f")]
const SHORE := Color("ead9b5")
const LAKEBED := Color("8fbfbf")
const ROCK := Color("c8c2d4")
const ROAD_SHOULDER := Color("ddd3bd")   ## heller Kiesstreifen neben der Fahrbahn
const GRAVEL := Color("d9c6a5")          ## Schotterstrecke
const PLAZA := Color("e6dac6")
const CONCRETE := Color("d3d1d9")
const SLAB := Color("dcd8d0")
const DIRT := Color("dcc7a4")            ## abgesteckter Bauplatz (TownPlan.PLOTS)
## Pflaster und Beton: Fläche, Farbe. Der Rest der ebenen Flächen bleibt grün.
const PAVED: Array[Array] = [
	[Rect2(-26, 176, 50, 86), PLAZA], [Rect2(26, 244, 44, 18), PLAZA], [Rect2(70, 200, 12, 62), PLAZA],
	[Rect2(62, 118, 16, 43), SLAB], [Rect2(-56, 203, 30, 19), PLAZA],
	[Rect2(-406, -12, 118, 82), SLAB], [Rect2(-442, 23, 40, 26), SLAB], [Rect2(-468, -10, 28, 30), SLAB],
	[Rect2(-420, 78, 106, 30), SLAB], [Rect2(-404, -62, 118, 24), SLAB], [Rect2(-276, -56, 26, 24), SLAB], [Rect2(-278, 23, 20, 20), SLAB],
	[Rect2(-612, -630, 64, 204), CONCRETE], [Rect2(-540, -624, 72, 48), CONCRETE], [Rect2(-478, -468, 56, 34), CONCRETE],
	[Rect2(-474, -626, 82, 44), CONCRETE],
	[Rect2(384, 636, 276, 32), CONCRETE], [Rect2(384, 676, 122, 66), CONCRETE], [Rect2(612, 676, 52, 40), CONCRETE],
	[Rect2(766, -516, 40, 32), SLAB],
	# Zufahrten der Bauplätze (TownPlan.PLOTS)
	[Rect2(299, 463, 18, 14), GRAVEL], [Rect2(641, -704, 18, 26), GRAVEL], [Rect2(-456, -495, 16, 21), GRAVEL],
	[Rect2(550, 674, 20, 15), GRAVEL],
	[Rect2(-62, -51, 24, 14), GRAVEL],   # Parkplatz der Bar (TownPlan.BAR_LOT)
	[Rect2(311, 460, 14, 20), GRAVEL],      # Parkplatz am Bogenplatz
]
const GRID := 64.0             ## Raster für die Suche nach ebenen Flächen und Flussabschnitten

var roads: RoadNetwork          ## Straßennetz; das Gelände darunter ist eben
var _hills := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _tint := FastNoiseLite.new()
var _portals: Array[Dictionary] = []
var _river_grid := {}           ## ebenso die Abschnitte des Flusses
var _flat_grid := {}            ## Vector2i -> Indizes in FLATS, deren Übergang hierher reicht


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
	for i in FLATS.size():
		var f: Dictionary = FLATS[i]
		var e: Vector4 = f.get("edge", Vector4.ONE * float(f.margin))
		var a := Vector2(f.center) - Vector2(f.half) - Vector2(e.x, e.z)
		var b := Vector2(f.center) + Vector2(f.half) + Vector2(e.y, e.w)
		_enter(_flat_grid, a, b, i)
	for i in RIVER.size() - 1:
		var reach := maxf(RIVER_SHAPE[i].x + RIVER_SHAPE[i].y, RIVER_SHAPE[i + 1].x + RIVER_SHAPE[i + 1].y) * Vector2.ONE
		_enter(_river_grid, RIVER[i].min(RIVER[i + 1]) - reach, RIVER[i].max(RIVER[i + 1]) + reach, i)
	roads = RoadNetwork.new(base_height, _flat_info)
	_portals = portals()


## Trägt i in alle Rasterfelder zwischen a und b ein.
static func _enter(grid: Dictionary, a: Vector2, b: Vector2, i: int) -> void:
	for cx in range(floori(a.x / GRID), floori(b.x / GRID) + 1):
		for cz in range(floori(a.y / GRID), floori(b.y / GRID) + 1):
			var key := Vector2i(cx, cz)
			if not grid.has(key):
				grid[key] = PackedInt32Array()
			grid[key].append(i)


## Geländehöhe in Metern, unter Straßen eben auf Fahrbahnhöhe (Brücken und Tunnel lassen das
## Gelände in Ruhe).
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
	for i: int in _flats_near(x, z):
		var w := flat_weight(FLATS[i], x, z)
		if w > 0.0:
			h = lerpf(h, FLATS[i].height, w)
	for p: Dictionary in POOLS:
		var w := pool_weight(p, x, z)
		if w > 0.0:
			h = lerpf(h, minf(h, p.floor), w)
	# Hafenbecken zuletzt: schneidet steil in die Hafenfläche (dort steht die Kaimauer)
	var bw := basin_weight(x, z)
	if bw > 0.0:
		h = lerpf(h, minf(h, BASIN.depth), bw)
	return h


# --- Wasser -----------------------------------------------------------------------------------

## 1 im Hafenbecken, auf BASIN.edge Metern steil auf 0 am Rand.
func basin_weight(x: float, z: float) -> float:
	var d := _rect_distance(Vector2(x, z), BASIN.center, BASIN.half)
	return 1.0 - smoothstep(0.0, BASIN.edge, d)


## Wasser an dieser Stelle: See, Fluss, Hafenbecken oder Becken (0 bis 1).
func water_weight(x: float, z: float) -> float:
	var w := maxf(maxf(lake_weight(x, z), river_weight(x, z)), basin_weight(x, z))
	for p: Dictionary in POOLS:
		w = maxf(w, pool_weight(p, x, z))
	return w


## Wasserspiegel an dieser Stelle (Stausee und Teich haben ihren eigenen).
func water_level(x: float, z: float) -> float:
	for p: Dictionary in POOLS:
		if pool_weight(p, x, z) > 0.0:
			return p.level
	return WATER_LEVEL


## Steht der Punkt unter Wasser?
func is_wet(x: float, z: float) -> bool:
	return water_weight(x, z) > 0.0 and height(x, z) < water_level(x, z)


## Tiefe des Sees als Gewicht: 1 in der Mitte, 0 am Ufer.
func lake_weight(x: float, z: float) -> float:
	var p := (Vector2(x, z) - LAKE.center) / LAKE.radius
	var r := p.length()
	return 1.0 - smoothstep(0.35, 1.0, r)


func pool_weight(pool: Dictionary, x: float, z: float) -> float:
	var p := Vector2(x, z)
	var r := ((p - Vector2(pool.center)) / Vector2(pool.radius)).length()
	var w := 1.0 - smoothstep(0.55, 1.0, r) if r < 1.0 else 0.0
	if pool.has("wall"):
		# Vor der Staumauer steht das Wasser tief bis an den Beton
		var wall: Rect2 = pool.wall
		w = maxf(w, 1.0 - smoothstep(0.0, 14.0, _rect_distance(p, wall.get_center(), wall.size * 0.5)))
	return w


func river_weight(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := 0.0
	for i: int in _river_grid.get(Vector2i(floori(x / GRID), floori(z / GRID)), PackedInt32Array()):
		var a := RIVER[i]
		var b := RIVER[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := p.distance_to(a + ab * t)
		var shape := RIVER_SHAPE[i].lerp(RIVER_SHAPE[i + 1], t)
		best = maxf(best, 1.0 - smoothstep(shape.x, shape.x + shape.y, d))
	return best


## Tunnelmünder: {pos (Mitte), into (Richtung in den Berg), half (halbe Fahrbahn)}. Tunnel laufen
## entlang einer Achse, und die Münder liegen auf Vielfachen von 8 m: Auch in den gröberen Stufen
## von Terrain3D bleibt dort ein Loch.
func portals() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ri in roads.roads.size():
		for sp: Dictionary in roads.roads[ri].spans:
			if sp.kind != RoadNetwork.TUNNEL:
				continue
			for end: Array in [[sp.from, 1.0], [sp.to, -1.0]]:
				var into: Vector2 = (roads.direction_at(ri, end[0]) * float(end[1])).round()
				var p := roads.point_at(ri, end[0]) - into
				out.append({"pos": p.snapped(Vector2.ONE * 8.0), "into": into, "half": roads.roads[ri].half})
	return out


## Hat das Gelände an diesem Punkt ein Loch (Tunnelmund)?
func is_hole(x: float, z: float) -> bool:
	for p: Dictionary in _portals:
		var d := Vector2(x, z) - Vector2(p.pos)
		if absf(d.dot(p.into)) < 0.5 and absf(d.dot((p.into as Vector2).orthogonal())) < 4.5:
			return true
	return false


# --- Bodenart und Farbe -----------------------------------------------------------------------

## Bodenart für Fahrphysik und Farbe.
func ground(x: float, z: float) -> Ground:
	var h := height(x, z)
	if h < WATER_LEVEL - 0.4:
		return Ground.LAKEBED
	if h < WATER_LEVEL + 0.6 and water_weight(x, z) > 0.0:
		return Ground.SHORE
	if desert_weight(x, z) > 0.5:
		return Ground.SAND
	if h > BORDER_HEIGHT * 0.55 and _border(x, z) > 0.02:
		return Ground.ROCK
	if paving(x, z).a > 0.5:
		return Ground.PAVED
	return Ground.GRASS


## Farbe für die Farbkarte (Pastell, leicht gesprenkelt).
func color(x: float, z: float) -> Color:
	var h := height(x, z)
	var t := _tint.get_noise_2d(x, z)
	var c := GRASS.lerp(GRASS_LIGHT, clampf(t * 1.6, 0.0, 1.0)).lerp(GRASS_DARK, clampf(-t * 1.6, 0.0, 1.0))
	c = c.lerp(FOREST_FLOOR, 0.7 * forest_weight(x, z))
	var dry := smoothstep(0.25, 0.75, desert_weight(x, z))
	var slope := 0.0
	if dry > 0.0 or h > 14.0:
		slope = maxf(absf(height(x + SPACING, z) - h), absf(height(x, z + SPACING) - h)) / SPACING
	if dry > 0.0:
		# Tafelberg: an steilen Wänden Gesteinsschichten in Terrakotta
		var layer := fposmod(h * 0.42 + t * 0.7, float(TERRACOTTA.size()))
		var strata := TERRACOTTA[int(layer)].lerp(TERRACOTTA[(int(layer) + 1) % TERRACOTTA.size()], smoothstep(0.75, 1.0, fposmod(layer, 1.0)))
		var dune := SAND.lerp(SAND.darkened(0.06), clampf(t + 0.5, 0.0, 1.0))
		c = c.lerp(dune.lerp(strata, smoothstep(0.22, 0.5, slope)), dry)
	var stone := ROCK.lerp(ROCK.lightened(0.15), clampf(t + 0.5, 0.0, 1.0))
	c = c.lerp(stone, smoothstep(BORDER_HEIGHT * 0.45, BORDER_HEIGHT * 0.7, h) * smoothstep(0.0, 0.1, _border(x, z)))
	# Steile Böschungen außerhalb der Wüste zeigen Fels
	c = c.lerp(stone, smoothstep(0.95, 1.3, slope) * (1.0 - dry) * 0.8)
	var pave := paving(x, z)
	if pave.a > 0.0:
		var tone := Color(pave, 1.0)
		c = c.lerp(tone.lerp(tone.darkened(0.06), clampf(t + 0.5, 0.0, 1.0)), pave.a)
	for p in TownPlan.PLOTS:
		var d := _rect_distance(Vector2(x, z), p.center, Vector2(p.size) * 0.5 - Vector2.ONE)
		if d < 3.0:
			c = c.lerp(DIRT.lerp(DIRT.darkened(0.08), clampf(t + 0.5, 0.0, 1.0)), (0.55 if dry > 0.5 else 0.8) * (1.0 - smoothstep(0.0, 3.0, d)))
	var wet := water_weight(x, z)
	if wet > 0.0:
		var level := water_level(x, z)
		c = c.lerp(SHORE, smoothstep(level + 1.6, level + 0.3, h))
		c = c.lerp(LAKEBED, smoothstep(level - 0.2, level - 2.0, h))
	return _road_color(c, x, z)


## Kiesstreifen an Landstraßen, im Ort reicht das Gras bis an den Bordstein. Mitten unter der
## Fahrbahn hat das Gelände deren Farbe: In der Ferne rechnet Terrain3D gröber, dann fällt es
## nicht auf, wenn an einer Kuppe Boden durch die Straße schaut.
func _road_color(c: Color, x: float, z: float) -> Color:
	var n := roads.nearest(x, z)
	if n.road < 0:
		return c
	var r: Dictionary = roads.roads[n.road]
	if roads.span_at(n.road, n.s) != &"":
		return c
	var half: float = r.half
	if r.surface == RoadNetwork.GRAVEL:
		return c.lerp(GRAVEL, 0.9 * (1.0 - smoothstep(half - 0.3, half + 1.8, n.dist)))
	if r.kind == RoadNetwork.COUNTRY:
		c = c.lerp(ROAD_SHOULDER, 0.6 * (1.0 - smoothstep(half, half + RoadNetwork.SHOULDER + 1.0, n.dist)))
	return Palette.ROAD if float(n.dist) < half - 1.2 else c


## Pflaster oder Beton an dieser Stelle: Farbe, Deckkraft = Anteil (am Rand auf 3 m weich).
func paving(x: float, z: float) -> Color:
	var out := Color(0, 0, 0, 0)
	for e in PAVED:
		var r: Rect2 = e[0]
		if x < r.position.x - 3.0 or x > r.end.x + 3.0 or z < r.position.y - 3.0 or z > r.end.y + 3.0:
			continue
		var w := 1.0 - smoothstep(0.0, 3.0, _rect_distance(Vector2(x, z), r.get_center(), r.size * 0.5))
		if w > out.a:
			out = Color(e[1], w)
	return out


## Dichter Wald (0 bis 1): der Forst im Südwesten, durch den die Schotterstrecke führt.
func forest_weight(x: float, z: float) -> float:
	var d := ((Vector2(x, z) - Vector2(-430, 330)) / Vector2(230, 190)).length()
	return 1.0 - smoothstep(0.75, 1.0, d + _detail.get_noise_2d(x, z) * 0.12)


# --- Ebene Flächen ----------------------------------------------------------------------------

func _flats_near(x: float, z: float) -> PackedInt32Array:
	return _flat_grid.get(Vector2i(floori(x / GRID), floori(z / GRID)), PackedInt32Array())


## Gewicht und Höhe der stärksten ebenen Fläche an dieser Stelle (für die Straßenprofile).
func _flat_info(x: float, z: float) -> Vector2:
	var best := Vector2.ZERO
	for i: int in _flats_near(x, z):
		var w := flat_weight(FLATS[i], x, z)
		if w >= best.x and w > 0.0:
			best = Vector2(w, FLATS[i].height)
	return best


## 1 in einer ebenen Fläche, weich abfallend bis 0 am Ende des Übergangs (je Seite eigene Breite).
func flat_weight(f: Dictionary, x: float, z: float) -> float:
	var dx := absf(x - f.center.x) - float(f.half.x)
	var dz := absf(z - f.center.y) - float(f.half.y)
	if dx <= 0.0 and dz <= 0.0:
		return 1.0
	var mx: float = f.margin
	var mz: float = f.margin
	if f.has("edge"):
		var e: Vector4 = f.edge
		mx = e.x if x < f.center.x else e.y
		mz = e.z if z < f.center.y else e.w
	var q := Vector2(maxf(dx, 0.0) / mx, maxf(dz, 0.0) / mz)
	return 1.0 - smoothstep(0.0, 1.0, q.length())


func flat_at(x: float, z: float) -> StringName:
	var out := &""
	for i: int in _flats_near(x, z):
		var f: Dictionary = FLATS[i]
		if absf(x - f.center.x) <= f.half.x and absf(z - f.center.y) <= f.half.y:
			out = f.id
	return out


func flat(id: StringName) -> Dictionary:
	for f: Dictionary in FLATS:
		if f.id == id:
			return f
	return {}


## Anteil der Wüste (weiter gefasst als ihre ebene Fläche: Tafelberg, Schlucht und Vorland).
func desert_weight(x: float, z: float) -> float:
	if x < 240.0 or z > -120.0:
		return 0.0
	var d := _rect_distance(Vector2(x, z), Vector2(620, -520), Vector2(210, 210))
	return 1.0 - smoothstep(0.0, 110.0, d + _detail.get_noise_2d(x, z) * 40.0)


# --- Landformen -------------------------------------------------------------------------------

## Hügel, die nach außen größer werden, Landformen, Randgebirge.
func _natural(x: float, z: float) -> float:
	var dist := Vector2(x, z).length()
	var amp := HILL_AMP * clampf(dist / 450.0, 0.3, 1.0)
	var h := _hills.get_noise_2d(x, z) * amp + _detail.get_noise_2d(x, z) * amp * 0.25
	if h < 0.0:
		h *= 0.4      # Mulden bleiben flach: Wiesen liegen nicht unter dem Wasserspiegel
	h = _town_hill(x, z, h)
	h = _ridge(x, z, h)
	h = _south_bank(x, z, h)
	h = _dam_shoulders(x, z, h)
	h = _table_mountain(x, z, h)
	h += BORDER_HEIGHT * _border(x, z) * (0.75 + 0.25 * _hills.get_noise_2d(x * 2.0 + 500.0, z * 2.0))
	return h


## Randgebirge: 0 im Tal, 1 an der Kartenkante.
func _border(x: float, z: float) -> float:
	var edge := HALF - maxf(absf(x), absf(z))
	var b := 1.0 - smoothstep(0.0, BORDER, edge)
	return b * b


## Stadtberg südlich der Main Street: steigt in Wellen an (davor liegt je Terrasse eine Mauer)
## und fällt nach Süden zum Fluss ab.
const TOWN_PROFILE: Array[Vector2] = [Vector2(42, 0), Vector2(58, 3), Vector2(104, 7), Vector2(116, 10),
	Vector2(162, 14), Vector2(174, 17), Vector2(200, 19.5), Vector2(248, 18.5), Vector2(264, 16.5), Vector2(300, 6.5),
	Vector2(334, 1)]


func _town_hill(x: float, z: float, h: float) -> float:
	if z < 42.0 or z > 334.0 or x < -150.0 or x > 250.0:
		return h
	var i := 1
	while TOWN_PROFILE[i].x < z:
		i += 1
	var a := TOWN_PROFILE[i - 1]
	var b := TOWN_PROFILE[i]
	var p := lerpf(a.y, b.y, (z - a.x) / (b.x - a.x))
	var side := smoothstep(-150.0, -62.0, x) * (1.0 - smoothstep(150.0, 250.0, x))
	return h * (1.0 - side) + p * side + h * 0.15 * side


## Windrücken im Norden: langer Kamm zwischen Staudamm und Wüste.
func _ridge(x: float, z: float, h: float) -> float:
	if z > -220.0 or z < -720.0 or x < -285.0 or x > 525.0:
		return h
	var a := Vector2(-90, -452)
	var b := Vector2(330, -486)
	var d := _segment_distance(Vector2(x, z), a, b)
	var w := 1.0 - smoothstep(18.0, 190.0, d)
	return h + 38.0 * w * w * (0.9 + 0.35 * _hills.get_noise_2d(x * 1.6, z * 1.6))


## Anhöhe südlich des Flusses: hier landet der Viadukt.
func _south_bank(x: float, z: float, h: float) -> float:
	var q := ((Vector2(x, z) - Vector2(50, 440)) / Vector2(180, 100)).length()
	return h + 11.0 * (1.0 - smoothstep(0.1, 1.0, q)) if q < 1.0 else h


## Talschultern links und rechts der Staumauer, dahinter der Rand des Stausees.
func _dam_shoulders(x: float, z: float, h: float) -> float:
	if x < -460.0 or x > -20.0 or z < -720.0 or z > -290.0:
		return h
	var line := _segment_distance(Vector2(x, z), Vector2(-330, -420), Vector2(-120, -420))
	var rim := absf(((Vector2(x, z) - Vector2(-218, -520)) / Vector2(116, 116)).length() - 1.0) * 120.0
	if z > -470.0 and absf(x + 228.0) < 48.0:
		rim = INF      # hier hält die Staumauer das Wasser
	var w := 1.0 - smoothstep(16.0, 90.0, minf(line, rim))
	return lerpf(h, maxf(h, 21.0), w)


## Tafelberg der Wüste: Hochland mit steilem Rand, davor einzelne Felstürme.
const BUTTES: Array[Vector4] = [Vector4(430, -560, 26, 24), Vector4(392, -640, 18, 30), Vector4(770, -420, 22, 19),
	Vector4(604, -408, 19, 15), Vector4(560, -690, 24, 17)]     ## x, z, Radius, Höhe über dem Boden


func _table_mountain(x: float, z: float, h: float) -> float:
	if x < 300.0 or z > -160.0:
		return h
	var wobble := _detail.get_noise_2d(x * 1.4, z * 1.4) * 34.0
	var d := _rect_distance(Vector2(x, z), Vector2(660, -580), Vector2(190, 190)) + wobble
	# Zwei Stufen: Sockel und Tafel, dazwischen ein Absatz, auf dem die Straße steigt
	var base := 15.0 * (1.0 - smoothstep(30.0, 120.0, d))
	var top := (MESA + 6.0 - 15.0) * (1.0 - smoothstep(-6.0, 22.0, d))
	h = lerpf(h, h * 0.6, base / 15.0) + base + top
	for b in BUTTES:
		var r := Vector2(x - b.x, z - b.y).length() + wobble * 0.18
		if r < b.z * 1.6:
			h += b.w * (1.0 - smoothstep(b.z * 0.62, b.z, r)) + b.w * 0.18 * (1.0 - smoothstep(b.z * 0.8, b.z * 1.6, r))
	return h


static func _rect_distance(p: Vector2, center: Vector2, half: Vector2) -> float:
	var q := (p - center).abs() - half
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length()


static func _segment_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)
