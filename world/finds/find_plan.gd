class_name FindPlan
extends RefCounted
## Wo Crypto Carl seine alten Karten versteckt hat: zu jedem Fund mehrere mögliche Stellen, gesucht in den
## Kartendaten (DecorSpots, keine festen Koordinaten). Ohne Nodes. Rechnet nur der Host, und zwar nachdem
## alle Deko steht; welche Stelle gilt, bestimmt der Seed des Spielstands. Gäste bekommen die Plätze geschickt.

enum Kind { DIG, RACK }

## near/far: Abstand (m) von der Mitte der Suche; road: Abstand zur Fahrbahnmitte, damit man hinfahren kann
## und trotzdem ein Stück läuft; radius: freie Fläche; slope: größte Steigung.
## item und condition: was drin liegt. Einsteigerklasse und gebraucht, Obergrenze siehe MAX_CE.
const FINDS := {
	&"tree": {"kind": Kind.DIG, "near": 90.0, "far": 330.0, "road": Vector2(12, 60), "radius": 1.7, "slope": 0.16, "item": &"gpu_blitzbyte", "condition": 0.45},
	&"lake": {"kind": Kind.DIG, "near": 0.0, "far": 420.0, "road": Vector2(12, 90), "radius": 1.8, "slope": 0.16, "item": &"gpu_blitzbyte", "condition": 0.35},
	&"hill": {"kind": Kind.DIG, "near": 180.0, "far": 620.0, "road": Vector2(14, 90), "radius": 1.8, "slope": 0.18, "item": &"gpu_blitzbyte", "condition": 0.35},
	&"rack": {"kind": Kind.RACK, "near": 0.0, "far": 260.0, "road": Vector2(14, 90), "radius": 2.6, "slope": 0.12, "item": &"gpu_hodler", "condition": 0.3},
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
		out.append({"id": id, "pos": at, "yaw": _to_road(at)})
	return out


static func is_dig(id: StringName) -> bool:
	return FINDS.has(id) and int(FINDS[id].kind) == Kind.DIG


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


## Dasselbe mit dem, woran man die Stelle erkennt, für Carls Zettel: „under a tree\neast of the harbor“.
static func spot_text(id: StringName, pos: Vector2, places: Places) -> String:
	var at := where(id, pos, places)
	match id:
		&"tree":
			return Fmt.t("under a tree\n%s") % at
		&"lake":
			return Fmt.t("by the lake,\n%s") % at
		&"hill":
			return Fmt.t("on a rise\n%s") % at
		&"rack":
			return Fmt.t("in the desert\n(bring a drill)")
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
	var trees := _trees(k) if id == &"tree" else []
	var tries := 0
	while tries < TRIES and checks < CHECKS and out.size() < CHOICES:
		tries += 1
		var p: Vector2
		if not trees.is_empty():
			p = trees[_rng.randi() % trees.size()] + Vector2.from_angle(_rng.randf() * TAU) * 2.7
		else:
			p = _random_point(id, k)
		if not _worth_it(id, k, p) or out.any(func(q: Vector2) -> bool: return p.distance_to(q) < SPREAD):
			continue
		checks += 1
		if spots.is_free(p, float(k.radius), 4.0, 4.0) and slope(p, float(k.radius)) <= float(k.slope):
			out.append(p)
	return out


func _random_point(id: StringName, k: Dictionary) -> Vector2:
	match id:
		&"lake":
			var a := _rng.randf() * TAU
			var edge := Vector2(cos(a) * ValleyLayout.LAKE.radius.x, sin(a) * ValleyLayout.LAKE.radius.y)
			return Vector2(ValleyLayout.LAKE.center) + edge + edge.normalized() * _rng.randf_range(0.0, SHORE.y)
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
	if n.road < 0 or n.dist < k.road.x or n.dist > k.road.y:
		return false
	match id:
		&"rack":
			return layout.desert_weight(p.x, p.y) > 0.6
		&"lake":
			return _shore_near(p)
		&"hill":
			# Kuppe: ringsum geht es im Mittel bergab
			var here := layout.height(p.x, p.y)
			var sum := 0.0
			for i in 6:
				var q := p + Vector2.from_angle(i * TAU / 6.0) * 26.0
				sum += here - layout.height(q.x, q.y)
			return sum / 6.0 > 0.6 and _green(p)
	return _green(p)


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


## Laubbäume in Reichweite der Garage.
func _trees(k: Dictionary) -> Array:
	var out: Array = []
	if spots.nature:
		for it in spots.nature.items:
			var p := Vector2(it.pos.x, it.pos.z)
			var d := p.distance_to(Places.GARAGE)
			if it.kind == &"tree_round" and d > float(k.near) and d < float(k.far):
				out.append(p)
	return out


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


## Schild und Rack schauen zur Straße.
func _to_road(p: Vector2) -> float:
	var n := layout.roads.nearest(p.x, p.y)
	return OutdoorPlan.facing(layout.roads.point_at(n.road, n.s) - p) if n.road >= 0 else 0.0
