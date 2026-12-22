class_name NaturePlan
extends RefCounted
## Bäume, Büsche, Steine und Kakteen für Valley County, ohne Nodes und reproduzierbar (gleicher
## Seed = gleiche Natur bei allen Spielern, nichts wird übertragen). Wiesen bekommen Wäldchen,
## das Randgebirge Nadelbäume und Felsen, die Wüste Kakteen. Frei bleiben Straßen, Wasser,
## Parzellen und die bebauten Flächen; nur im Wohngebiet stehen ein paar Bäume in den Gärten.
## Am Ufer wächst Schilf, im Wald stehen vereinzelt Baumstümpfe.
##
## Eintrag: {"kind", "piece" (Form aus dem Bausatz), "pos" (Vector3, auf dem Gelände), "yaw",
## "scale", "color"}. Form und Farbe sucht zum Schluss Variants aus (data/variants/<Art>.tres).

const CELL := 9.0                  ## Raster der Kandidaten (jeder bekommt einen Zufallsversatz)
const ROAD_CLEAR := 3.5            ## Abstand vom Fahrbahnrand
const LOT_CLEAR := 3.0             ## Abstand von Gebäuden
const KINDS := [&"tree_round", &"tree_pine", &"bush", &"rock", &"cactus", &"reed", &"stump"]
const BIRCH := &"birch"             ## Laubbäume stehen auch in Birkenhainen
const BIRCH_GROVE := 0.28          ## ab diesem Rauschwert ist ein Wäldchen ein Birkenhain
const REED_STEP := 1.8             ## Abstand der Kandidaten am Ufer
const STUMP_SHARE := 0.07          ## so oft steht neben einem Waldbaum ein Stumpf

const LEAVES: Array[Color] = [Color("9fd4a8"), Color("8fc49a"), Color("b8e0a0"), Color("a8d5a2"), Color("a3cf8f")]
const AUTUMN: Array[Color] = [Color("f0c27a"), Color("f2a98a")]
const NEEDLES: Array[Color] = [Color("7fb894"), Color("6fa98a"), Color("8cc3a0")]
const BUSHES: Array[Color] = [Color("9fd4a8"), Color("b8e0a0"), Color("c9e3a4")]
const DRY: Array[Color] = [Color("d8d39a"), Color("cfc58e")]
const STONES: Array[Color] = [Color("c8c2d4"), Color("d4cfdc"), Color("bdb6c9")]
const SANDSTONE: Array[Color] = [Color("e2c99a"), Color("d9b98a"), Color("e8d2aa")]
const CACTI: Array[Color] = [Color("8cc49a"), Color("9fcf9f"), Color("7fbf95")]
const REEDS: Array[Color] = [Color("a9cf95"), Color("c3d596"), Color("93c39a")]

var layout: ValleyLayout
var town: TownPlan
var items: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _forest := FastNoiseLite.new()
var _lot_grid := {}              ## Zelle (64 m) → Rechtecke von Parzellen und reservierten Flächen


func _init(valley: ValleyLayout, plan: TownPlan, seed_value := 5) -> void:
	layout = valley
	town = plan
	_rng.seed = seed_value
	_forest.seed = seed_value + 11
	_forest.frequency = 1.0 / 140.0
	_forest.fractal_octaves = 2
	_index_lots()
	_scatter()
	# Eigene Zufallsreihe: Bäume und Steine stehen unabhängig davon immer gleich
	_rng.seed = seed_value + 101
	_stumps()
	_reeds()
	_dress(seed_value)


func of_kind(kind: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for it in items:
		if it.kind == kind:
			out.append(it)
	return out


## Wie dicht der Wald hier ist (0 = Wiese, 1 = Wald).
func forest_at(x: float, z: float) -> float:
	return maxf(smoothstep(0.12, 0.45, _forest.get_noise_2d(x, z)), layout.forest_weight(x, z))


## Steht hier ein Gebäude (Parzelle oder reservierte Fläche, mit Abstand)?
func near_lot(x: float, z: float, margin := LOT_CLEAR) -> bool:
	var p := Vector2(x, z)
	for r: Rect2 in _lot_grid.get(_cell(x, z), []):
		if r.grow(margin).has_point(p):
			return true
	return false


static func _cell(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / 64.0), floori(z / 64.0))


func _index_lots() -> void:
	var rects: Array[Rect2] = []
	for l in town.lots:
		rects.append(TownPlan.footprint(l))
	rects.append_array(TownPlan.RESERVED)
	rects.append_array(TownPlan.OPEN)
	for p in TownPlan.PLOTS:
		rects.append(TownPlan.plot_rect(p))
	# Hafenbecken mit Kaimauer
	var b: Dictionary = ValleyLayout.BASIN
	rects.append(Rect2(Vector2(b.center) - Vector2(b.half) - Vector2.ONE * 4.0, Vector2(b.half) * 2.0 + Vector2.ONE * 8.0))
	for r in rects:
		var g := r.grow(LOT_CLEAR + 1.0)
		var a := _cell(g.position.x, g.position.y)
		var e := _cell(g.end.x, g.end.y)
		for cx in range(a.x, e.x + 1):
			for cz in range(a.y, e.y + 1):
				var key := Vector2i(cx, cz)
				if not _lot_grid.has(key):
					_lot_grid[key] = []
				_lot_grid[key].append(r)


func _pick(list: Array[Color]) -> Color:
	return list[_rng.randi() % list.size()]


func _scatter() -> void:
	var n := int(ValleyLayout.HALF * 2.0 / CELL)
	for iz in n:
		for ix in n:
			var x := -ValleyLayout.HALF + (ix + _rng.randf()) * CELL
			var z := -ValleyLayout.HALF + (iz + _rng.randf()) * CELL
			var roll := _rng.randf()
			var kind := _choose(x, z, roll)
			if kind == &"":
				continue
			_try(kind, x, z)


## Was hier wachsen darf (billige Prüfungen zuerst; teure folgen in _try).
func _choose(x: float, z: float, roll: float) -> StringName:
	var edge := edge_of(Vector2(x, z))
	if edge < 6.0:
		return &""
	var forest := forest_at(x, z)
	if layout.desert_weight(x, z) > 0.55:
		if roll < 0.05:
			return &"cactus"
		if roll < 0.085:
			return &"rock"
		if roll < 0.11:
			return &"bush"
		return &""
	if edge < ValleyLayout.BORDER * 0.85:
		var mountain := 1.0 - edge / (ValleyLayout.BORDER * 0.85)
		if roll < 0.08 + 0.35 * forest + 0.1 * (1.0 - mountain):
			return &"tree_pine"
		if roll < 0.16 + 0.35 * forest + 0.1 * (1.0 - mountain):
			return &"rock"
		return &""
	var tree := 0.025 + 0.5 * forest
	if roll < tree:
		return &"tree_round" if _rng.randf() < 0.82 else &"tree_pine"
	if roll < tree + 0.05 + 0.1 * forest:
		return &"bush"
	if roll < tree + 0.065 + 0.1 * forest:
		return &"rock"
	return &""


func _try(kind: StringName, x: float, z: float) -> void:
	if layout.water_weight(x, z) > 0.0:
		return
	var zone := layout.flat_at(x, z)
	# In Ort und Gewerbe nur vereinzelt Gartenbäume, nichts auf Pflaster und Beton
	if zone != &"" and zone != &"wueste" and (_rng.randf() > 0.25 or kind == &"rock"):
		return
	if layout.paving(x, z).a > 0.0:
		return
	if near_lot(x, z):
		return
	var road := layout.roads.nearest(x, z)
	if road.road >= 0 and float(road.dist) < layout.roads.half_at(road.road, road.s) + ROAD_CLEAR or layout.roads.on_patch(Vector2(x, z), ROAD_CLEAR):
		return
	var h := layout.height(x, z)
	if h < ValleyLayout.WATER_LEVEL + 0.6:
		return
	var slope := absf(layout.height(x + 1.5, z) - h) + absf(layout.height(x, z + 1.5) - h)
	var steep := kind != &"rock" and slope > 1.6
	if steep or (kind != &"rock" and h > ValleyLayout.BORDER_HEIGHT * 0.78):
		return
	var it := {"kind": kind, "pos": Vector3(x, h - 0.08, z), "yaw": _rng.randf() * TAU, "scale": 1.0, "color": Color.WHITE}
	match kind:
		&"tree_round":
			it.scale = _rng.randf_range(0.8, 1.3)
			it.color = _pick(AUTUMN) if _rng.randf() < 0.06 else _pick(LEAVES)
		&"tree_pine":
			it.scale = _rng.randf_range(0.8, 1.45)
			it.color = _pick(NEEDLES)
		&"bush":
			it.scale = _rng.randf_range(0.7, 1.3)
			it.color = _pick(DRY) if layout.desert_weight(x, z) > 0.4 else _pick(BUSHES)
		&"rock":
			it.scale = _rng.randf_range(0.5, 2.2)
			it.color = _pick(SANDSTONE) if layout.desert_weight(x, z) > 0.4 else _pick(STONES)
			it.pos.y -= 0.15 * float(it.scale)
		&"cactus":
			it.scale = _rng.randf_range(0.7, 1.25)
			it.color = _pick(CACTI)
	items.append(it)


## Jede Pflanze und jeder Stein bekommt seine Form, passend zu Wald, Gebirge oder Wüste.
func _dress(seed_value: int) -> void:
	var variants := Variants.new(seed_value)
	for it in items:
		var p := Vector2(it.pos.x, it.pos.z)
		var place := Variants.place_at(layout, p)
		if place == &"land" and forest_at(p.x, p.y) > 0.5:
			place = &"wald"
		var birch: bool = it.kind == &"tree_round" and _forest.get_noise_2d(p.x * 1.7 + 900.0, p.y * 1.7 - 400.0) > BIRCH_GROVE
		variants.dress(it, BIRCH if birch else it.kind, place)


## Baumstümpfe neben einzelnen Bäumen im dichten Wald.
func _stumps() -> void:
	for tree in of_kind(&"tree_round"):
		var a := _rng.randf() * TAU
		var pick := _rng.randf()
		var p: Vector3 = tree.pos + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(2.4, 3.6)
		if pick > STUMP_SHARE or forest_at(p.x, p.z) < 0.5 or layout.water_weight(p.x, p.z) > 0.0:
			continue
		if layout.roads.on_road(p.x, p.z, ROAD_CLEAR) or near_lot(p.x, p.z):
			continue
		p.y = layout.height(p.x, p.z) - 0.04
		items.append({"kind": &"stump", "pos": p, "yaw": a, "scale": _rng.randf_range(0.8, 1.25), "color": _pick(LEAVES)})


## Schilf entlang der Uferlinie von See und Fluss, in Gruppen.
func _reeds() -> void:
	var lake: Dictionary = ValleyLayout.LAKE
	var r: Vector2 = lake.radius
	var n := int(TAU * (r.x + r.y) * 0.45 / REED_STEP)
	for i in n:
		var d := Vector2.from_angle(TAU * i / n)
		_reed(Vector2(lake.center) + d * r * 0.6, Vector2(lake.center) + d * r)
	for i in ValleyLayout.RIVER.size() - 1:
		var a := ValleyLayout.RIVER[i]
		var b := ValleyLayout.RIVER[i + 1]
		var side := (b - a).normalized().orthogonal() * (ValleyLayout.RIVER_WIDTH + ValleyLayout.RIVER_BANK)
		var steps := int(a.distance_to(b) / REED_STEP)
		for k in steps:
			var p := a.lerp(b, float(k) / steps)
			for s: float in [-1.0, 1.0]:
				_reed(p, p + side * s)


## Sucht zwischen Wasser und Land die Uferlinie und pflanzt dort (oder kurz davor) Schilf.
func _reed(wet: Vector2, dry: Vector2) -> void:
	var clump := _forest.get_noise_2d(dry.x * 5.0, dry.y * 5.0)
	var pick := _rng.randf()
	var out := _rng.randf_range(-0.5, 2.6)
	var it := {"kind": &"reed", "yaw": _rng.randf() * TAU, "scale": _rng.randf_range(0.75, 1.25), "color": _pick(REEDS)}
	if clump < 0.02 or pick > 0.75:
		return
	if layout.height(wet.x, wet.y) > ValleyLayout.WATER_LEVEL or layout.height(dry.x, dry.y) < ValleyLayout.WATER_LEVEL:
		return
	var a := wet
	var b := dry
	for _i in 7:
		var m := (a + b) * 0.5
		if layout.height(m.x, m.y) < ValleyLayout.WATER_LEVEL:
			a = m
		else:
			b = m
	var p := a + (wet - dry).normalized() * out
	var h := layout.height(p.x, p.y)
	if h < ValleyLayout.WATER_LEVEL - 0.7 or h > ValleyLayout.WATER_LEVEL + 0.5 or edge_of(p) < 6.0:
		return
	if layout.flat_at(p.x, p.y) != &"" or near_lot(p.x, p.y) or layout.roads.on_road(p.x, p.y, ROAD_CLEAR):
		return
	it.pos = Vector3(p.x, h, p.y)
	items.append(it)


## Abstand zum Kartenrand.
static func edge_of(p: Vector2) -> float:
	return ValleyLayout.HALF - maxf(absf(p.x), absf(p.y))
