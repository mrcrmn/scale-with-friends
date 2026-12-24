class_name FishPlan
extends RefCounted
## Wo die guten Stellen liegen, was dort beißt und wie lange man wartet. Ohne Nodes, alles aus Startwert und
## Uhrzeit: Jeder Rechner kommt auf dieselben Stellen, übertragen wird nichts.
##
## Alle SLOT_H Spielstunden wandern die Schwärme. Sie halten Abstand zu den Strecken des Bootsverkehrs, zu den
## Stegen und zum Ufer. Eine Stelle ist manchmal „schimmernd“ (shiny): Dort stehen die seltenen.

const SLOT_H := 6.0
const RADIUS := 9.0              ## m: so weit um die Mitte zählt sie
const LAKE_SPOTS := 4
const RIVER_SPOTS := 1
const MIN_DEPTH := 1.6
const CLEAR_ROUTE := 13.0
const CLEAR_DOCK := 32.0
const CLEAR_SPOT := 48.0
const SHINY := 0.4               ## so oft gibt es eine schimmernde Stelle
const TRIES := 90

const SPOT_LUCK := 1.0
const SHINY_LUCK := 2.4
const DUSK_LUCK := 0.35          ## Morgen- und Abenddämmerung
const RAIN_LUCK := 0.35
const PITY_FROM := 4             ## nach so vielen Fängen ohne Rare steigt das Glück …
const PITY := 0.22               ## … je Fang um so viel
const PITY_MAX := 3.0

const WAIT := Vector2(7.0, 17.0)         ## s bis zum Biss im freien Wasser
const WAIT_SPOT := 0.55                  ## an einer guten Stelle kürzer

## Hier vom Boot aus der Fluss (sonst See): grob ein Kasten um die Flussstrecke
const RIVER_EAST := 335.0


## Stellen dieses Abschnitts: [{pos (Vector2), depth, shiny, river}]. depth: func(x, z) -> Wassertiefe in m
static func spots(seed_value: int, hours: float, depth: Callable) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, slot_of(hours), &"fish"])
	var lucky := rng.randi_range(0, LAKE_SPOTS - 1) if rng.randf() < SHINY else -1
	for i in LAKE_SPOTS + RIVER_SPOTS:
		var river := i >= LAKE_SPOTS
		for k in TRIES:
			var p := _somewhere(rng, river)
			var d: float = depth.call(p.x, p.y)
			if d < MIN_DEPTH or not _clear(p, river, out) or not _roomy(p, depth):
				continue
			out.append({"pos": p, "depth": d, "shiny": i == lucky, "river": river})
			break
	return out


static func slot_of(hours: float) -> int:
	return floori(hours / SLOT_H)


## Spielstunden, bis die Schwärme weiterziehen
static func moves_in(hours: float) -> float:
	return (slot_of(hours) + 1) * SLOT_H - hours


static func _somewhere(rng: RandomNumberGenerator, river: bool) -> Vector2:
	if river:
		var way := FleetPlan.route(&"row")
		var p := way.at(rng.randf() * way.length)
		return p + Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 6))
	var a := rng.randf() * TAU
	var r := sqrt(rng.randf_range(0.02, 0.72))
	return (ValleyLayout.LAKE.center as Vector2) + Vector2(cos(a), sin(a)) * (ValleyLayout.LAKE.radius as Vector2) * r


static func _clear(p: Vector2, river: bool, taken: Array[Dictionary]) -> bool:
	if river and (p.x > RIVER_EAST - 40.0 or p.x < -80.0):
		return false
	for s in taken:
		if p.distance_to(s.pos) < CLEAR_SPOT:
			return false
	for dock: Vector2 in [Vector2(634, 605), Vector2(351, 376), Vector2(12, 338)]:
		if p.distance_to(dock) < CLEAR_DOCK:
			return false
	for id: StringName in FleetPlan.ROUTES:
		if river and id == &"row":
			continue                       # der Fluss ist schmal, das Ruderboot weicht aus
		var way := FleetPlan.route(id)
		if way.at(way.nearest(p)).distance_to(p) < CLEAR_ROUTE:
			return false
	return true


## Rundherum Wasser, damit ein Boot daneben Platz hat
static func _roomy(p: Vector2, depth: Callable) -> bool:
	for i in 6:
		var q := p + Vector2.from_angle(TAU * i / 6.0) * 7.0
		if float(depth.call(q.x, q.y)) < 0.9:
			return false
	return true


## Stelle, in der dieser Punkt liegt, sonst {}
static func spot_at(list: Array[Dictionary], p: Vector2) -> Dictionary:
	for s in list:
		if p.distance_to(s.pos) <= RADIUS:
			return s
	return {}


## Glück dieses Wurfs. dry: Fänge seit dem letzten Rare oder besser
static func luck(spot: Dictionary, hour: float, rain: float, dry: int) -> float:
	var out := 0.0
	if not spot.is_empty():
		out += SHINY_LUCK if bool(spot.shiny) else SPOT_LUCK
	if absf(hour - 6.5) < 1.6 or absf(hour - 20.5) < 1.6:
		out += DUSK_LUCK
	out += RAIN_LUCK * clampf(rain, 0.0, 1.0)
	return out + minf(maxi(dry - PITY_FROM + 1, 0) * PITY, PITY_MAX)


## Was anbeißt. where: {depth, hour, rain, river, pier, luck, legends}
static func draw(list: Array, where: Dictionary, rng: RandomNumberGenerator) -> FishData:
	var tier := FishRarity.pick(FishRarity.weights(where.luck, where.pier, where.legends), rng.randf())
	while tier >= 0:
		var pool: Array[FishData] = []
		var odds := PackedFloat32Array()
		for f: FishData in list:
			if f.rarity == tier:
				var w := taste(f, where)
				if w > 0.0:
					pool.append(f)
					odds.append(w)
		if not pool.is_empty():
			return pool[FishRarity.pick(odds, rng.randf())]
		tier -= 1                           # hier steht keiner dieser Stufe: eine darunter
	return null


## Wie gern dieser Fisch hier und jetzt beißt, 0 = gar nicht
static func taste(f: FishData, where: Dictionary) -> float:
	if where.pier and not f.pier:
		return 0.0
	if float(where.depth) < f.depth.x:
		return 0.0
	var out := 1.0 if float(where.depth) <= f.depth.y else 0.25
	if not f.is_up(where.hour):
		out *= 0.2
	out *= lerpf(1.0, f.rain, clampf(where.rain, 0.0, 1.0))
	if where.river:
		out *= f.river
	return out * (0.35 if f.junk else 1.0)


## Gewicht würfeln: meist mittlere, selten Brocken
static func weigh(f: FishData, rng: RandomNumberGenerator) -> float:
	return snappedf(lerpf(f.kg.x, f.kg.y, pow(rng.randf(), 1.5)), 0.1)


## s bis zum Biss
static func wait(spot: Dictionary, rng: RandomNumberGenerator) -> float:
	return rng.randf_range(WAIT.x, WAIT.y) * (WAIT_SPOT if not spot.is_empty() else 1.0)
