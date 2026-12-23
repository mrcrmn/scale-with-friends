class_name FindPlan
extends RefCounted
## Was im Tal zu finden ist und wo: zu jedem Fund mehrere mögliche Stellen, gesucht in den Kartendaten
## (DecorSpots, keine festen Koordinaten). Ohne Nodes. Rechnet nur der Host, und zwar nachdem alle Deko
## steht; welche Stelle gilt, bestimmt der Seed des Spielstands. Gäste bekommen die Plätze geschickt.
##
## Jede Art findet man anders: DIG rotes Kreuz und Schaufel, RACK Wimpel und Akkuschrauber, HAUL Boje und
## Seil am Ufer (Hände), VAN Reifenspuren in den Wald und Cuttermesser, SAFE Zahlen von drei Bewohnern,
## BEEP nach Gehör (Hände).

enum Kind { DIG, RACK, HAUL, VAN, SAFE, BEEP }

## near/far: Abstand (m) von der Mitte der Suche; road: Abstand zur Fahrbahnmitte, damit man hinfahren kann
## und trotzdem ein Stück läuft; radius: freie Fläche; slope: größte Steigung.
## item und condition: Karte, die drin liegt. Einsteigerklasse und gebraucht, Obergrenze siehe MAX_CE.
## gifts: andere Gegenstände, cash: Euro für die Firmenkasse.
## Neue Einträge nur hinten anfügen: Alle teilen sich eine Zufallsreihe, weiter vorn verschöben sie die Stellen
## alter Spielstände.
const FINDS := {
	&"tree": {"kind": Kind.DIG, "near": 90.0, "far": 330.0, "road": Vector2(12, 60), "radius": 1.7, "slope": 0.16, "item": &"gpu_blitzbyte", "condition": 0.45},
	&"lake": {"kind": Kind.DIG, "near": 0.0, "far": 420.0, "road": Vector2(12, 90), "radius": 1.8, "slope": 0.16, "gifts": [&"beer", &"beer", &"beer"], "cash": 60},
	&"hill": {"kind": Kind.DIG, "near": 180.0, "far": 620.0, "road": Vector2(14, 90), "radius": 1.8, "slope": 0.18, "gifts": [&"lachgas"]},
	&"rack": {"kind": Kind.RACK, "near": 0.0, "far": 260.0, "road": Vector2(14, 90), "radius": 2.6, "slope": 0.12, "item": &"gpu_hodler", "condition": 0.3},
	&"sunk": {"kind": Kind.HAUL, "near": 0.0, "far": 760.0, "road": Vector2(9, 210), "radius": 1.6, "slope": 0.4, "item": &"gpu_blitzbyte", "condition": 0.3},
	&"van": {"kind": Kind.VAN, "near": 140.0, "far": 680.0, "road": Vector2(20, 66), "radius": 1.7, "slope": 0.16, "gifts": [&"karton_fan", &"cuttermesser_profi"]},
	&"safe": {"kind": Kind.SAFE, "near": 70.0, "far": 420.0, "road": Vector2(9, 60), "radius": 1.8, "slope": 0.13, "gifts": [&"cold_wallet"], "cash": 480},
	&"beep": {"kind": Kind.BEEP, "near": 120.0, "far": 520.0, "road": Vector2(26, 95), "radius": 1.6, "slope": 0.2, "gifts": [&"beeper"], "cash": 120},
}
## Obergrenze für alles, was man finden kann, zusammen: Mit mehr spart man sich am Anfang die erste neue
## Karte, ohne langsamer zu sein (gemessen mit tests/unit/sim/finds_bot.gd). Gilt auch für spätere Funde.
const MAX_CE := 24.0
const MAX_VALUE := 4000.0
## So viele mögliche Stellen je Fund
const CHOICES := 5
const SPREAD := 55.0                 ## m zwischen zwei Stellen desselben Fundes
const APART := 40.0                  ## m zwischen zwei Funden eines Spielstands
const SHORE := Vector2(10, 55)       ## m vom Seeufer
const TRIES := 900                   ## billige Versuche je Fund
const CHECKS := 60                   ## … und teure (freier Platz, Steigung)
const SEED := 41
const HAUL_FROM := Vector2(5.0, 12.0) ## m vom Pflock: So weit draußen liegt das Fass …
const HAUL_DEPTH := Vector2(0.5, 1.15) ## … und so tief
const HAUL_DRY := Vector2(0.25, 1.3) ## m über dem Wasser: So hoch steht der Pflock
const TREES := 4                     ## so viele Richtungen, in denen im Wald ein Baum steht …
const GROVE := 13                    ## … und so viele Bäume stehen auf 60 × 60 m ringsum
const GROVE_CELL := 20.0
const VAN_BACK := 1.72               ## m hinter dem Platz des Spielers liegt die Mitte des Lieferwagens
const LANE := 1.2                    ## halbe Breite der Schneise, durch die er kam (m) …
const TURNS: Array[float] = [0.0, 10.0, -10.0, 20.0, -20.0, 30.0, -30.0]   ## … und so weit neben dem nächsten Punkt bog er ab
const DIRECTIONS: Array[String] = ["east of %s", "southeast of %s", "south of %s", "southwest of %s", "west of %s", "northwest of %s", "north of %s", "northeast of %s"]
## Orte, nach denen man eine Richtung angibt, mit Artikel für den Satz
const NAMES := {
	&"garage": "the garage", &"shop": "Blitzbyte", &"hall": "Unit 7", &"casino": "The Lucky Token", &"cafe": "Bean There", &"diner": "the Mesa Diner",
	&"old_town": "Old Town", &"lighthouse": "the lighthouse", &"dam": "Memory Leak Dam", &"wohngebiet": "the residential area",
	&"gewerbegebiet": "the Business Park", &"industrie": "the Industrial Park", &"hafen": "the harbor",
}

var spots: DecorSpots
var layout: ValleyLayout
## Fund → Array[Vector2]
var choices := {}

var _rng := RandomNumberGenerator.new()


func _init(free_spots: DecorSpots, seed_value := SEED) -> void:
	spots = free_spots
	layout = free_spots.layout
	_rng.seed = seed_value
	for id: StringName in FINDS:
		choices[id] = _search(id)


## Die Stellen eines Spielstands: [{id, pos (Vector2), yaw}]. Gleicher Seed, gleiche Stellen.
func pick(seed_value: int) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array[Dictionary] = []
	for id: StringName in FINDS:
		var list: Array = choices[id]
		if list.is_empty():
			continue
		var at: Vector2 = list[rng.randi() % list.size()]
		for k in list.size():
			if not out.any(func(s: Dictionary) -> bool: return at.distance_to(s.pos) < APART):
				break
			at = list[k]
		out.append({"id": id, "pos": at, "yaw": _yaw(id, at)})
	return out


static func kind(id: StringName) -> int:
	return int(FINDS[id].kind) if FINDS.has(id) else -1


static func is_dig(id: StringName) -> bool:
	return kind(id) == Kind.DIG


## Hat Crypto Carl das versteckt? Seine Zettel verraten nur seine eigenen Stellen.
static func is_carls(id: StringName) -> bool:
	return kind(id) in [Kind.DIG, Kind.RACK, Kind.HAUL, Kind.SAFE]


static func has_card(id: StringName) -> bool:
	return FINDS[id].has("item")


## Alles, was der Finder bekommt: erst die Karte, dann der Rest.
static func loot(id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	if has_card(id):
		out.append(FINDS[id].item)
	out.append_array(FINDS[id].get("gifts", []))
	return out


static func cash(id: StringName) -> int:
	return int(FINDS[id].get("cash", 0))


## Neuwert eines Fundes in Euro samt Bargeld; ein Karton ist so viel wert wie sein Inhalt.
static func value(id: StringName) -> int:
	var sum := cash(id)
	for what in loot(id):
		var data := ItemDB.get_item(what)
		if data is CrateData:
			data = ItemDB.get_item((data as CrateData).contents)
		sum += data.price
	return sum


## Wo ungefähr das ist, für Sätze: „north of Old Town“, in der Wüste nur „in the desert“.
static func where(id: StringName, pos: Vector2, places: Places) -> String:
	if id == &"rack":
		return Fmt.t("in the desert")
	var best := {}
	var near := INF
	for p in places.list:
		# See und Wüste sind groß, ihre Mitte sagt nichts über den Weg
		if NAMES.has(p.id) and pos.distance_to(p.pos) < near:
			near = pos.distance_to(p.pos)
			best = p
	if best.is_empty():
		return ""
	var dir: Vector2 = pos - Vector2(best.pos)
	return Fmt.t(DIRECTIONS[posmod(roundi(dir.angle() / (TAU / 8.0)), 8)]) % Fmt.t(NAMES[best.id])


## Dasselbe mit dem, woran man die Stelle erkennt, für Carls Zettel: „under a tree, east of the harbor“.
static func spot_text(id: StringName, pos: Vector2, places: Places) -> String:
	var at := where(id, pos, places)
	match id:
		&"tree":
			return Fmt.t("under a tree, %s") % at
		&"lake":
			return Fmt.t("by the lake, %s") % at
		&"hill":
			return Fmt.t("on a hill, %s") % at
		&"rack":
			return Fmt.t("in the desert, bring a drill")
		&"sunk":
			return Fmt.t("on a rope in the lake, %s") % at
		&"safe":
			return Fmt.t("the cold wallet, %s") % at
	return at


## Sätze für Bewohner und Zettel. %s ist die Ortsangabe aus where().
static func hints(id: StringName) -> Array[String]:
	match id:
		&"tree":
			return ["Carl was out by a tree %s with a shovel. In a suit.",
				"There is a red X under a tree %s. Kids, probably. Or graphics cards.",
				"My dog digs %s every single day. Always at the same tree."]
		&"lake":
			return ["Somebody buried a box by the lake, %s. Very quietly, with a headlamp.",
				"The ducks avoid one spot on the shore, %s. They know something.",
				"If you want cold storage, look by the lake %s."]
		&"hill":
			return ["Up on the rise %s there is a sign that says dig. So subtle.",
				"Carl called it his high. It's a hill %s.",
				"Great view %s. Watch out for the hole. Well, future hole."]
		&"rack":
			return ["There's a rack out in the desert that still blinks. Follow the red pennant.",
				"Carl's last mining rig is sinking into the sand. Bring a cordless drill.",
				"Four screws, one graphics card, no shade. That's the desert for you."]
		&"sunk":
			return ["There's an orange buoy in the lake, %s. The rope goes down. Nobody pulls it.",
				"Carl rolled a barrel into the lake %s. He called it liquid cooling.",
				"Fish don't blink green, do they? In the shallows, %s."]
		&"van":
			return ["Tire tracks go into the woods %s. None come out.",
				"My parcel has been out for delivery since 2019. Last seen %s.",
				"Parcel Panda lost a whole van %s. The app still says ten stops away."]
		&"safe":
			return ["There's a safe sitting in the grass %s. Three people know the numbers.",
				"Carl's cold wallet weighs half a ton. It fell off the truck %s.",
				"Somebody lost a safe %s. You'd think one would notice."]
		&"beep":
			return ["Something beeps in the woods %s. Every few seconds. For years.",
				"I moved my bed because of that beep. It comes from the trees %s.",
				"Go for a walk %s and just listen. You'll hate it."]
	return []


## Satz mit eingesetztem Ort; which wählt die Fassung.
static func hint(id: StringName, place: String, which := 0) -> String:
	var list := hints(id)
	if list.is_empty():
		return ""
	var line := Fmt.t(list[posmod(which, list.size())])
	return line % place if line.contains("%s") else line


# --- Suche ----------------------------------------------------------------------------------------

func _search(id: StringName) -> Array:
	var k: Dictionary = FINDS[id]
	var out: Array = []
	var checks := 0
	var woods := kind(id) in [Kind.VAN, Kind.BEEP]
	var trees := _trees(k, woods) if id == &"tree" or woods else []
	var tries := 0
	while tries < TRIES * (4 if woods else 1) and checks < CHECKS * (8 if woods else 1) and out.size() < CHOICES:
		tries += 1
		var p: Vector2
		if not trees.is_empty():
			p = trees[_rng.randi() % trees.size()] + Vector2.from_angle(_rng.randf() * TAU) * (4.2 if woods else 2.7)
		else:
			p = _random_point(id, k)
		if not _worth_it(id, k, p) or out.any(func(q: Vector2) -> bool: return p.distance_to(q) < SPREAD):
			continue
		checks += 1
		if slope(p, float(k.radius)) <= float(k.slope) and _free(id, p, float(k.radius)):
			out.append(p)
	return out


## Teure Prüfung: Platz frei, und was die Art sonst noch braucht?
func _free(id: StringName, p: Vector2, radius: float) -> bool:
	match kind(id):
		Kind.HAUL:
			return _shore_free(p, radius)
		Kind.VAN:
			if not spots.is_free(p, radius, 4.0, 4.0):
				return false
			var from := _lane(p)
			if from == Vector2.INF:
				return false
			var back := p + (p - from).normalized() * VAN_BACK
			return spots.is_free(back, 1.9, 4.0, 4.0) and spots.is_free(back.lerp(p, -0.7), 1.3, 4.0, 4.0) and slope(back, 2.6) < FINDS[id].slope
	return spots.is_free(p, radius, 4.0, 4.0)


func _random_point(id: StringName, k: Dictionary) -> Vector2:
	match id:
		&"lake":
			var a := _rng.randf() * TAU
			var edge := Vector2(cos(a) * ValleyLayout.LAKE.radius.x, sin(a) * ValleyLayout.LAKE.radius.y)
			return Vector2(ValleyLayout.LAKE.center) + edge + edge.normalized() * _rng.randf_range(0.0, SHORE.y)
		&"sunk":
			return _bank(_rng.randf() * TAU, _rng.randf_range(1.5, 4.5))
		&"safe":
			var homes: Dictionary = layout.flat(&"wohngebiet")
			return Vector2(homes.center) + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(float(k.near), float(k.far))
		&"rack":
			var desert: Dictionary = layout.flat(&"wueste")
			var half: Vector2 = desert.half * 0.9
			return Vector2(desert.center) + Vector2(_rng.randf_range(-half.x, half.x), _rng.randf_range(-half.y, half.y))
	return Places.GARAGE + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(float(k.near), float(k.far))


## Billige Prüfungen: Umkreis, Landschaft, Abstand zur Straße.
func _worth_it(id: StringName, k: Dictionary, p: Vector2) -> bool:
	if maxf(absf(p.x), absf(p.y)) > OutdoorPlan.REACH:
		return false
	var flat := layout.flat_at(p.x, p.y)
	if flat != (&"wueste" if id == &"rack" else &""):
		return false
	var n := layout.roads.nearest(p.x, p.y)
	if n.road < 0 and k.road.y > 200.0:
		if not _road_around(p, k.road.y):
			return false
	elif n.road < 0 or n.dist < k.road.x or n.dist > k.road.y:
		return false
	match id:
		&"rack":
			return layout.desert_weight(p.x, p.y) > 0.6
		&"lake":
			return _shore_near(p)
		&"sunk":
			return haul_from(layout, p, to_water(layout, p)) > 0.0
		&"van", &"beep":
			return _green(p) and _in_woods(p)
		&"hill":
			# Kuppe: ringsum geht es im Mittel bergab
			var here := layout.height(p.x, p.y)
			var sum := 0.0
			for i in 6:
				var q := p + Vector2.from_angle(i * TAU / 6.0) * 26.0
				sum += here - layout.height(q.x, q.y)
			return sum / 6.0 > 0.6 and _green(p)
	return _green(p)


## Punkt am Seeufer in dieser Richtung von der Mitte, inland m hinter der Wasserlinie.
func _bank(angle: float, inland: float) -> Vector2:
	var center := Vector2(ValleyLayout.LAKE.center)
	var ray := Vector2(cos(angle), sin(angle)) * Vector2(ValleyLayout.LAKE.radius)
	var wet := 0.4
	var dry := 1.05
	for i in 9:
		var q := center + ray * (wet + dry) * 0.5
		if layout.height(q.x, q.y) < ValleyLayout.WATER_LEVEL:
			wet = (wet + dry) * 0.5
		else:
			dry = (wet + dry) * 0.5
	return center + ray * dry + ray.normalized() * inland


## Drehung mit Blick zum Wasser: dorthin, wo der Boden auf 8 m am tiefsten hinuntergeht.
static func to_water(land: ValleyLayout, p: Vector2) -> float:
	var best := Vector2.UP
	var low := INF
	for i in 24:
		var dir := Vector2.from_angle(i * TAU / 24.0)
		var h := land.height(p.x + dir.x * 8.0, p.y + dir.y * 8.0)
		if h < low:
			low = h
			best = dir
	return OutdoorPlan.facing(best)


## So weit vor dem Pflock (m) liegt das Fass im flachen Wasser; 0, wenn es von hier aus nicht geht. Der Pflock
## steht trocken, und bis zum Fass fällt der Grund stetig ab.
static func haul_from(land: ValleyLayout, p: Vector2, yaw: float) -> float:
	var here := land.height(p.x, p.y) - ValleyLayout.WATER_LEVEL
	if here < HAUL_DRY.x or here > HAUL_DRY.y:
		return 0.0
	var into := Vector2(-sin(yaw), -cos(yaw))
	var before := here
	var d := 0.5
	while d <= HAUL_FROM.y:
		var h := land.height(p.x + into.x * d, p.y + into.y * d) - ValleyLayout.WATER_LEVEL
		if h > before + 0.05:
			return 0.0
		before = h
		if d >= HAUL_FROM.x and -h >= HAUL_DEPTH.x:
			return d if -h <= HAUL_DEPTH.y else 0.0
		d += 0.5
	return 0.0


## Am Ufer gilt is_free() nicht, das will trockenes Land: Pflock, Strecke und Fass selbst prüfen.
func _shore_free(p: Vector2, radius: float) -> bool:
	var yaw := to_water(layout, p)
	var into := Vector2(-sin(yaw), -cos(yaw))
	if layout.roads.on_road(p.x, p.y, radius + 4.0) or layout.river_weight(p.x, p.y) > 0.02 or layout.basin_weight(p.x, p.y) > 0.02:
		return false
	var box := Rect2(p, Vector2.ZERO).expand(p + into * HAUL_FROM.y).grow(3.0)
	for r in TownPlan.RESERVED:
		if r.intersects(box):
			return false
	for i in 7:
		if spots.is_taken(p + into * (i * HAUL_FROM.y / 6.0), radius):
			return false
	return true


## Mitten im Wald: In mehreren Richtungen steht ein Baum, auch zur Straße hin sieht man nicht weit.
func _in_woods(p: Vector2) -> bool:
	var n := 0
	for i in 10:
		if spots.is_taken(p + Vector2.from_angle(i * TAU / 10.0) * (12.0 if i % 2 == 0 else 7.5), 2.2):
			n += 1
	return n >= TREES


## Wo der Lieferwagen von der Straße abbog, um hierher zu kommen, ohne einen Baum umzufahren (Fahrbahnmitte);
## INF, wenn es keinen Weg gibt.
func _lane(p: Vector2) -> Vector2:
	var n := layout.roads.nearest(p.x, p.y)
	for turn in TURNS:
		var from := layout.roads.point_at(n.road, n.s + turn)
		if _lane_free(from, p):
			return from
	return Vector2.INF


func _lane_free(from: Vector2, p: Vector2) -> bool:
	var steps := ceili(p.distance_to(from) / 2.0)
	for i in range(1, steps):
		var q := from.lerp(p, float(i) / steps)
		if layout.roads.on_road(q.x, q.y, LANE):
			continue
		if not spots.is_free(q, LANE, 0.0, 1.0) or slope(q, LANE) > 0.3:
			return false
	return true


## Gibt es weiter weg eine Straße? nearest() sucht nur in der Nähe.
func _road_around(p: Vector2, reach: float) -> bool:
	for ring: float in [reach * 0.4, reach * 0.7]:
		for i in 10:
			var q := p + Vector2.from_angle(i * TAU / 10.0) * ring
			var n := layout.roads.nearest(q.x, q.y)
			if n.road >= 0 and ring + n.dist < reach:
				return true
	return false


## Wasser in Sicht, aber nicht unter den Füßen.
func _shore_near(p: Vector2) -> bool:
	var in_dir := (Vector2(ValleyLayout.LAKE.center) - p).normalized()
	if layout.water_weight(p.x + in_dir.x * SHORE.x, p.y + in_dir.y * SHORE.x) > 0.3:
		return false
	var far := p + in_dir * SHORE.y
	return layout.height(far.x, far.y) < ValleyLayout.WATER_LEVEL


func _green(p: Vector2) -> bool:
	var c := layout.color(p.x, p.y)
	return layout.desert_weight(p.x, p.y) < 0.1 and c.g >= c.r


## Laubbäume in Reichweite der Garage; mit woods auch Nadelbäume, aber nur, wo viele beieinanderstehen.
func _trees(k: Dictionary, woods := false) -> Array:
	var out: Array = []
	var cells := {}
	if spots.nature:
		for it in spots.nature.items:
			if it.kind == &"tree_round" or woods and it.kind == &"tree_pine":
				var p := Vector2(it.pos.x, it.pos.z)
				var d := p.distance_to(Places.GARAGE)
				if woods:
					var c := Vector2i((p / GROVE_CELL).floor())
					cells[c] = int(cells.get(c, 0)) + 1
				if d > float(k.near) and d < float(k.far):
					out.append(p)
	return out.filter(_grove.bind(cells)) if woods else out


static func _grove(p: Vector2, cells: Dictionary) -> bool:
	var c := Vector2i((p / GROVE_CELL).floor())
	var n := 0
	for x in range(-1, 2):
		for y in range(-1, 2):
			n += int(cells.get(c + Vector2i(x, y), 0))
	return n >= GROVE


## Steigung auf dem Kreis.
func slope(p: Vector2, radius: float) -> float:
	var lo := INF
	var hi := -INF
	for i in 6:
		var q := p + Vector2.from_angle(i * TAU / 6.0) * radius
		var h := layout.height(q.x, q.y)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	return (hi - lo) / (2.0 * radius)


## Vorderseite: Der Pflock schaut aufs Wasser, der Wagen steht mit dem Heck in seiner eigenen Schneise, alles
## andere schaut zur Straße.
func _yaw(id: StringName, p: Vector2) -> float:
	match kind(id):
		Kind.HAUL:
			return to_water(layout, p)
		Kind.VAN:
			return OutdoorPlan.facing(_lane(p) - p)
	return _to_road(p)


func _to_road(p: Vector2) -> float:
	var n := layout.roads.nearest(p.x, p.y)
	return OutdoorPlan.facing(layout.roads.point_at(n.road, n.s) - p) if n.road >= 0 else 0.0
