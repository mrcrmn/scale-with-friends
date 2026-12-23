class_name MeadowPlan
extends RefCounted
## Kleines am Boden für Valley County: Gras, Blumen und Pilze, je Feld (CELL × CELL Meter)
## ausgerechnet. Jedes Feld hat seinen eigenen Zufalls-Seed aus seiner Lage: Host und Gast sehen
## dasselbe, egal woher sie kommen, und Meadow muss nur die Felder rund um die Kamera füllen.
##
## Eintrag wie im NaturePlan: {"kind", "piece", "pos", "yaw", "scale", "color"}; welche Gräser und Blumen in
## einem Feld vorkommen, sagt data/variants/ (höchstens drei je Art, jede kostet einen Zeichenaufruf).

const CELL := 32.0
const TRIES := 60                ## Büschelgruppen je Feld, die einen Platz suchen
const GROUP := {&"grass_tuft": 4, &"flower": 5, &"mushroom": 2}   ## höchstens so viele je Gruppe
const SPREAD := 1.1              ## Radius einer Gruppe
const BUMP := 0.35               ## so stark darf das Gefälle innerhalb einer Gruppe wechseln (m)
const STEEP := 0.8               ## steiler steht kein Gras mehr
const LOT_CLEAR := 0.3           ## Abstand von Hauswänden
const ROAD_CLEAR := 1.2          ## Abstand vom Fahrbahnrand der Landstraßen
const TOWN_CLEAR := 2.0          ## im Ort: Bordstein und Gehweg freihalten

## Gras, das über Plattenkanten, Bankette und Auffahrten hängt: Abstand der Stellen, Größe
const FRINGE_STEP := 0.9
const FRINGE_SCALE := Vector2(0.28, 0.6)

const GRASS: Array[Color] = [Color("72bd6c"), Color("86c968"), Color("62b071")]
const STRAW: Array[Color] = [Color("e0cd86"), Color("d2bd78")]
## Je Blumenwiese eine Hauptfarbe
const PETALS: Array[Color] = [Color("fbf8f2"), Color("ffb7c3"), Color("cdb8f2"), Color("ffe08a"), Color("a9cff2")]
const CAPS: Array[Color] = [Color("f2a08e"), Color("e6b98a")]

var nature: NaturePlan
var ground: GroundPlan
var layout: ValleyLayout
var _patch := FastNoiseLite.new()
var _fringe := {}                 ## Feld → Array[Vector2], Büschel an Kanten


func _init(plan: NaturePlan, ground_plan: GroundPlan) -> void:
	nature = plan
	ground = ground_plan
	layout = plan.layout
	_patch.seed = 77
	_patch.frequency = 1.0 / 26.0
	_plan_fringe()
	Variants.ids()                   # jetzt laden, items() läuft in einem anderen Thread


static func cell_of(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / CELL), floori(z / CELL))


## Alles, was in einem Feld wächst. Liest nur, darf also auch in einem anderen Thread laufen.
func items(cell: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(cell)
	for _i in TRIES:
		var x := (cell.x + rng.randf()) * CELL
		var z := (cell.y + rng.randf()) * CELL
		var kind := _choose(x, z, rng.randf())
		if kind == &"" or not is_clear(x, z):
			continue
		# Höhe einmal je Gruppe, daneben reicht das Gefälle
		var h := layout.height(x, z)
		var slope := Vector2(layout.height(x + 1.0, z) - h, layout.height(x, z + 1.0) - h)
		# An Stützmauern und Felskanten wächst nichts: Dort springt die Höhe innerhalb der Gruppe
		if absf(h - layout.height(x - 1.0, z) - slope.x) > BUMP or absf(h - layout.height(x, z - 1.0) - slope.y) > BUMP or slope.length() > STEEP:
			continue
		for i in rng.randi_range(1, GROUP[kind]):
			var off := Vector2.ZERO if i == 0 else Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.25, SPREAD)
			var tone := rng.randf()
			var turn := rng.randf() * TAU
			var size := rng.randf_range(0.65, 1.15)
			var at := Vector2(x, z) + off
			if _is_paved(at) or _is_built(at):
				continue
			out.append({"piece": kind, "pos": Vector3(x + off.x, h + off.dot(slope), z + off.y), "yaw": turn,
				"scale": size, "color": _color(kind, x, z, tone)})
	for p: Vector2 in _fringe.get(cell, []):
		if nature.is_covered(p):
			continue
		out.append({"piece": &"grass_tuft", "pos": Vector3(p.x, layout.height(p.x, p.y) - 0.01, p.y), "yaw": rng.randf() * TAU,
			"scale": rng.randf_range(FRINGE_SCALE.x, FRINGE_SCALE.y), "color": _color(&"grass_tuft", p.x, p.y, rng.randf())})
	# Jedes Feld für sich, damit die Reihenfolge der Felder nichts ändert
	var variants := Variants.new(77)
	for it in out:
		variants.dress(it, it.piece, &"wueste" if layout.desert_weight(it.pos.x, it.pos.z) > 0.4 else &"land")
	return out


## Büschel entlang aller Kanten zwischen Belag und Wiese, mal dicht, mal keine.
func _plan_fringe() -> void:
	var net := layout.roads
	var rng := RandomNumberGenerator.new()
	rng.seed = GroundPlan.SEED
	for ri in net.roads.size():
		BuildPulse.beat()
		var out := StreetPlan.WALK + 0.03 if net.roads[ri].kind == RoadNetwork.TOWN else 1.0
		for side: float in [-1.0, 1.0]:
			var s := rng.randf() * FRINGE_STEP
			while s < float(net.roads[ri].length):
				if ground.ways.to_structure(ri, s) < 0.5:
					s += FRINGE_STEP
					continue
				_add_fringe(net.point_at(ri, s) + ground.ways.left(ri, s) * side * (ground.ways.road_half(ri, s, side) + out + rng.randf_range(0.0, 0.12)), rng)
				s += rng.randf_range(0.5, 1.5) * FRINGE_STEP
	for w in ground.ways.ways:
		if w.kind == WayPlan.Kind.YARD:
			continue
		for side: float in [-1.0, 1.0]:
			var t := StreetPlan.WALK + rng.randf() * FRINGE_STEP
			while t < float(w.length) - 0.9:
				_add_fringe(ground.ways.point(w, t, side * (WayPlan.half_at(w, t) + rng.randf_range(0.02, 0.12))), rng)
				t += rng.randf_range(0.5, 1.5) * FRINGE_STEP


## Fahrbahn, Gehweg, Bankett, Auffahrt oder Weg?
func _is_paved(p: Vector2) -> bool:
	if not ground.ways.at(p).is_empty() or ground.in_yard(p) or layout.roads.on_patch(p, StreetPlan.WALK):
		return true
	var road := layout.roads.nearest(p.x, p.y)
	if int(road.road) < 0:
		return false
	var r: Dictionary = layout.roads.roads[road.road]
	var side := signf(ground.ways.left(road.road, road.s).dot(p - layout.roads.point_at(road.road, road.s)))
	return float(road.dist) < ground.ways.road_half(road.road, road.s, side) + (StreetPlan.WALK if r.kind == RoadNetwork.TOWN else 0.9)


## Haus, Mauer, Beet oder Hecke? Ein Büschel am Rand einer Gruppe kann noch hineinreichen.
func _is_built(p: Vector2) -> bool:
	return nature.is_covered(p, 0.05) or GroundPlan.GARAGE.grow(0.1).has_point(p) or GroundPlan.HOME.grow(0.1).has_point(p) \
		or NaturePlan.at_wall(p, 0.4) or (nature.near_lot(p.x, p.y, 0.1) and not TownPlan.RESERVED[0].has_point(p))


func _add_fringe(p: Vector2, rng: RandomNumberGenerator) -> void:
	var thick := _patch.get_noise_2d(p.x * 3.1, p.y * 3.1 + 90.0)
	if rng.randf() > 0.42 + thick or layout.desert_weight(p.x, p.y) > 0.4 or _is_paved(p) or nature.near_lot(p.x, p.y, 0.1):
		return
	var cell := cell_of(p.x, p.y)
	if not _fringe.has(cell):
		_fringe[cell] = []
	_fringe[cell].append(p)


## Nur Rauschwerte, damit die teuren Abfragen (Straße, Höhe) selten bleiben.
func _choose(x: float, z: float, roll: float) -> StringName:
	if NaturePlan.edge_of(Vector2(x, z)) < 4.0:
		return &""
	var desert := layout.desert_weight(x, z)
	if desert > 0.4:
		return &"grass_tuft" if roll < 0.12 else &""
	var patch := _patch.get_noise_2d(x, z)
	if patch > 0.22:
		return &"flower" if roll < 0.6 else &"grass_tuft"
	if roll > 0.96 and nature.forest_at(x, z) > 0.4:
		return &"mushroom"
	return &"grass_tuft" if roll < 0.5 - patch else &""


func _color(kind: StringName, x: float, z: float, tone: float) -> Color:
	var list := GRASS
	match kind:
		&"flower":
			# Eine Farbe je Wiese, dazwischen einzelne andere
			var main := absi(roundi(_patch.get_noise_2d(x * 0.12 + 300.0, z * 0.12) * 14.0))
			return PETALS[(main if tone < 0.8 else int(tone * 50.0)) % PETALS.size()]
		&"mushroom":
			list = CAPS
		_:
			if layout.desert_weight(x, z) > 0.4:
				list = STRAW
	return list[int(tone * list.size()) % list.size()]


## Frei von Gebäuden, Pflaster, Straßen und Wasser?
func is_clear(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	if GroundPlan.GARAGE.grow(0.1).has_point(p) or GroundPlan.HOME.grow(0.2).has_point(p) or not ground.ways.at(p, 0.15).is_empty():
		return false
	if nature.near_lot(x, z, LOT_CLEAR) and not TownPlan.RESERVED[0].has_point(p):
		return false
	var road := layout.roads.nearest(x, z)
	if road.road >= 0:
		var r: Dictionary = layout.roads.roads[road.road]
		if float(road.dist) < layout.roads.half_at(road.road, road.s) + (TOWN_CLEAR if r.kind == RoadNetwork.TOWN else ROAD_CLEAR):
			return false
	if layout.roads.on_patch(p, ROAD_CLEAR):
		return false
	var h := layout.height(x, z)
	return h > ValleyLayout.WATER_LEVEL + 0.35 and h < ValleyLayout.BORDER_HEIGHT * 0.5
