class_name MeadowPlan
extends RefCounted
## Kleines am Boden für Valley County: Gras, Blumen und Pilze, je Feld (CELL × CELL Meter)
## ausgerechnet. Jedes Feld hat seinen eigenen Zufalls-Seed aus seiner Lage: Host und Gast sehen
## dasselbe, egal woher sie kommen, und Meadow muss nur die Felder rund um die Kamera füllen.
##
## Eintrag wie im NaturePlan: {"piece", "pos", "yaw", "scale", "color"}

const CELL := 32.0
const TRIES := 60                ## Büschelgruppen je Feld, die einen Platz suchen
const GROUP := {&"grass_tuft": 4, &"flower": 5, &"mushroom": 2}   ## höchstens so viele je Gruppe
const SPREAD := 1.1              ## Radius einer Gruppe
const LOT_CLEAR := 0.3           ## Abstand von Hauswänden
const ROAD_CLEAR := 0.5          ## Abstand vom Fahrbahnrand der Landstraßen
const TOWN_CLEAR := 2.0          ## im Ort: Bordstein und Gehweg freihalten

const GRASS: Array[Color] = [Color("72bd6c"), Color("86c968"), Color("62b071")]
const STRAW: Array[Color] = [Color("e0cd86"), Color("d2bd78")]
## Je Blumenwiese eine Hauptfarbe
const PETALS: Array[Color] = [Color("fbf8f2"), Color("ffb7c3"), Color("cdb8f2"), Color("ffe08a"), Color("a9cff2")]
const CAPS: Array[Color] = [Color("f2a08e"), Color("e6b98a")]

## Was in reservierten Flächen wirklich zugestellt ist; dazwischen liegt Rasen
const PAVED: Array[Rect2] = [
	Rect2(-3.8, -4.4, 7.6, 8.8),       # Garage
	Rect2(-2.5, 4.0, 5.0, 12.0),       # Einfahrt
	Rect2(-12.9, -5.8, 9.4, 10.4),     # Wohnhaus daneben
]

var nature: NaturePlan
var layout: ValleyLayout
var _patch := FastNoiseLite.new()


func _init(plan: NaturePlan) -> void:
	nature = plan
	layout = plan.layout
	_patch.seed = 77
	_patch.frequency = 1.0 / 26.0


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
		for i in rng.randi_range(1, GROUP[kind]):
			var off := Vector2.ZERO if i == 0 else Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.25, SPREAD)
			var tone := rng.randf()
			out.append({"piece": kind, "pos": Vector3(x + off.x, h + off.dot(slope), z + off.y), "yaw": rng.randf() * TAU,
				"scale": rng.randf_range(0.65, 1.15), "color": _color(kind, x, z, tone)})
	return out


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
	for r in PAVED:
		if r.has_point(p):
			return false
	if nature.near_lot(x, z, LOT_CLEAR) and not TownPlan.RESERVED[0].has_point(p):
		return false
	var road := layout.roads.nearest(x, z)
	if road.road >= 0:
		var r: Dictionary = layout.roads.roads[road.road]
		if float(road.dist) < float(r.half) + (TOWN_CLEAR if r.kind == RoadNetwork.TOWN else ROAD_CLEAR):
			return false
	var h := layout.height(x, z)
	return h > ValleyLayout.WATER_LEVEL + 0.35 and h < ValleyLayout.BORDER_HEIGHT * 0.5
