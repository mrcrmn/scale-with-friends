class_name OutdoorPlan
extends RefCounted
## Schauplätze und Fundstücke außerhalb der Stadt, ohne Nodes und testbar. Sucht freie, ausreichend
## ebene Plätze auf der Karte, statt Koordinaten festzuschreiben: entlang der Landstraßen alle
## 120 bis 190 m ein Blickfang, am See Steg, Strand und Angelplatz, abseits der Wege die Kleinigkeiten.
## Fester Seed: Host und Gast finden dieselben Plätze.

enum Land { MEADOW, WOODS, DESERT }

## radius: freie Fläche; slope: größte Steigung; far: größter Abstand zum Fahrbahnrand;
## most: so oft höchstens; was mehrfach darf, wird auf Karten mit mehr Landstraße entsprechend öfter
## gebaut (_most). Reihenfolge = Vorrang, wenn eine Straße durch die Landschaft führt.
const KINDS := {
	&"crater": {"land": [Land.DESERT], "radius": 8.6, "slope": 0.09, "far": 40.0, "most": 1},
	&"caravan": {"land": [Land.DESERT], "radius": 5.0, "slope": 0.06, "far": 24.0, "most": 1},
	&"sunk_rack": {"land": [Land.DESERT], "radius": 3.4, "slope": 0.12, "far": 26.0, "most": 1},
	&"dish": {"land": [Land.DESERT], "radius": 3.4, "slope": 0.12, "far": 45.0, "most": 1},
	&"solar": {"land": [Land.DESERT], "radius": 3.6, "slope": 0.08, "far": 22.0, "most": 1},
	&"bones": {"land": [Land.DESERT], "radius": 3.4, "slope": 0.14, "far": 16.0, "most": 1},
	&"posts": {"land": [Land.DESERT], "radius": 2.6, "slope": 0.18, "far": 8.0, "most": 2},
	&"camp": {"land": [Land.WOODS, Land.MEADOW], "radius": 6.6, "slope": 0.10, "far": 30.0, "most": 1},
	&"henge": {"land": [Land.MEADOW, Land.WOODS], "radius": 7.2, "slope": 0.09, "far": 45.0, "most": 1},
	&"field": {"land": [Land.MEADOW], "radius": 8.0, "slope": 0.13, "far": 22.0, "most": 1},
	&"lookout": {"land": [Land.WOODS, Land.MEADOW], "radius": 2.4, "slope": 0.16, "far": 35.0, "most": 2},
	&"hives": {"land": [Land.MEADOW, Land.WOODS], "radius": 3.6, "slope": 0.12, "far": 18.0, "most": 1},
	&"ring": {"land": [Land.WOODS, Land.MEADOW], "radius": 4.2, "slope": 0.14, "far": 14.0, "most": 1},
	&"picnic": {"land": [Land.MEADOW, Land.WOODS], "radius": 2.6, "slope": 0.12, "far": 14.0, "most": 2},
	&"hay": {"land": [Land.MEADOW], "radius": 6.5, "slope": 0.14, "far": 30.0, "most": 3},
	&"trail": {"land": [Land.WOODS, Land.MEADOW], "radius": 1.4, "slope": 0.42, "far": 3.0, "most": 4},
}
## Versteckte Kleinigkeiten abseits der Straßen; jede genau einmal. Ente, Flaschenpost und Router
## gehören zu ihren Schauplätzen (Entenrunde, Ufer, Pilzring).
const FINDS := {
	&"golden_gpu": {"radius": 1.8, "land": [Land.MEADOW, Land.WOODS]},
	&"backdoor": {"radius": 1.6, "land": [Land.MEADOW, Land.DESERT]},
	&"cutter_stone": {"radius": 1.8, "land": [Land.WOODS, Land.MEADOW]},
	&"alien": {"radius": 3.0, "land": [Land.DESERT, Land.MEADOW]},
	&"gnome": {"radius": 1.2, "land": [Land.MEADOW, Land.WOODS]},
}
const STOP := Vector2(120.0, 190.0)     ## Abstand der Haltepunkte entlang einer Landstraße; bei viel Straße bis 25 % mehr
const SPACING := 40.0                   ## Mindestabstand zwischen zwei Schauplätzen
const TWINS := 260.0                    ## so weit auseinander stehen zwei gleiche Blickfänge
const ROADS := 2300.0                   ## Landstraße (m), für die „most“ gedacht ist
const REACH := 760.0                    ## so weit vom Ursprung; dahinter beginnt das Randgebirge
const CHECKS := 4                       ## so viele teure Prüfungen je Art und Halt, dann kommt die nächste
const CHECKS_STOP := 16                 ## und so viele je Halt
const SHORE_RAYS := 48
const DECK := 0.55                      ## Steg über dem Wasserspiegel

var spots: DecorSpots
var layout: ValleyLayout
## Alles Gefundene: {id, pos, yaw, radius, …}; yaw 0 = Vorderseite nach -Z
var scenes: Array[Dictionary] = []
var _around: Array[Dictionary] = []     ## Schauplätze, die für Abstände zählen; je Halt nur die Nachbarn
var _rng := RandomNumberGenerator.new()
var _count := {}
var _lots := {}                         ## Vector2i → Array[Rect2]
var _more := 1.0                        ## Faktor für alles, was mehrfach stehen darf
var _checks := 0                        ## teure Prüfungen (Gelände abtasten) an diesem Halt


func _init(free_spots: DecorSpots, seed_value := 23) -> void:
	spots = free_spots
	layout = free_spots.layout
	_rng.seed = seed_value
	_around = scenes
	_index_lots()
	_shore()
	_view()
	for id: StringName in [&"dock", &"view"]:
		_guide(first(id))
	_roadside()
	_leftovers()
	_herds()
	_finds()


## Büsche belegen in DecorSpots nichts; für Zelte und Decken müssen sie trotzdem weichen.
static func claim_bushes(free_spots: DecorSpots, nature: NaturePlan) -> void:
	for it in nature.items:
		if it.kind == &"bush":
			free_spots.claim(Vector2(it.pos.x, it.pos.z), 0.7 * float(it.scale))


func first(id: StringName) -> Dictionary:
	for s in scenes:
		if s.id == id:
			return s
	return {}


func of_id(id: StringName) -> Array[Dictionary]:
	return scenes.filter(func(s: Dictionary) -> bool: return s.id == id)


## Drehung, bei der die Vorderseite (-Z) in diese Richtung schaut.
static func facing(dir: Vector2) -> float:
	return atan2(-dir.x, -dir.y)


## Weltpunkt zu einem Punkt im Schauplatz (x nach rechts, y = Z, also negativ nach vorn).
static func local(s: Dictionary, at: Vector2) -> Vector2:
	return Vector2(s.pos) + at.rotated(-float(s.yaw))


## Platz am Ufer in Schauplatz-Koordinaten: back Meter hinter der Wasserlinie bei x. Mit sand höchstens
## bis zum Ende des Sandstreifens. Vector2.INF, wenn es dort keinen trockenen Streifen gibt.
static func ashore(land: ValleyLayout, s: Dictionary, x: float, back: float, sand := true) -> Vector2:
	var found := Vector2.INF
	var line := INF
	var y := -14.0
	while y <= 10.0 and y - line < back + 0.01:
		var p := local(s, Vector2(x, y))
		if land.height(p.x, p.y) < ValleyLayout.WATER_LEVEL + 0.08:
			found = Vector2.INF
			line = INF
		else:
			var c := land.color(p.x, p.y)
			if sand and c.r <= c.g:
				break
			line = minf(line, y)
			found = Vector2(x, y)
		y += 0.5
	return found


# --- Straßenrand ------------------------------------------------------------------------

## Erst alle Haltepunkte sammeln und mischen: sonst wären die Stückzahlen bei den letzten Straßen verbraucht.
func _roadside() -> void:
	var stops: Array[Vector2] = []
	var total := 0.0
	for r: Dictionary in layout.roads.roads:
		if r.kind == RoadNetwork.COUNTRY:
			total += float(r.length)
	_more = clampf(total / ROADS, 1.0, 2.0)
	var gap := STOP * lerpf(1.0, 1.25, _more - 1.0)
	for ri in layout.roads.roads.size():
		var r: Dictionary = layout.roads.roads[ri]
		if r.kind != RoadNetwork.COUNTRY:
			continue
		var s := 60.0
		while s < float(r.length) - 40.0:
			if not _span(ri, s):
				stops.append(Vector2(ri, s))
			s += _rng.randf_range(gap.x, gap.y)
	for i in range(stops.size() - 1, 0, -1):
		var k := _rng.randi_range(0, i)
		var other := stops[k]
		stops[k] = stops[i]
		stops[i] = other
	for it in stops:
		var c := layout.roads.point_at(int(it.x), it.y)
		_around = scenes.filter(func(s: Dictionary) -> bool: return c.distance_squared_to(s.pos) < TWINS * TWINS)
		_stop(int(it.x), it.y)
	_around = scenes


## Darf von dieser Art hier noch etwas stehen?
func _wanted(id: StringName, k: Dictionary) -> bool:
	var most := int(k.most) if int(k.most) == 1 else roundi(float(k.most) * _more)
	if _count.get(id, 0) >= most:
		return false
	return not _around.any(func(s: Dictionary) -> bool: return s.id == id)


## Brücken und Tunnel (gibt es nicht auf jeder Karte) haben keinen Straßenrand.
func _span(ri: int, s: float) -> bool:
	return layout.roads.has_method(&"span_at") and layout.roads.call(&"span_at", ri, s) != &""


func _stop(ri: int, s: float) -> void:
	_checks = 0
	var c := layout.roads.point_at(ri, s)
	var land := land_at(c)
	for id: StringName in KINDS:
		var k: Dictionary = KINDS[id]
		if k.land[0] != land or not _wanted(id, k):
			continue
		if _beside(ri, s, id, k):
			return
	for id: StringName in KINDS:       # nichts Passendes mehr: zweite Wahl
		var k: Dictionary = KINDS[id]
		if k.land.has(land) and k.land[0] != land and _wanted(id, k) and _beside(ri, s, id, k):
			return


func _beside(ri: int, s: float, id: StringName, k: Dictionary) -> bool:
	if _checks >= CHECKS_STOP and id != &"trail":
		return false
	var last := _checks + CHECKS
	var side := 1.0 if _rng.randf() < 0.5 else -1.0
	var near := float(k.radius) + float(layout.roads.roads[ri].half) + 2.5
	for off: float in [0.0, 18.0, -18.0]:
		var at := clampf(s + off, 0.0, float(layout.roads.roads[ri].length))
		var c := layout.roads.point_at(ri, at)
		var n := layout.roads.direction_at(ri, at).orthogonal()
		for part: float in [0.35, 0.0, 1.0]:
			for f: float in [side, -side]:
				if _checks >= last:
					return false
				var p := c + n * f * (near + float(k.far) * part)
				if _fits(p, k) and _seen(c, layout.roads.height_on(ri, at), p):
					_add(id, p, facing(c - p), k.radius)
					return true
	return false


## Frei, trocken, eben genug und nicht in einem Ortsteil.
func _fits(p: Vector2, k: Dictionary, road_gap := 1.5) -> bool:
	if maxf(absf(p.x), absf(p.y)) > REACH or not _open(p) or _crowded(p, k.radius):
		return false
	_checks += 1
	var steep := float(k.get("slope", 0.14))
	return _clear(p, k.radius, road_gap) and slope_at(p, k.radius, steep) <= steep and _grown(p, k)


## Was auf Wiese oder in den Wald gehört, steht nicht auf Sand oder Fels.
func _grown(p: Vector2, k: Dictionary) -> bool:
	if Land.DESERT in k.get("land", []):
		return true
	for q: Vector2 in [p, p + Vector2(k.radius, 0) * 0.8, p - Vector2(k.radius, 0) * 0.8]:
		var c := layout.color(q.x, q.y)
		if c.r > c.g:
			return false
	return true


## Wie DecorSpots.is_free, aber mit Raster für die Parzellen (die Suche fragt oft); shore erlaubt Plätze am Ufer.
func _clear(p: Vector2, radius: float, road_gap: float, shore := false) -> bool:
	if spots.is_taken(p, radius) or layout.roads.on_road(p.x, p.y, radius + road_gap):
		return false
	if not shore and layout.water_weight(p.x, p.y) > 0.01:
		return false
	var box := Rect2(p - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
	for r: Rect2 in _lots.get(_lot_cell(p), []):
		if r.intersects(box):
			return false
	return shore or layout.height(p.x, p.y) > ValleyLayout.WATER_LEVEL + 0.2


## Parzellen und reservierte Flächen samt Abstand, je Rasterzelle in Reichweite.
func _index_lots() -> void:
	var rects: Array[Rect2] = []
	rects.assign(TownPlan.RESERVED)
	for lot in spots.town.lots:
		rects.append(TownPlan.footprint(lot).grow(2.0))
	# Nicht jede Karte hat Freiflächen (OPEN) und abgesteckte Bauplätze (PLOTS) in der Stadtplanung
	var plan := (TownPlan as Script).get_script_constant_map()
	rects.append_array(plan.get("OPEN", []))
	for site: Dictionary in plan.get("PLOTS", []):
		rects.append(Rect2(Vector2(site.center) - Vector2(site.size) * 0.5, site.size).grow(4.0))
	for r in rects:
		var near := r.grow(10.0)
		var a := _lot_cell(near.position)
		var b := _lot_cell(near.end)
		for x in range(a.x, b.x + 1):
			for y in range(a.y, b.y + 1):
				_lots.get_or_add(Vector2i(x, y), []).append(r)


static func _lot_cell(p: Vector2) -> Vector2i:
	return Vector2i((p / 64.0).floor())


## Außerhalb der bebauten Flächen; die Wüste ist zwar eben, aber leer.
func _open(p: Vector2) -> bool:
	var f := layout.flat_at(p.x, p.y)
	return f == &"" or f == &"wueste"


func _crowded(p: Vector2, radius: float) -> bool:
	for s in _around:
		if p.distance_to(s.pos) < SPACING + radius + float(s.radius):
			return true
	return false


## Steigung auf dem Kreis; Buckel in der Mitte zählen mit. Über "enough" bricht die Messung ab.
func slope_at(p: Vector2, radius: float, enough := INF) -> float:
	var lo := INF
	var hi := -INF
	var sum := 0.0
	for i: int in [0, 3, 1, 4, 2, 5]:
		var q := p + Vector2.from_angle(i * TAU / 6.0) * radius
		var h := layout.height(q.x, q.y)
		lo = minf(lo, h)
		hi = maxf(hi, h)
		sum += h
		if hi - lo > enough * 2.0 * radius:
			return (hi - lo) / (2.0 * radius)
	return maxf((hi - lo) / (2.0 * radius), absf(sum / 6.0 - layout.height(p.x, p.y)) * 1.6 / radius)


## Sieht man die Stelle von der Straße aus (Augenhöhe im Van)?
func _seen(from: Vector2, road_y: float, p: Vector2) -> bool:
	var top := layout.height(p.x, p.y) + 1.4
	for t: float in [0.35, 0.7]:
		var q := from.lerp(p, t)
		if layout.height(q.x, q.y) > lerpf(road_y + 1.7, top, t):
			return false
	return true


## Landschaft: Wüste nach Karte, Wald nach Dichte der Bäume ringsum.
func land_at(p: Vector2) -> Land:
	if layout.desert_weight(p.x, p.y) > 0.5:
		return Land.DESERT
	var trees := 0
	for i in 10:
		var q := p + Vector2.from_angle(i * TAU / 5.0 + (0.6 if i >= 5 else 0.0)) * (34.0 if i >= 5 else 20.0)
		if spots.is_taken(q, 4.5):
			trees += 1
	return Land.WOODS if trees >= 3 else Land.MEADOW


func _add(id: StringName, p: Vector2, yaw: float, radius: float, extra := {}) -> Dictionary:
	var s := {"id": id, "pos": p, "yaw": yaw, "radius": radius}
	s.merge(extra)
	scenes.append(s)
	spots.claim(p, radius)
	_count[id] = int(_count.get(id, 0)) + 1
	return s


## Wanderwegweiser an der Landstraße, wo es am nächsten zu diesem Ziel geht.
func _guide(goal: Dictionary) -> void:
	if goal.is_empty():
		return
	var best := {"dist": INF}
	for ri in layout.roads.roads.size():
		if layout.roads.roads[ri].kind == RoadNetwork.COUNTRY:
			var n := layout.roads.nearest_on(ri, goal.pos)
			if n.dist < best.dist and not _span(ri, n.s):
				best = {"dist": n.dist, "s": n.s, "road": ri}
	if not best.has("road"):
		return
	_checks = 0
	for off: float in [0.0, 45.0, -45.0, 90.0, -90.0]:
		var s := float(best.s) + off
		if s > 20.0 and s < float(layout.roads.roads[best.road].length) - 20.0 and not _span(best.road, s):
			if _beside(best.road, s, &"trail", KINDS[&"trail"]):
				return


# --- Abseits ----------------------------------------------------------------------------

## Was an keiner Straße Platz fand, kommt ins Gelände, höchstens 110 m von einer Straße entfernt.
func _leftovers() -> void:
	for id: StringName in KINDS:
		if _count.has(id) or id == &"trail":
			continue
		var k: Dictionary = KINDS[id]
		var p := _search(k, 40, func(q: Vector2, road: float) -> float: return -absf(road - 35.0) if road < 100.0 else -INF, 3)
		if p.is_finite():
			_add(id, p, _look_to_road(p), k.radius)


## Bester von mehreren Zufallsplätzen. score(Punkt, Abstand zur Straße): höher ist besser, -INF = nie.
## enough: nach so vielen Treffern ist Schluss.
func _search(k: Dictionary, tries: int, score: Callable, enough := 3) -> Vector2:
	var best := Vector2.INF
	var top := -INF
	var hits := 0
	var desert: Dictionary = layout.flat(&"wueste")
	var dry: bool = k.land[0] == Land.DESERT and not desert.is_empty()
	for i in tries * 4:
		var p := Vector2(_rng.randf_range(-REACH, REACH), _rng.randf_range(-REACH, REACH))
		if dry:
			var half: Vector2 = desert.half
			p = Vector2(desert.center) + Vector2(_rng.randf_range(-half.x, half.x), _rng.randf_range(-half.y, half.y))
		elif layout.desert_weight(p.x, p.y) > 0.2:
			continue
		var n := layout.roads.nearest(p.x, p.y)
		var v: float = score.call(p, float(n.dist) if n.road >= 0 else 100.0)
		if v <= top or not _fits(p, k):
			continue
		best = p
		top = v
		hits += 1
		if hits >= enough:
			break
	return best


func _look_to_road(p: Vector2) -> float:
	var n := layout.roads.nearest(p.x, p.y)
	if n.road < 0:
		return _rng.randf_range(-PI, PI)
	return facing(layout.roads.point_at(n.road, n.s) - p)


## Fernrohr auf einer natürlichen Kuppe, Blick zum See.
func _view() -> void:
	var k := {"radius": 1.8, "slope": 0.2, "land": [Land.MEADOW]}
	var p := _search(k, 30, func(q: Vector2, road: float) -> float:
		var lake := q.distance_to(ValleyLayout.LAKE.center)
		return layout.height(q.x, q.y) if road > 25.0 and lake > 200.0 and lake < 430.0 else -INF, 4)
	if p.is_finite():
		_add(&"view", p, facing(Vector2(ValleyLayout.LAKE.center) - p), k.radius)


## Rehe: drei Rudel am Waldrand. "away" sind freie Ziele für die Flucht.
func _herds() -> void:
	var k := {"radius": 5.0, "slope": 0.2, "land": [Land.MEADOW]}
	for i in 3:
		var p := _search(k, 30, func(_q: Vector2, road: float) -> float: return -absf(road - 48.0) if road > 28.0 else -INF, 3)
		if not p.is_finite():
			continue
		var away: Array[Vector2] = []
		var turn := _rng.randf() * TAU
		for d in 7:
			var q := p + Vector2.from_angle(turn + d * TAU / 7.0) * 38.0
			if away.size() < 4 and _path_free(p, q):
				away.append(q)
		if away.size() >= 2:
			_add(&"deer", p, _rng.randf_range(-PI, PI), k.radius, {"away": away, "stag": i == 0})


func _path_free(a: Vector2, b: Vector2) -> bool:
	if maxf(absf(b.x), absf(b.y)) > REACH or not _open(b):
		return false
	for i in range(1, 6):
		var q := a.lerp(b, i / 5.0)
		if layout.water_weight(q.x, q.y) > 0.01 or layout.roads.on_road(q.x, q.y, 3.0) or spots.is_taken(q, 1.0):
			return false
	return absf(layout.height(b.x, b.y) - layout.height(a.x, a.y)) < 9.0


func _finds() -> void:
	for id: StringName in FINDS:
		var k := {"radius": FINDS[id].radius, "slope": 0.2, "land": FINDS[id].land}
		var hidden := func(q: Vector2, road: float) -> float:
			if road < 32.0:
				return -INF
			return layout.height(q.x, q.y) if id == &"golden_gpu" else road
		var p := _search(k, 40, hidden, 4)
		if p.is_finite():
			_add(id, p, _look_to_road(p), k.radius, {"find": true})


# --- Seeufer ----------------------------------------------------------------------------

## Uferlinie des Sees per Strahlen aus seiner Mitte: {pos, out (Richtung an Land), road, depth, rise}.
func shoreline() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var c: Vector2 = ValleyLayout.LAKE.center
	var r: Vector2 = ValleyLayout.LAKE.radius
	for i in SHORE_RAYS:
		var ray := Vector2.from_angle(i * TAU / SHORE_RAYS) * r
		var a := 0.45
		var b := 1.05
		if layout.height(c.x + ray.x * b, c.y + ray.y * b) < ValleyLayout.WATER_LEVEL:
			continue                    # hier läuft Wasser aus dem See heraus
		for step in 9:
			var m := (a + b) * 0.5
			if layout.height(c.x + ray.x * m, c.y + ray.y * m) < ValleyLayout.WATER_LEVEL:
				a = m
			else:
				b = m
		var p := c + ray * b
		if layout.river_weight(p.x, p.y) > 0.02 or layout.basin_weight(p.x, p.y) > 0.0 or not _open(p):
			continue
		var land := (ray / (r * r)).normalized()      # Normale der Ellipse
		var sea := p - land * 14.0
		var dry := p + land * 9.0
		if layout.basin_weight(sea.x, sea.y) > 0.0 or layout.river_weight(sea.x, sea.y) > 0.02:
			continue
		var n := layout.roads.nearest(p.x, p.y)
		out.append({"pos": p, "out": land, "road": float(n.dist) if n.road >= 0 else 150.0,
			"depth": ValleyLayout.WATER_LEVEL - layout.height(sea.x, sea.y),
			"rise": layout.height(dry.x, dry.y) - ValleyLayout.WATER_LEVEL})
	return out


func _shore() -> void:
	var rim := shoreline()
	if rim.is_empty():
		return
	var used: Array[Vector2] = []
	# Steg: nahe der Straße, bald tief genug
	var pier := _pick(rim, used, 3.0, func(q: Dictionary) -> float:
		return -float(q.road) - 40.0 * maxf(0.0, 1.2 - float(q.depth)) if float(q.depth) > 0.7 else -INF)
	if not pier.is_empty():
		var into: Vector2 = -Vector2(pier.out)
		var from := _at_height(pier.pos, pier.out, ValleyLayout.WATER_LEVEL + DECK)
		var parts := 3
		while parts < 9:
			var tip := from + into * (2.5 * parts)
			if ValleyLayout.WATER_LEVEL - layout.height(tip.x, tip.y) > 1.3:
				break
			parts += 1
		_add(&"dock", from, facing(into), 3.0, {"parts": parts})
		_claim_line(from, into, 2.5 * parts + 4.0)
		_ducks(from + into * (2.5 * parts + 16.0), into, false)
	# Strand: flach und breit
	var beach := _pick(rim, used, 7.0, func(q: Dictionary) -> float: return -float(q.rise) * 30.0 - maxf(float(q.road) - 25.0, 0.0) * 0.6)
	if not beach.is_empty():
		var into: Vector2 = -Vector2(beach.out)
		_add(&"beach", Vector2(beach.pos) - into * 5.0, facing(into), 8.0)
		var raft := _deep_point(beach.pos, into, 1.4, 34.0)
		if raft.is_finite():
			_add(&"raft", raft, facing(-into), 2.0)
	var fishing := _pick(rim, used, 2.0, func(q: Dictionary) -> float: return -absf(float(q.road) - 45.0) - float(q.rise) * 6.0)
	if not fishing.is_empty():
		var into: Vector2 = -Vector2(fishing.out)
		_add(&"fishing", _at_height(fishing.pos, fishing.out, ValleyLayout.WATER_LEVEL + 0.32), facing(into), 2.2)
	# Flaschenpost: so weit weg von jeder Straße wie möglich
	var bottle := _pick(rim, used, 1.0, func(q: Dictionary) -> float: return float(q.road))
	if not bottle.is_empty():
		var out: Vector2 = bottle.out
		_add(&"bottle", _at_height(bottle.pos, out, ValleyLayout.WATER_LEVEL + 0.25), facing(-out), 1.0, {"find": true})
		_ducks(Vector2(bottle.pos) - out * 30.0, -out, true)


## Bester Uferpunkt mit Platz an Land; hält Abstand zu den schon vergebenen.
func _pick(rim: Array[Dictionary], used: Array[Vector2], radius: float, score: Callable) -> Dictionary:
	var best := {}
	var top := -INF
	for q in rim:
		var v: float = score.call(q)
		if v <= top or used.any(func(u: Vector2) -> bool: return u.distance_to(q.pos) < SPACING):
			continue
		if not _clear(Vector2(q.pos) + Vector2(q.out) * (radius * 0.6), radius, 1.5, true):
			continue
		best = q
		top = v
	if not best.is_empty():
		used.append(best.pos)
	return best


## Vom Ufer landeinwärts, bis das Gelände diese Höhe hat.
func _at_height(shore: Vector2, out: Vector2, y: float) -> Vector2:
	var a := 0.0
	var b := 14.0
	for i in 8:
		var m := (a + b) * 0.5
		var q := shore + out * m
		if layout.height(q.x, q.y) < y:
			a = m
		else:
			b = m
	return shore + out * b


func _deep_point(from: Vector2, into: Vector2, depth: float, far: float) -> Vector2:
	var d := 12.0
	while d <= far:
		var q := from + into * d
		if ValleyLayout.WATER_LEVEL - layout.height(q.x, q.y) >= depth:
			return q
		d += 4.0
	return Vector2.INF


func _claim_line(from: Vector2, dir: Vector2, length: float) -> void:
	var d := 0.0
	while d < length:
		spots.claim(from + dir * d, 2.0)
		d += 3.0


## Entenrunde: Mitte der Bahn, auf ganzer Länge schwimmtief; rückt sonst weiter hinaus.
func _ducks(from: Vector2, into: Vector2, odd: bool) -> void:
	for i in 6:
		var c := from + into * (i * 6.0)
		var ok := true
		for a in 8:
			var q := c + Vector2.from_angle(a * TAU / 8.0) * 10.0
			ok = ok and ValleyLayout.WATER_LEVEL - layout.height(q.x, q.y) > 0.6
		if ok:
			_add(&"ducks", c, 0.0, 10.0, {"odd": odd})
			return
