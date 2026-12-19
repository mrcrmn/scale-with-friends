class_name NaturePlan
extends RefCounted
## Bäume, Büsche, Steine und Kakteen für Valley County, ohne Nodes und reproduzierbar (gleicher
## Seed = gleiche Natur bei allen Spielern, nichts wird übertragen). Wiesen bekommen Wäldchen,
## das Randgebirge Nadelbäume und Felsen, die Wüste Kakteen. Frei bleiben Straßen, Wasser,
## Parzellen und die bebauten Flächen; nur im Wohngebiet stehen ein paar Bäume in den Gärten.
##
## Eintrag: {"kind", "pos" (Vector3, auf dem Gelände), "yaw", "scale", "color"}

const CELL := 9.0                  ## Raster der Kandidaten (jeder bekommt einen Zufallsversatz)
const ROAD_CLEAR := 3.5            ## Abstand vom Fahrbahnrand
const LOT_CLEAR := 3.0             ## Abstand von Gebäuden
const KINDS := [&"tree_round", &"tree_pine", &"bush", &"rock", &"cactus"]

const LEAVES: Array[Color] = [Color("9fd4a8"), Color("8fc49a"), Color("b8e0a0"), Color("a8d5a2"), Color("a3cf8f")]
const AUTUMN: Array[Color] = [Color("f0c27a"), Color("f2a98a")]
const NEEDLES: Array[Color] = [Color("7fb894"), Color("6fa98a"), Color("8cc3a0")]
const BUSHES: Array[Color] = [Color("9fd4a8"), Color("b8e0a0"), Color("c9e3a4")]
const DRY: Array[Color] = [Color("d8d39a"), Color("cfc58e")]
const STONES: Array[Color] = [Color("c8c2d4"), Color("d4cfdc"), Color("bdb6c9")]
const SANDSTONE: Array[Color] = [Color("e2c99a"), Color("d9b98a"), Color("e8d2aa")]
const CACTI: Array[Color] = [Color("8cc49a"), Color("9fcf9f"), Color("7fbf95")]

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


func of_kind(kind: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for it in items:
		if it.kind == kind:
			out.append(it)
	return out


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
	var edge := ValleyLayout.HALF - maxf(absf(x), absf(z))
	if edge < 6.0:
		return &""
	var forest := smoothstep(0.12, 0.45, _forest.get_noise_2d(x, z))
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
	if zone == &"wohngebiet" and (_rng.randf() > 0.25 or kind == &"rock"):
		return
	if zone != &"" and zone != &"wohngebiet" and zone != &"wueste":
		return
	if near_lot(x, z):
		return
	var road := layout.roads.nearest(x, z)
	if road.road >= 0 and float(road.dist) < float(layout.roads.roads[road.road].half) + ROAD_CLEAR:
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
