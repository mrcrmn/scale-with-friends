class_name GardenPlan
extends RefCounted
## Wer wohnt wo, und was steht dort im Garten? Ohne Nodes und reproduzierbar: Jedes Haus der Karte
## (TownPlan.lots) bekommt aus seinem Seed einen Bewohnertyp, Nachbarn nie denselben, dazu eine
## Szene aus Gartenstücken. HomesDecor zeichnet sie.
##
## Plätze werden je Haus gerechnet: x läuft an der Vorderseite entlang (von der Straße aus gesehen
## nach rechts), „out“ ist der Abstand vor der Vorderwand, negativ neben und hinter dem Haus. Die
## Lücke rechts gehört zum Haus. Passt ein Stück am Wunschplatz nicht (Straße, Wasser, Gefälle,
## Baum, anderes Stück), sucht _put() in der Nähe weiter; findet es nichts, fehlt das Stück.
##
## Frei bleiben: der Weg zur Haustür, der Streifen zur Straße (Gehweg, Bäume, Zaun oder Hecke,
## Briefkasten) und die Giebelwände vorn (Mülltonnen).
##
## Garten: {"lot", "type", "pieces", "lights" (Vector3), "mower" ({} oder {"path", "dock", "yaw", "color"})}
## Stück: {"model", "xf", "color"}, dazu "look" und "look_file", wenn Variants dafür eine andere Ausführung
## ausgesucht hat (Zwerg mit Angel, Beet mit Lavendel); Platz und Kollision bleiben die von „model“

const FILE := "homes_decor.glb"
const SEED := 42                 ## für die Ausführungen; alles andere würfelt der Seed des Hauses
const TYPES: Array[StringName] = [&"family", &"gardener", &"griller", &"tinkerer", &"techie", &"quiet"]
const NEAR := 20.0               ## so nahe Häuser (Mitte zu Mitte) sind Nachbarn
const ROAD_GAP := 3.42           ## Abstand zum Fahrbahnrand: davor stehen Zaun oder Hecke (0,6 m breit)
const SIDEWALK := 1.75           ## bis hier reicht der Gehweg
const SLOPE := 0.12              ## so viel darf der Boden unter einem Stück steigen
const FLAT := {&"chalk": 0.04, &"pond": 0.03, &"step_stones": 0.05, &"loop": 0.3}
const SMOOTH := [&"concrete", &"slabs", &"pavers", &"asphalt_new", &"asphalt_old", &"asphalt_patched"]   ## Beläge, auf denen Kreide hält
const CELL := 8.0
const MOWER_START := 8.0         ## Arbeitszeit des Mähroboters (Uhr)
const MOWER_END := 20.0
const MOWER_SPEED := 0.32        ## m/s bei 20 Echtzeit-Minuten je Spieltag

## Grundfläche der Modelle (x, z, Breite, Tiefe) in ihren eigenen Koordinaten, Vorderseite -Z
const SIZE := {
	&"ball": Rect2(-0.13, -0.13, 0.26, 0.26), &"bird_house": Rect2(-0.2, -0.22, 0.4, 0.4),
	&"chalk": Rect2(-1.24, -2.1, 2.36, 4.16), &"clothesline": Rect2(-1.76, -0.46, 3.52, 0.92),
	&"cooler": Rect2(-0.35, -0.2, 0.7, 0.55), &"deck_chair": Rect2(-0.32, -0.49, 0.64, 1.03),
	&"doghouse": Rect2(-0.48, -0.85, 1.03, 1.37),
	&"flamingo": Rect2(-0.14, -0.29, 0.28, 0.55), &"flower_bed": Rect2(-1.21, -0.41, 2.4, 0.71),
	&"gnome": Rect2(-0.17, -0.14, 0.34, 0.28), &"gnome_coder": Rect2(-0.17, -0.25, 0.34, 0.44),
	&"greenhouse": Rect2(-1.0, -1.4, 2.0, 2.78), &"grill": Rect2(-0.62, -0.32, 1.27, 0.65),
	&"hoop": Rect2(-0.55, -0.65, 1.1, 1.27), &"localhost_hut": Rect2(-1.11, -0.79, 1.73, 1.61),
	&"log_pile": Rect2(-0.94, -0.8, 1.88, 1.49), &"moped": Rect2(-0.5, -0.64, 1.22, 1.57),
	&"mower_dock": Rect2(-0.38, -0.47, 0.76, 0.94), &"no_hum_sign": Rect2(-0.41, -0.05, 0.82, 0.12),
	&"paddling_pool": Rect2(-0.94, -0.94, 2.16, 1.88), &"pavilion": Rect2(-1.52, -1.52, 3.04, 3.04),
	&"picnic_table": Rect2(-0.91, -0.76, 1.82, 1.52), &"pond": Rect2(-1.56, -0.98, 3.07, 1.88),
	&"porch_swing": Rect2(-1.07, -0.63, 2.14, 1.28), &"pumpkins": Rect2(-0.81, -0.42, 1.6, 0.97),
	&"rocket": Rect2(-0.79, -0.68, 1.54, 1.17), &"sandbox": Rect2(-0.87, -0.77, 1.74, 1.54),
	&"sat_dish": Rect2(-0.58, -0.57, 1.16, 0.99), &"slide": Rect2(-0.41, -1.33, 0.82, 2.72),
	&"solar_rack": Rect2(-1.09, -0.64, 2.18, 1.31), &"stake_sign": Rect2(-0.4, -0.05, 0.8, 0.1),
	&"step_stones": Rect2(-0.3, -0.94, 0.62, 1.87), &"stone_lantern": Rect2(-0.29, -0.29, 0.58, 0.58),
	&"string_lights": Rect2(-2.46, -0.2, 4.92, 0.4), &"sunflowers": Rect2(-0.54, -0.28, 1.16, 0.55),
	&"tomatoes": Rect2(-0.86, -0.26, 1.72, 0.52), &"trampoline": Rect2(-1.5, -1.84, 3.0, 3.37),
	&"treehouse": Rect2(-1.5, -1.26, 3.0, 2.3), &"trestle_bench": Rect2(-0.86, -0.41, 1.72, 0.76),
	&"tricycle": Rect2(-0.3, -0.45, 0.6, 0.83), &"tyre_swing": Rect2(-1.1, -0.55, 2.3, 1.1),
	&"veg_bed": Rect2(-1.0, -0.48, 2.0, 0.96), &"watering_can": Rect2(-0.13, -0.41, 0.26, 0.67),
	&"weather_station": Rect2(-0.53, -0.54, 1.01, 0.83), &"wheelbarrow": Rect2(-0.33, -0.8, 0.68, 1.65),
	&"wind_chime": Rect2(-0.09, -0.1, 0.46, 0.2),
}

## Höher als die Fensterbank im Erdgeschoss
const TALL: Array[StringName] = [&"flamingo", &"sunflowers", &"stone_lantern", &"wind_chime", &"bird_house", &"weather_station"]
const BOX := Vector2(0.95, 0.75)          ## so nah vor einem Blumenkasten (längs, quer) stören sie

## Darunter wächst der Rasen weiter; unter allem anderen nicht (NaturePlan.cover)
const OPEN_BELOW: Array[StringName] = [&"trampoline", &"clothesline", &"string_lights", &"step_stones", &"picnic_table", &"pavilion",
	&"hoop", &"tyre_swing", &"treehouse", &"slide", &"porch_swing", &"chalk", &"stake_sign", &"no_hum_sign", &"bird_house", &"wind_chime"]

## Kleine Figuren und Geräte etwas größer als in echt, damit man sie von der Straße aus erkennt
const SCALE := {&"gnome": 1.35, &"gnome_coder": 1.35, &"flamingo": 1.25, &"watering_can": 1.25, &"ball": 1.2, &"tricycle": 1.2,
	&"cooler": 1.15, &"sunflowers": 1.1, &"flower_bed": 1.1, &"stone_lantern": 1.15, &"grill": 1.15, &"pumpkins": 1.2, &"moped": 1.1,
	&"deck_chair": 1.12, &"no_hum_sign": 1.15, &"doghouse": 1.15}

const PLAY: Array[Color] = [Color("e8604c"), Color("3f8fd0"), Color("e9ae35"), Color("4fa35a"), Color("8f78c2")]
const FABRIC: Array[Color] = [Color("d95b4e"), Color("4b8fc4"), Color("3f9a82"), Color("e09a3a"), Color("8a7cb6")]
const FLOWERS: Array[Color] = [Color("e5527a"), Color("8a5cc2"), Color("ef7d4b"), Color("d94f4f"), Color("5f7fd6")]
const GEAR: Array[Color] = [Color("4f9a63"), Color("cf7752"), Color("4a83b8"), Color("c9a23a")]
## Welche Farbreihe ein Modell nimmt; alles andere hat feste Farben
const COLORED := {
	&"trampoline": PLAY, &"slide": PLAY, &"paddling_pool": PLAY, &"tricycle": PLAY, &"ball": PLAY, &"sandbox": PLAY,
	&"grill": FABRIC, &"deck_chair": FABRIC, &"pavilion": FABRIC, &"picnic_table": FABRIC, &"cooler": FABRIC,
	&"string_lights": FABRIC, &"porch_swing": FABRIC, &"clothesline": FABRIC, &"doghouse": FABRIC, &"wind_chime": FABRIC,
	&"flower_bed": FLOWERS, &"flower_box": FLOWERS, &"gnome": FABRIC, &"gnome_coder": FABRIC, &"bird_house": FABRIC,
	&"wheelbarrow": GEAR, &"watering_can": GEAR, &"moped": PLAY, &"trestle_bench": GEAR, &"rocket": PLAY,
	&"sat_dish": GEAR, &"weather_station": GEAR, &"mower_dock": GEAR, &"localhost_hut": GEAR, &"treehouse": FABRIC,
}
## Wandteile mit Fensterbank, unter die ein Blumenkasten passt
const SILLS: Array[StringName] = [&"wall_window", &"wall_shutter", &"wall_double"]

var town: TownPlan
var spots: DecorSpots
var gardens: Array[Dictionary] = []
var _blocked: Array[Rect2] = []  ## Flächen, die der Karte gehören (Garage, Händler, Park …)
var _areas := {}                 ## Zelle → Array[{"c", "h", "u", "owner", "ground"}]
var _circles: Array[Vector3] = []        ## belegte Plätze für publish()
var _covers: Array[Dictionary] = []      ## Flächen ohne Gras, auch für publish()
var _look := 0                   ## Nummer der laufenden Abfrage, damit _around() nichts doppelt liefert
var _rng := RandomNumberGenerator.new()


func _init(free_spots: DecorSpots) -> void:
	spots = free_spots
	town = free_spots.town
	WorldBake.plan("gardens", self, [&"gardens", &"_circles", &"_covers"], _place_all, spots)


func _place_all() -> void:
	_blocked = blocked_areas()
	var houses := town.of_kind(&"house")
	var types := assign(houses)
	for lot in town.lots:
		BuildPulse.beat()
		_block_lot(lot, -1)
	for i in houses.size():
		_block_lot(houses[i], i)
	for w in spots.ways.ways:
		_block_way(w)
	for i in houses.size():
		gardens.append(_garden(i, houses[i], types[i]))
	var variants := Variants.new(SEED)
	for g in gardens:
		for piece: Dictionary in g.pieces:
			variants.disguise(piece, "color", g.lot.zone)


## Flächen der Karte, auf denen nichts steht. Offene Plätze, Park und Grundstücke kennt nur eine
## neuere Karte; gibt es sie, zählen sie mit.
static func blocked_areas() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var map := (TownPlan as GDScript).get_script_constant_map()
	for key: String in ["RESERVED", "OPEN", "PARK", "PLOTS"]:
		var value: Variant = map.get(key)
		for entry: Variant in value if value is Array else [value]:
			if entry is Rect2:
				out.append(entry)
			elif entry is Dictionary and entry.has("center") and entry.has("size"):
				out.append(Rect2(Vector2(entry.center) - Vector2(entry.size) * 0.5, entry.size))
	return out


## Bewohnertyp je Haus: nie derselbe wie nebenan, in der Umgebung gemischt, insgesamt gleich oft.
static func assign(houses: Array[Dictionary]) -> Array[StringName]:
	var out: Array[StringName] = []
	var count := {}
	for i in houses.size():
		var rng := RandomNumberGenerator.new()
		rng.seed = int(houses[i].seed)
		var best := TYPES[0]
		var best_cost := INF
		for type in TYPES:
			var cost := float(count.get(type, 0)) * 7.0 + rng.randf() * 10.0
			for k in i:
				if out[k] == type:
					var d := Vector2(houses[k].pos).distance_to(houses[i].pos)
					cost += 10000.0 / maxf(d, 1.0) if d < NEAR else maxf(0.0, 60.0 - d)
			if cost < best_cost:
				best = type
				best_cost = cost
		out.append(best)
		count[best] = int(count.get(best, 0)) + 1
	return out


## x der Haustür: Scenery setzt sie ins Modul n / 2.
static func door_x(lot: Dictionary) -> float:
	var n := int(lot.size.x / TownPlan.MODULE)
	return -float(lot.size.x) * 0.5 + TownPlan.MODULE * (n / 2 + 0.5)


## Punkt auf der Karte zu x und out eines Hauses.
static func at(lot: Dictionary, x: float, out: float) -> Vector2:
	var yaw := float(lot.yaw)
	return Vector2(lot.pos) + Vector2(cos(yaw), -sin(yaw)) * x + TownPlan.front(lot) * (float(lot.size.y) * 0.5 + out)


# --- Ein Garten -------------------------------------------------------------------------------

func _garden(index: int, lot: Dictionary, type: StringName) -> Dictionary:
	BuildPulse.beat()
	_rng.seed = int(lot.seed) ^ 0x6a7d
	var g := {"lot": lot, "type": type, "index": index, "pieces": [] as Array[Dictionary], "lights": [] as Array[Vector3], "mower": {},
		"hw": float(lot.size.x) * 0.5, "depth": float(lot.size.y), "door": door_x(lot), "side": 0.0,
		"colors": {}, "flat": town.layout.flat(lot.zone), "road_gap": _road_gap(lot)}
	g.side = _side_width(g)
	for row: Array in [PLAY, FABRIC, FLOWERS, GEAR]:
		g.colors[row] = [row[_rng.randi() % row.size()], row[_rng.randi() % row.size()]]
	_at_the_door(g)
	match type:
		&"family": _family(g)
		&"gardener": _gardener(g)
		&"griller": _griller(g)
		&"tinkerer": _tinkerer(g)
		&"techie": _techie(g)
		&"quiet": _quiet(g)
	if g.road_gap < ROAD_GAP:
		_narrow(g)
	_extras(g)
	_clear_boxes(g)
	return g


## Wie weit Stücke vom Fahrbahnrand wegbleiben: vor Häusern mit Vorgarten bis hinter den Zaun, in
## engen Gassen nur bis zum Gehweg.
func _road_gap(lot: Dictionary) -> float:
	var p := at(lot, 0.0, TownPlan.SETBACK - 2.0)
	return SIDEWALK if town.layout.roads.on_road(p.x, p.y, 0.5) else ROAD_GAP


## Fußmatte und Blumenkästen unter den Fenstern der Vorderseite.
func _at_the_door(g: Dictionary) -> void:
	var lot: Dictionary = g.lot
	var mats: Array[StringName] = [&"doormat_home", &"doormat_hi", &"doormat_no"]
	var mat := &"doormat_no" if g.type == &"quiet" else &"doormat_home" if g.type == &"techie" else mats[_rng.randi() % 3]
	_add(g, mat, g.door, 0.42, 0.0, Color.WHITE)
	var chance: float = {&"gardener": 1.0, &"quiet": 0.85, &"family": 0.45, &"griller": 0.3}.get(g.type, 0.0)
	if _rng.randf() > chance:
		return
	var n := int(lot.size.x / TownPlan.MODULE)
	var walls: Dictionary = (StoryPlan.of(town).facades[lot.id] as FacadePlan).walls
	for f in int(lot.floors) if g.type == &"gardener" else 1:
		for i in n:
			if walls[Vector3i(0, f, i)] in SILLS:
				var p := _add(g, &"flower_box", -g.hw + TownPlan.MODULE * (i + 0.5), 0.02, 0.0, _color(g, &"flower_box"))
				p.xf.origin.y = float(lot.height) + f * 3.0 + 0.88


## Unter einem Blumenkasten im Erdgeschoss steht nichts Hohes: Sonst steckte der Flamingo mit dem
## Schnabel in den Geranien. Der Kasten weicht, das Stück bleibt.
func _clear_boxes(g: Dictionary) -> void:
	var tall: Array[Vector3] = []
	for p: Dictionary in g.pieces:
		if TALL.has(p.model):
			tall.append(p.xf.origin)
	var left: Array[Dictionary] = []
	left.assign((g.pieces as Array[Dictionary]).filter(func(p: Dictionary) -> bool:
		if p.model != &"flower_box" or p.xf.origin.y > float(g.lot.height) + 2.0:
			return true
		var inv: Transform3D = p.xf.affine_inverse()
		return not tall.any(func(at: Vector3) -> bool:
			var q := inv * at
			return absf(q.x) < BOX.x and absf(q.z) < BOX.y)))
	g.pieces = left


func _family(g: Dictionary) -> void:
	var pool := _rng.randf() < 0.5
	if _drive(g):
		var x: float = g.drive
		_put(g, &"hoop", x, g.drive_end - 0.8, 0.0)
		if g.smooth:
			_on_drive(g, &"chalk", x, g.drive_top - 2.7, PI)
		_on_drive(g, &"ball", x + 0.7, g.drive_end + 1.2, 0.0)
		_on_drive(g, &"tricycle", x - 0.55, g.drive_top - 5.4, 0.7)
		_put(g, &"trampoline", x + 0.2, g.drive_end - 3.6, 0.0)
	else:
		if not _put(g, &"trampoline", g.hw + 1.6 + 1.6, -0.6, 0.0):
			_put(g, &"trampoline", g.hw - 1.5, -g.depth - 2.6, 0.0)
		_put(g, &"tricycle", _front(g, 0) + 1.6, 1.0, 0.8)
		_put(g, &"ball", _front(g, 1), 2.3, 0.0)
	_put(g, &"paddling_pool" if pool else &"sandbox", _front(g, 0), 1.6, 0.0 if pool else 0.12)
	_put(g, &"slide", _front(g, 1), 1.45, PI * 0.5 if _rng.randf() < 0.5 else -PI * 0.5)
	_put(g, &"sandbox" if pool else &"paddling_pool", g.hw + 2.8, -7.4, 0.2)


func _gardener(g: Dictionary) -> void:
	_put(g, &"flower_bed", _front(g, 0) + 0.3, 0.39, 0.0)
	_put(g, &"flower_bed", _front(g, 1), 0.39, 0.0, 1)
	_put(g, &"gnome", _front(g, 0) + 0.7, 1.9, -0.25)
	_put(g, &"gnome", _front(g, 0) + 1.3, 1.6, 0.2, 1)
	_put(g, &"wheelbarrow", _front(g, 1) + 0.2, 1.75, 0.9 if _rng.randf() < 0.5 else -0.9)
	_put(g, &"sunflowers", (g.hw - 0.75) * _side_of(g, 0), 0.6, 0.0)
	var x: float = g.hw + 1.65 + 1.05
	if _rng.randf() < 0.5:                                  # Beete quer, dahinter das Gewächshaus
		_put(g, &"veg_bed", x, 1.4, 0.0)
		_put(g, &"tomatoes", x, 0.1, 0.0)
		_put(g, &"pumpkins", x, -1.3, 0.0)
		_put(g, &"veg_bed", x, -2.8, 0.0)
		_greenhouse(g, x, -5.4)
	else:                                                   # Gewächshaus vorn, Beete längs daneben und dahinter
		_greenhouse(g, x, 0.4)
		_put(g, &"veg_bed", x + 2.3, 0.6, PI * 0.5)
		_put(g, &"pumpkins", x, -2.4, 0.0)
		_put(g, &"veg_bed", x, -4.0, 0.0)
		_put(g, &"tomatoes", x, -5.4, 0.0)
	_put(g, &"watering_can", x + 1.5, 0.4, 0.6)
	_put(g, &"bird_house", x + 2.0, 1.8, 0.3)


func _greenhouse(g: Dictionary, x: float, out: float) -> void:
	if not _put(g, &"greenhouse", x, out, 0.0):
		_put(g, &"greenhouse", g.hw - 1.0, -g.depth - 2.2, 0.0)


func _griller(g: Dictionary) -> void:
	var x: float = g.hw + 1.65 + 1.55
	var out := -2.6 if _rng.randf() < 0.6 else -3.6
	if _put(g, &"pavilion", x, out, 0.0):
		var top: Transform3D = g.pieces[-1].xf
		_inside(g, &"picnic_table", top, Vector3(0, 0, 0.1), PI * 0.5 if _rng.randf() < 0.4 else 0.0)
		_put(g, &"grill", x - 0.7, out + 2.6, 0.25)
		_put(g, &"cooler", x + 1.1, out + 2.4, -0.3)
		_lights(g, x, out + 1.9)
	else:
		_put(g, &"grill", _front(g, 1), 1.6, 0.2)
		_put(g, &"picnic_table", g.hw - 1.0, -g.depth - 2.4, 0.0)
	_lights(g, g.door, 2.35)
	var f := _front(g, 0)
	var way := 1.0 if f < g.door else -1.0
	if _rng.randf() < 0.5:
		_put(g, &"deck_chair", f - 0.55, 1.4, 0.18)
		_put(g, &"deck_chair", f + 0.55, 1.4, -0.18, 1)
		_put(g, &"flamingo", f + 1.5 * way, 1.9, 0.5)
	else:
		_put(g, &"deck_chair", f - way, 1.3, 0.35 * way)
		_put(g, &"cooler", f - way * 0.2, 1.2, 0.0, 1)
		_put(g, &"paddling_pool", f + way * 1.1, 1.6, 0.0)
	for k in _rng.randi_range(2, 5):                         # ein Schwarm Flamingos
		_put(g, &"flamingo", _front(g, 1) + _rng.randf_range(-1.2, 1.2), _rng.randf_range(0.9, 2.3), _rng.randf_range(-1.2, 1.2))


func _tinkerer(g: Dictionary) -> void:
	var launch := _rng.randf() < 0.5                         # Startplatz im Vorgarten oder hinter der Einfahrt
	if launch:
		_put(g, &"rocket", _front(g, 0), 1.65, 0.1)
	if _drive(g):
		var x: float = g.drive
		_on_drive(g, &"moped", x + 0.1, g.drive_top - 3.2, -0.5)
		_on_drive(g, &"trestle_bench", x, g.drive_end + 0.6, 0.0)
		_put(g, &"rocket" if not launch else &"log_pile", x + 0.2, g.drive_end - 1.4, 0.12)
		_put(g, &"log_pile" if not launch else &"doghouse", _front(g, 0) + (0.0 if not launch else 2.0), 1.45, 0.0)
	else:
		var x: float = g.hw + 1.65 + 0.95
		_put(g, &"moped", _front(g, 1 if launch else 0), 1.7, 0.9)
		_put(g, &"trestle_bench", x, 1.2, 0.0)
		_put(g, &"log_pile", x, -1.2, 0.0)
		if not launch:
			_put(g, &"rocket", x, -3.2, 0.12)
	_put(g, &"gnome", _front(g, 1) + 0.6, 2.0, 0.4)
	_put(g, &"doghouse" if _rng.randf() < 0.5 else &"wheelbarrow", _front(g, 1) - 0.4, 1.3, 0.3)


func _techie(g: Dictionary) -> void:
	# Der Mähroboter fährt um das Solargestell; dahinter seine Ladestation. Auf einer Seite des Hauses
	# liegt oft die Auffahrt, dann die andere oder hinter dem Haus
	var looped := _mower(g, g.hw + 3.85, 0.2, Vector2(1.75, 1.5), &"solar_rack") or _mower(g, -g.hw - 3.85, 0.2, Vector2(1.75, 1.5), &"solar_rack") \
		or _mower(g, 0.0, -g.depth - 3.4, Vector2(1.9, 1.3), &"solar_rack")
	if not looped and not _put(g, &"solar_rack", g.hw + 1.65 + 1.1, 0.8, 0.0):
		_put(g, &"solar_rack", g.hw - 1.2, -g.depth - 1.6, 0.0)
	if not looped:
		_mower(g, _front(g, 0), 1.72, Vector2(1.55, 0.62), &"gnome_coder")
	var f := _front(g, 0)
	var way := 1.0 if f < g.door else -1.0
	var x: float = g.hw + 1.7
	if _rng.randf() < 0.5:
		_put(g, &"localhost_hut", f - 0.6 * way, 1.05, 0.0)
		_put(g, &"weather_station", _front(g, 1) + 0.3, 1.5, 0.0)
		_put(g, &"sat_dish", x + 0.8, -4.2, 0.3)
		_put(g, &"sat_dish", x + 2.4, -4.8, -0.25)
	else:
		_put(g, &"sat_dish", f - 0.9 * way, 1.4, 0.3)
		_put(g, &"weather_station", f + 0.7 * way, 1.6, 0.0)
		_put(g, &"localhost_hut", _front(g, 1), 1.05, 0.0)
		_put(g, &"solar_rack", x + 1.6, -4.4, 0.0)
	_put(g, &"gnome_coder", f + 1.3 * way, 2.0, 0.3)
	_put(g, &"sat_dish", x + 0.9, -7.2, 0.3)


func _quiet(g: Dictionary) -> void:
	var f := _front(g, 0)
	var way := 1.0 if f < g.door else -1.0
	_put(g, &"no_hum_sign", f + 0.9 * way, 2.45, 0.0)
	_put(g, &"flower_bed", f, 0.39, 0.0)
	_put(g, &"flower_bed", _front(g, 1), 0.39, 0.0, 1)
	_put(g, &"wind_chime", _front(g, 1) + 0.9, 1.6, 0.0)
	_put(g, &"stone_lantern", _front(g, 1) - 0.7, 1.9, 0.2)
	var x: float = g.hw + 1.65 + 1.6
	if _put(g, &"pond", x, 0.9 if _rng.randf() < 0.5 else -0.4, 0.0):
		var back := -2.9
		_put(g, &"porch_swing", x, back, 0.0)
		_put(g, &"stone_lantern", x + 1.9, back + 1.2, 0.0)
		_put(g, &"step_stones", x - 1.9, -1.2, 0.15)
	else:
		_put(g, &"porch_swing", _front(g, 0), 1.6, 0.0)
		_put(g, &"pond", g.hw - 1.6, -g.depth - 2.4, 0.0)
	_put(g, &"sunflowers", (g.hw - 0.75) * _side_of(g, 0), 0.6, 0.0)
	_put(g, &"bird_house", x + 1.2, -5.2, 0.4)


## Enge Gasse ohne Vorgarten: Was der Bewohner mag, steht aufgereiht an der Hauswand.
func _narrow(g: Dictionary) -> void:
	var row: Array = {
		&"family": [[&"tricycle", PI * 0.5], [&"ball", 0.0], [&"gnome", 0.2]],
		&"gardener": [[&"wheelbarrow", PI * 0.5], [&"watering_can", PI * 0.4], [&"gnome", -0.2]],
		&"griller": [[&"flamingo", 0.3], [&"flamingo", -0.4], [&"cooler", 0.0], [&"flamingo", 0.1]],
		&"tinkerer": [[&"wheelbarrow", -PI * 0.5], [&"gnome", 0.3], [&"cooler", 0.0]],
		&"techie": [[&"gnome_coder", 0.2], [&"cooler", 0.0]],
		&"quiet": [[&"stone_lantern", 0.0], [&"stone_lantern", 0.0], [&"gnome", -0.3]],
	}[g.type]
	for k in row.size():
		var x := _front(g, k % 2) + (0.9 if k >= 2 else 0.0)
		_put(g, row[k][0], x, 0.42, row[k][1])


## Was es bei jedem geben kann, und selten etwas Besonderes.
func _extras(g: Dictionary) -> void:
	if int(g.lot.seed) % 5 == 0:
		var tree := &"treehouse" if g.type in [&"family", &"tinkerer", &"gardener"] else &"tyre_swing"
		if not _put(g, tree, g.hw + 1.65 + 1.7, -6.4, 0.0):
			_put(g, tree, g.hw - 2.0, -g.depth - 3.0, 0.0)
	if _rng.randf() < 0.45 and g.type != &"techie":
		if not _put(g, &"clothesline", g.hw + 1.65 + 1.8, -7.0, 0.0):
			_put(g, &"clothesline", g.hw - 2.4, -g.depth - 1.9, 0.0)
	if _rng.randf() < 0.3 and g.type in [&"family", &"griller", &"gardener"]:
		_put(g, &"doghouse", _front(g, 1), 1.3, 0.35)
	if _rng.randf() < 0.5 and g.type in [&"family", &"quiet"]:
		_put(g, &"gnome", _front(g, 1), 1.9, 0.3)


# --- Bausteine --------------------------------------------------------------------------------

## Mitte der Vorgartenhälfte links oder rechts der Tür; which 0 = die größere, 1 = die kleinere.
func _front(g: Dictionary, which: int) -> float:
	var left := Vector2(-g.hw, g.door - 1.0)
	var right := Vector2(g.door + 1.0, g.hw)
	var half := left if _side_of(g, which) < 0.0 else right
	return (half.x + half.y) * 0.5


## -1 = links der Tür, 1 = rechts. Sind beide gleich groß, entscheidet das Haus.
func _side_of(g: Dictionary, which: int) -> float:
	var left_big: bool = g.door > 0.1 or (absf(g.door) <= 0.1 and int(g.lot.seed) % 2 == 0)
	return -1.0 if left_big == (which == 0) else 1.0


## Hat das Haus eine Auffahrt (WayPlan)? Merkt sich, wo sie liegt: Mitte, Anfang am Gehweg, Ende.
func _drive(g: Dictionary) -> bool:
	var w := spots.ways.of_lot(g.lot.id, WayPlan.Kind.DRIVE)
	if w.is_empty():
		return false
	var end: Vector2 = (w.line as PackedVector2Array)[-1]
	var front := TownPlan.front(g.lot)
	var off := end - Vector2(g.lot.pos)
	g.drive = off.dot(Vector2(front.y, -front.x))
	g.drive_end = off.dot(front) - float(g.lot.size.y) * 0.5
	g.drive_top = g.drive_end + float(w.length) - SIDEWALK
	g.smooth = w.surface in SMOOTH and not w.twin
	return true


## Ein Stück, das auf der Einfahrt steht oder liegt.
func _on_drive(g: Dictionary, model: StringName, x: float, out: float, turn: float) -> bool:
	if not _put(g, model, x, out, turn, 0, true):
		return false
	g.pieces[-1].xf.origin.y += WayPlan.LIFT + 0.002
	return true


## Runde des Mähroboters um ein Stück herum, mit Ladestation dahinter. half: halbe Maße der Runde.
func _mower(g: Dictionary, x: float, out: float, half: Vector2, center: StringName) -> bool:
	if not g.mower.is_empty():
		return false
	var dock := 1.35                                       # Platz hinter der Runde
	var a := _area_of(g, Rect2(-half.x - 0.32, -half.y - 0.32, half.x * 2.0 + 0.64, half.y * 2.0 + 0.32 + dock), x, out, 0.0)
	if not _fits(g, a, &"loop", g.road_gap):
		return false
	_claim(a)
	_covers.append(a)                                      # frisch gemäht
	_add(g, center, x, out, 0.0, _color(g, center))
	_add(g, &"mower_dock", x, out - half.y - 0.72, 0.0, _color(g, &"mower_dock"))
	var path := PackedVector3Array()
	var r := minf(half.x, half.y) * 0.8
	var steps := 7
	# Beginn hinten in der Mitte, vor der Ladestation; einmal rundherum
	for corner: Array in [[1.0, -1.0, -PI * 0.5], [1.0, 1.0, 0.0], [-1.0, 1.0, PI * 0.5], [-1.0, -1.0, PI]]:
		var c := Vector2(corner[0] * (half.x - r), corner[1] * (half.y - r))
		for k in steps + 1:
			var t: float = corner[2] + PI * 0.5 * k / steps
			path.append(_ground(g, at(g.lot, x + c.x + cos(t) * r, out + c.y + sin(t) * r)))
	var start := _ground(g, at(g.lot, x, out - half.y))
	path.insert(0, start)
	path.append(start)
	g.mower = {"path": path, "length": length_of(path), "dock": _ground(g, at(g.lot, x, out - half.y - 0.80)) + Vector3.UP * 0.022,
		"yaw": float(g.lot.yaw) + PI, "color": _color(g, &"mower_dock")}
	return true


## Lichterkette quer über den Garten; ihre Birnen leuchten abends. Platz brauchen nur die beiden
## Pfosten, unter der Kette kann man hindurchgehen.
func _lights(g: Dictionary, x: float, out: float) -> void:
	for push: float in [0.0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.6, -1.6]:
		var posts: Array[Dictionary] = []
		for s: float in [-1.0, 1.0]:
			var post := _area_of(g, Rect2(-0.22, -0.22, 0.44, 0.44), x + push + s * 2.24, out, 0.0)
			if _fits(g, post, &"string_lights", g.road_gap):
				posts.append(post)
		if posts.size() == 2:
			posts.map(_claim)
			var p := _add(g, &"string_lights", x + push, out, 0.0, _color(g, &"string_lights"))
			(g.lights as Array[Vector3]).append(p.xf.origin + Vector3.UP * 1.9)
			return


## Stück unter einem anderen (Tisch im Pavillon), ohne eigene Platzprüfung.
func _inside(g: Dictionary, model: StringName, outer: Transform3D, offset: Vector3, turn: float) -> void:
	g.pieces.append({"model": model, "xf": outer * Transform3D(Basis(Vector3.UP, turn), offset), "color": _color(g, model)})


## Stück nahe am Wunschplatz aufstellen. Gibt zurück, ob es Platz gab.
func _put(g: Dictionary, model: StringName, x: float, out: float, turn: float, shade := 0, on_drive := false) -> bool:
	for ring in 5:
		for k in 8 if ring > 0 else 1:
			var a := TAU * k / 8.0
			var px := x + cos(a) * ring * 0.4
			var po := out + sin(a) * ring * 0.4
			var area := _area(g, model, px, po, turn)
			if _fits(g, area, model, g.road_gap if not on_drive else SIDEWALK, on_drive):
				area.ground = model == &"chalk"
				_claim(area)
				if model not in OPEN_BELOW:
					_covers.append(area)
				_add(g, model, px, po, turn, _color(g, model, shade))
				if model == &"stone_lantern":
					(g.lights as Array[Vector3]).append(g.pieces[-1].xf.origin + Vector3.UP * 0.62)
				return true
	return false


func _add(g: Dictionary, model: StringName, x: float, out: float, turn: float, color: Color) -> Dictionary:
	var p := at(g.lot, x, out)
	var xf := Transform3D(Basis(Vector3.UP, float(g.lot.yaw) + PI + turn).scaled(Vector3.ONE * float(SCALE.get(model, 1.0))), _ground(g, p))
	if SIZE.has(model):
		# Auf leicht schrägem Boden zählt die tiefste Ecke, sonst schwebt eine Seite
		for c in _corners(_area(g, model, x, out, turn)):
			xf.origin.y = minf(xf.origin.y, _height(g, c))
	var piece := {"model": model, "xf": xf, "color": color}
	g.pieces.append(piece)
	return piece


func _color(g: Dictionary, model: StringName, shade := 0) -> Color:
	return g.colors[COLORED[model]][shade] if COLORED.has(model) else Color.WHITE


func _ground(g: Dictionary, p: Vector2) -> Vector3:
	return Vector3(p.x, _height(g, p), p.y)


## Geländehöhe. Auf der ebenen Fläche des Viertels kürzer gerechnet als in ValleyLayout.height():
## Dort gelten nur die Höhe der Fläche und der Einfluss der Straßen.
func _height(g: Dictionary, p: Vector2) -> float:
	var layout := town.layout
	if not g.flat.is_empty() and layout.flat_weight(g.flat, p.x, p.y) >= 1.0:
		var h := float(g.flat.height)
		var road := layout.roads.influence(p.x, p.y, h)
		return lerpf(h, road.y, road.x) if road.x > 0.0 else h
	return layout.height(p.x, p.y)


# --- Platzprüfung -----------------------------------------------------------------------------

## Grundfläche eines Modells auf der Karte: Mitte, halbe Maße, Richtung der eigenen x-Achse.
func _area(g: Dictionary, model: StringName, x: float, out: float, turn: float) -> Dictionary:
	var size: Rect2 = SIZE[model]
	var k := float(SCALE.get(model, 1.0))
	return _area_of(g, Rect2(size.position * k, size.size * k), x, out, turn)


func _area_of(g: Dictionary, size: Rect2, x: float, out: float, turn: float) -> Dictionary:
	var yaw := float(g.lot.yaw) + PI + turn
	var u := Vector2(cos(yaw), -sin(yaw))
	var v := Vector2(sin(yaw), cos(yaw))
	var c := size.get_center()
	return {"c": at(g.lot, x, out) + u * c.x + v * c.y, "h": size.size * 0.5, "u": u, "owner": int(g.index), "ground": false}


static func _corners(a: Dictionary) -> PackedVector2Array:
	var u: Vector2 = a.u * a.h.x
	var v: Vector2 = Vector2(-a.u.y, a.u.x) * a.h.y
	return PackedVector2Array([a.c - u - v, a.c + u - v, a.c + u + v, a.c - u + v])


func _fits(g: Dictionary, a: Dictionary, model: StringName, road_gap: float, on_drive := false) -> bool:
	for other in _around(a):
		if on_drive and other.ground:
			continue
		var gap := 0.08
		if other.has("house") and int(other.owner) != int(g.index):
			gap = 0.45
		elif other.has("yard"):
			if int(other.owner) == int(g.index):
				continue
			gap = 0.0
		elif other.has("house"):
			gap = 0.02
		if overlap(a, other, gap):
			return false
	var box := Rect2(a.c, Vector2.ZERO)
	var pts := _corners(a)
	for p in pts:
		box = box.expand(p)
	for r in _blocked:
		if r.intersects(box):
			return false
	# Erst einmal für den Umkreis fragen: Ist er frei, reicht das, und die Punkte einzeln entfallen
	var c: Vector2 = a.c
	var reach: float = a.h.length()
	var roads := town.layout.roads
	if roads.on_road(c.x, c.y, road_gap) or spots.is_taken(c, 0.2) or town.layout.water_weight(c.x, c.y) > 0.01:
		return false
	var near_road := roads.on_road(c.x, c.y, road_gap + reach)
	if spots.is_taken(c, reach + 0.2) and _is_taken(a):
		return false
	if reach > 0.8:                                        # bei Kleinkram genügen die Ecken
		for i in 4:
			pts.append(pts[i].lerp(pts[(i + 1) % 4], 0.5))
	pts.append(c)
	var low := INF
	var high := -INF
	var tolerance: float = FLAT.get(model, SLOPE)
	for p in pts:
		if near_road and roads.on_road(p.x, p.y, road_gap):
			return false
		var h := _height(g, p)
		low = minf(low, h)
		high = maxf(high, h)
		if high - low > tolerance or h < ValleyLayout.WATER_LEVEL + 0.2 or town.layout.water_weight(p.x, p.y) > 0.01:
			return false
	return true


## Steht irgendwo auf der Fläche ein Baum oder andere Deko? Kachelt sie lückenlos mit Kreisen, damit
## auch ein dünner Stamm oder Mast mittendrin auffällt.
func _is_taken(a: Dictionary) -> bool:
	const STEP := 0.7
	var nx := ceili(a.h.x * 2.0 / STEP)
	var ny := ceili(a.h.y * 2.0 / STEP)
	var cell := Vector2(a.h.x * 2.0 / nx, a.h.y * 2.0 / ny)
	var u: Vector2 = a.u
	var v := Vector2(-u.y, u.x)
	for x in nx:
		for y in ny:
			var p: Vector2 = a.c + u * ((x + 0.5) * cell.x - a.h.x) + v * ((y + 0.5) * cell.y - a.h.y)
			if spots.is_taken(p, cell.length() * 0.5):
				return true
	return false


## Überschneiden sich zwei gedrehte Rechtecke, wenn dazwischen gap Meter bleiben sollen?
static func overlap(a: Dictionary, b: Dictionary, gap := 0.0) -> bool:
	var d: Vector2 = b.c - a.c
	var au: Vector2 = a.u
	var bu: Vector2 = b.u
	var av := Vector2(-au.y, au.x)
	var bv := Vector2(-bu.y, bu.x)
	for axis: Vector2 in [au, av, bu, bv]:
		var ra: float = absf(axis.dot(au)) * a.h.x + absf(axis.dot(av)) * a.h.y
		var rb: float = absf(axis.dot(bu)) * b.h.x + absf(axis.dot(bv)) * b.h.y
		if absf(axis.dot(d)) >= ra + rb + gap:
			return false
	return true


func _claim(a: Dictionary) -> void:
	for key in _cells(a, 0.0):
		if not _areas.has(key):
			_areas[key] = []
		_areas[key].append(a)
	# Andere Deko kennt nur Kreise
	if not a.has("house") and not a.has("yard"):
		var along: Vector2 = a.u if a.h.x >= a.h.y else Vector2(-a.u.y, a.u.x)
		var r := minf(a.h.x, a.h.y)
		var reach := maxf(a.h.x, a.h.y) - r
		var n := maxi(1, ceili(reach * 2.0 / maxf(r, 0.4)) + 1)
		for k in n:
			_circles.append(Vector3(a.c.x, a.c.y, r) + (Vector3(along.x, along.y, 0.0) * lerpf(-reach, reach, float(k) / float(n - 1)) if n > 1 else Vector3.ZERO))


## Belegte Plätze an andere Deko und an die Wiese melden. Erst am Ende, sonst stünden sich die eigenen Stücke im Weg.
func publish() -> void:
	for c in _circles:
		spots.claim(Vector2(c.x, c.y), c.z)
	for a in _covers:
		spots.cover(a.c, a.h, a.u)
	_circles.clear()
	_covers.clear()


func _around(a: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	_look += 1
	for key in _cells(a, 0.5):
		for other: Dictionary in _areas.get(key, []):
			if int(other.get("seen", 0)) != _look:
				other.seen = _look
				out.append(other)
	return out


static func _cells(a: Dictionary, grow: float) -> Array[Vector2i]:
	var box := Rect2(a.c, Vector2.ZERO)
	for p in _corners(a):
		box = box.expand(p)
	box = box.grow(grow)
	var out: Array[Vector2i] = []
	for x in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
		for y in range(floori(box.position.y / CELL), floori(box.end.y / CELL) + 1):
			out.append(Vector2i(x, y))
	return out


## Haus und alles, was rundherum frei bleibt: Weg zur Tür, Tonnen am Giebel, seitlicher Zaun.
func _block_lot(lot: Dictionary, owner: int) -> void:
	if owner < 0 and lot.kind == &"house":
		return
	var foot := TownPlan.footprint(lot)
	_claim({"c": foot.get_center(), "h": foot.size * 0.5, "u": Vector2.RIGHT, "owner": owner, "ground": false, "house": true})
	if owner < 0:
		return
	var hw := float(lot.size.x) * 0.5
	var g := {"lot": lot, "index": owner}
	_strip(g, door_x(lot), 2.6, Vector2(1.9, 5.0))
	for s: float in [-1.0, 1.0]:
		_strip(g, s * (hw + 0.5), -1.8, Vector2(1.0, 2.6))
		_strip(g, s * (hw + 1.4), 1.2, Vector2(0.6, 3.7))
	var yard := _area_of(g, Rect2(-hw - 1.4, -1.55, hw * 2.0 + 2.8, 3.1), 0.0, 1.55, 0.0)
	yard.yard = true
	_claim(yard)
	# Veranda, Gerüst und was sonst zur Fassade gehört (world/life), dazu die Plätze der Bewohner
	var facade := StoryPlan.of(town).facades[lot.id] as FacadePlan
	for r in facade.footing():
		_strip(g, r.get_center().x, r.get_center().y, r.size)
	for r in facade.ground:
		_covers.append(_area_of(g, Rect2(r.size * -0.5, r.size), r.get_center().x, r.get_center().y, 0.0))


## Auffahrten und Wege gehören keinem Garten; auf der eigenen Auffahrt darf trotzdem etwas stehen.
func _block_way(w: Dictionary) -> void:
	var line: PackedVector2Array = w.line
	for i in line.size() - 1:
		var d := line[i + 1] - line[i]
		_claim({"c": (line[i] + line[i + 1]) * 0.5, "h": Vector2(float(w.half) + 0.05, d.length() * 0.5), "u": Vector2(-d.y, d.x).normalized(),
			"owner": -1, "ground": w.kind == WayPlan.Kind.DRIVE})


func _strip(g: Dictionary, x: float, out: float, size: Vector2) -> void:
	var a := _area_of(g, Rect2(size * -0.5, size), x, out, 0.0)
	for key in _cells(a, 0.0):
		if not _areas.has(key):
			_areas[key] = []
		_areas[key].append(a)


## Freie Breite rechts neben dem Haus bis zum Nachbarn, höchstens 9 m.
func _side_width(g: Dictionary) -> float:
	var lot: Dictionary = g.lot
	var hw := float(lot.size.x) * 0.5
	var home := float(lot.height)
	var w := 0.0
	var near: Array[Rect2] = []
	for other in town.lots:
		var foot := TownPlan.footprint(other).grow(0.45)
		if not is_same(other, lot) and foot.get_center().distance_to(lot.pos) < 40.0:
			near.append(foot)
	near.append_array(_blocked)
	while w < 9.0:
		for out: float in [-1.0, -float(lot.size.y) * 0.5, -float(lot.size.y)]:
			var p := at(lot, hw + w + 0.5, out)
			for r in near:
				if r.has_point(p):
					return w
			if town.layout.roads.on_road(p.x, p.y, g.road_gap) or absf(_height(g, p) - home) > 0.4:
				return w
		w += 0.5
	return w


# --- Mähroboter -------------------------------------------------------------------------------

static func length_of(path: PackedVector3Array) -> float:
	var sum := 0.0
	for i in range(1, path.size()):
		sum += path[i].distance_to(path[i - 1])
	return sum


## Wo der Mähroboter um diese Uhrzeit ist: reine Funktion der Spieluhr, deshalb bei allen gleich.
## Tagsüber fährt er ganze Runden, davor und danach je einige Minuten zur Ladestation.
static func mower_at(m: Dictionary, hours: float) -> Transform3D:
	var dock: Vector3 = m.dock
	var home := Basis(Vector3.UP, float(m.yaw))
	var path: PackedVector3Array = m.path
	const WAY := 0.1                                       # Spielstunden für den Weg zur Runde
	if hours <= MOWER_START - WAY or hours >= MOWER_END + WAY:
		return Transform3D(home, dock)
	var start := Basis(Vector3.UP, _heading(path[1] - path[0]))
	if hours < MOWER_START or hours > MOWER_END:
		var t := (hours - MOWER_START + WAY) / WAY if hours < MOWER_START else (MOWER_END + WAY - hours) / WAY
		var turn := clampf((t - 0.6) / 0.4, 0.0, 1.0)
		return Transform3D(home.slerp(start, turn), dock.lerp(path[0], clampf(t / 0.8, 0.0, 1.0)))
	var length := float(m.length)
	var seconds := (MOWER_END - MOWER_START) * 50.0        # 20 Minuten je Tag: eine Stunde dauert 50 s
	var rounds := maxi(1, roundi(MOWER_SPEED * seconds / length))
	return along(path, fposmod((hours - MOWER_START) / (MOWER_END - MOWER_START) * rounds, 1.0) * length)


## Lage nach s Metern auf dem Weg, Vorderseite (-Z) in Fahrtrichtung, in Kurven weich gedreht.
static func along(path: PackedVector3Array, s: float) -> Transform3D:
	for i in range(1, path.size()):
		var step := path[i].distance_to(path[i - 1])
		if s <= step or i == path.size() - 1:
			var t := clampf(s / maxf(step, 0.001), 0.0, 1.0)
			var dir := path[i] - path[i - 1]
			var next := path[i + 1] - path[i] if i + 1 < path.size() else path[1] - path[0]
			var last := dir if i == 1 else path[i - 1] - path[i - 2]
			var a := Basis(Vector3.UP, lerp_angle(_heading(last), _heading(dir), 0.5))
			var b := Basis(Vector3.UP, lerp_angle(_heading(dir), _heading(next), 0.5))
			return Transform3D(a.slerp(b, t), path[i - 1].lerp(path[i], t))
		s -= step
	return Transform3D(Basis(), path[0])


static func _heading(d: Vector3) -> float:
	return atan2(-d.x, -d.z)
