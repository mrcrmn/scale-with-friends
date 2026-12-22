class_name SignPlan
extends RefCounted
## Verkehrszeichen ohne Nodes: Jedes Schild folgt aus einer Regel über Kreuzungen, Tempo, Kurven und
## Höhenprofil und steht rechts vom Fahrer, dem es gilt. Gleich auf Host und Gast. Gebaut werden sie
## von world/road_signs.gd.
##
## Reihenfolge bei Platzmangel (prio): Vorfahrt, Tempo, Ortsschild und Überweg, Gefahr, Wegweiser, Witz.
## Zwei Schilder, die an dieselbe Stelle gehören, teilen sich einen Pfosten.

const TOWN_EDGE := 0.45            ## Abstand vom Fahrbahnrand: im Ort an der Bordsteinkante …
const COUNTRY_EDGE := 1.35         ## … auf dem Land hinter Leitpfosten und Leitplanke
const APART := 12.0                ## so weit stehen zwei Pfosten einer Richtung mindestens auseinander
const REPEAT := 70.0               ## dasselbe Schild frühestens nach dieser Strecke wieder
const CURVE_AHEAD := 45.0
const CURVE_RADIUS := 60.0
const GRADE_FROM := 0.07
const GRADE_LENGTH := 40.0
const DEER_STEP := 520.0
const BOARD_AT := 70.0             ## Vorwegweiser vor der Kreuzung, auf dem Land weiter weg
const BOARD_COUNTRY := 96.0
const DEAD_END := 400.0            ## längere Sackgassen führen zu einem Ziel, davor steht nichts
const JOKES := 5
const JOKE_GAP := 350.0
const NUDGES: Array[float] = [0.0, 4.0, -4.0, 8.0, -8.0, 13.0, -13.0, 18.0, -18.0, 24.0]

## Zeichen, die allein die Vorfahrt regeln
const PRIORITY: Array[StringName] = [&"priority", &"yield", &"stop", &"right_first", &"signal"]
## Ortsnamen je Gebiet: Name und Zeile darunter
const TOWNS := {
	&"wohngebiet": ["Lower Latency", "Uptime 98.7 %"],
	&"altstadt": ["Old Town", "Legacy since 1284"],
	&"hang_1": ["Old Town", "Legacy since 1284"],
	&"hang_2": ["Old Town", "Legacy since 1284"],
	&"gewerbegebiet": ["Business Park", "Open 9 to 5 nines"],
	&"industrie": ["Industrial Park", "Mind the fans"],
	&"hafen": ["Port Forward", "Harbor, all packets welcome"],
}
const JOKE_TEXTS: Array[String] = [
	"Cloud storage ahead\nBring an umbrella", "Last ping\nfor 2 km", "This sign\nreturns null",
	"Leaving the\nfree tier", "Road work\nETA: two weeks", "Speed enforced\nby cron job", "Scenic route\n(404)",
]

## Ein Pfosten mit einem oder zwei Schildern oder einer Tafel
class Post:
	var road := 0
	var travel := 1                ## Fahrtrichtung, der es gilt (1 = mit der Bogenlänge)
	var s := 0.0
	var pos := Vector2.ZERO
	var dir := Vector2.UP          ## Fahrtrichtung; die Vorderseite zeigt dagegen
	var plates: Array[StringName] = []     ## von oben nach unten
	var text := ""                 ## Prozent oder Aufschrift der Tafel
	var exits: Array = []          ## Vorwegweiser: [{"turn", "names"}] von links nach rechts
	var node := -1                 ## Kreuzung, zu der es gehört
	var arm := -1
	var prio := 0
	var mast := false              ## hängt am Ampelmast

	func is_board() -> bool:
		return plates[0] in [&"town", &"town_end", &"directions", &"joke"]

var ways: WayPlan                  ## Einfahrten und Hauswege: Dort steht kein Schild
var town: TownPlan
var net: RoadNetwork
var plan: JunctionPlan
var posts: Array[Post] = []
var _by_road := {}                 ## [Straße, Richtung] → Pfosten
var _targets: Signposts


func _init(t: TownPlan, places: Array[Dictionary] = [], paths: WayPlan = null) -> void:
	ways = paths if paths else WayPlan.new(t)
	town = t
	net = t.layout.roads
	plan = t.junctions
	if not places.is_empty():
		_targets = Signposts.new(net, places)
	var wishes: Array[Post] = []
	for n in plan.nodes:
		for i in n.arms.size():
			_at_arm(wishes, n, i)
	for ri in net.roads.size():
		for travel: int in [1, -1]:
			_along(wishes, ri, travel)
	var order := {}
	for i in wishes.size():
		order[wishes[i]] = i
	wishes.sort_custom(func(a: Post, b: Post) -> bool: return a.prio < b.prio or (a.prio == b.prio and order[a] < order[b]))
	for w in wishes:
		_try(w)
	_jokes()


func of(plate: StringName) -> Array[Post]:
	return posts.filter(func(p: Post) -> bool: return plate in p.plates)


# --- Regeln an Kreuzungen -----------------------------------------------------------------------------

## Schilder an einem Arm: a = Weg zur Kreuzung hin, davor stehen Vorfahrt und Wegweiser; von ihr weg
## Tempo, Ortsschild, Sackgasse und Belag.
func _at_arm(out: Array[Post], n: JunctionPlan.Crossing, i: int) -> void:
	var a := n.arms[i]
	var town_road: bool = net.roads[a.road].kind == RoadNetwork.TOWN
	var before := func(d: float, plates: Array[StringName], prio: int, text := "") -> Post:
		return _wish(out, a.road, -a.side, a.at(d), plates, prio, text, n.id, i)
	var after := func(d: float, plates: Array[StringName], prio: int, text := "") -> Post:
		return _wish(out, a.road, a.side, a.at(d), plates, prio, text, n.id, i)
	match n.kind:
		JunctionPlan.Kind.PRIORITY:
			if a.rule == JunctionPlan.Rule.MAJOR:
				before.call(minf(a.stop + 17.0, maxf(a.room * 0.5, a.stop + 4.0)), [&"priority"] as Array[StringName], 0)
			else:
				before.call(maxf(a.stop + 0.4, a.corner - 0.3), [&"stop" if a.rule == JunctionPlan.Rule.STOP else &"yield"] as Array[StringName], 0)
		JunctionPlan.Kind.RIGHT_FIRST:
			before.call(minf(a.stop + 16.0, maxf(a.room * 0.5, a.stop + 4.0)), [&"right_first"] as Array[StringName], 0)
		JunctionPlan.Kind.RING:
			before.call(maxf(a.stop + 0.6, a.corner - 0.3), [&"yield", &"roundabout"] as Array[StringName], 0)
		JunctionPlan.Kind.SIGNAL:
			var p: Post = before.call(a.cross.y + 0.45, [&"priority" if a.host else &"yield"] as Array[StringName], 0)
			p.mast = true
			if not town_road:
				before.call(a.stop + 58.0, [&"signal_ahead"] as Array[StringName], 3)
	# Überweg ohne Ampel: je Richtung direkt davor
	if a.cross != Vector2.ZERO and n.kind != JunctionPlan.Kind.SIGNAL:
		before.call(a.cross.y + 0.7, [&"crosswalk"] as Array[StringName], 2)
		after.call(a.cross.x - 0.7, [&"crosswalk"] as Array[StringName], 2)
	if not _town_board(out, n, i):
		_limit_after(after, n, a)
	if n.kind != JunctionPlan.Kind.LINK:
		if a.free == INF and _ends(a) and a.length < DEAD_END:
			after.call(a.leave + 5.0, [&"dead_end"] as Array[StringName], 3)
		if not a.host and net.roads[a.road].get("surface", &"asphalt") == &"gravel":
			after.call(a.leave + 6.0, [&"gravel"] as Array[StringName], 3)
	_directions(before, n, i)


## Tempo nach der Kreuzung, wenn es sich gegenüber dem Weg dorthin ändert.
func _limit_after(after: Callable, n: JunctionPlan.Crossing, a: JunctionPlan.Arm) -> void:
	var v := plan.limit_at(a.road, a.at(a.leave + 6.0))
	var from := -1
	for b in n.arms:
		if b != a and (b.host or n.kind == JunctionPlan.Kind.LINK or from < 0):
			from = plan.limit_at(b.road, b.at(b.stop + 6.0))
	if v != from and from > 0:
		after.call(a.leave + (4.0 if n.kind == JunctionPlan.Kind.LINK else 9.0), [_limit_face(a.road, a.at(a.leave + 6.0), v)] as Array[StringName], 1)
	# Aus der Tempo-30-Zone hinaus
	if not a.host and v == JunctionPlan.V_ZONE and from > v and n.kind == JunctionPlan.Kind.PRIORITY:
		_wish_end_of_zone(after, a)


## Ende der Zone steht auf derselben Höhe wie ihr Anfang, für die Gegenrichtung.
func _wish_end_of_zone(after: Callable, a: JunctionPlan.Arm) -> void:
	var p: Post = after.call(a.leave + 10.0, [&"zone_30_end"] as Array[StringName], 1)
	p.travel = -a.side


func _limit_face(ri: int, s: float, v: int) -> StringName:
	if v == JunctionPlan.V_ZONE and net.roads[ri].kind == RoadNetwork.TOWN:
		return &"zone_30"
	return StringName("limit_%d" % v)


## Führt der Weg ab hier nur noch zu einem Straßenende?
func _ends(a: JunctionPlan.Arm) -> bool:
	for e: Array in plan.marks(a.road):
		if (float(e[0]) - a.s) * a.side > 1.0:
			return false
	return true


## Ortsschild am Übergang vom Land in den Ort, mit dem Tempo darüber; auf der anderen Seite das Ende.
func _town_board(out: Array[Post], n: JunctionPlan.Crossing, i: int) -> bool:
	var a := n.arms[i]
	if net.roads[a.road].kind != RoadNetwork.TOWN or a.length < 40.0:
		return false
	if not n.arms.any(func(b: JunctionPlan.Arm) -> bool: return net.roads[b.road].kind == RoadNetwork.COUNTRY):
		return false
	# Nur am Rand: Führt die Hauptstraße hier schon durch den Ort, ist das kein Ortseingang
	if n.kind != JunctionPlan.Kind.LINK and net.roads[n.host].kind == RoadNetwork.TOWN:
		return false
	var d := a.leave + (3.0 if n.kind == JunctionPlan.Kind.LINK else 11.0)
	var id := _settlement(a.at(minf(d + 60.0, a.length)), a.road)
	if id == &"":
		return false
	_wish(out, a.road, a.side, a.at(d), [&"town", _limit_face(a.road, a.at(d + 6.0), plan.limit_at(a.road, a.at(d + 6.0)))] as Array[StringName], 1, "%s\n%s" % TOWNS[id], n.id, i)
	_wish(out, a.road, -a.side, a.at(d), [&"town_end"] as Array[StringName], 1, TOWNS[id][0], n.id, i)
	return true


## Gebiet mit Ortsnamen, in dem oder vor dem diese Stelle liegt.
func _settlement(s: float, ri: int) -> StringName:
	var p := net.point_at(ri, clampf(s, 0.0, net.roads[ri].length))
	var best := &""
	var near := 130.0
	for id: StringName in TOWNS:
		var f: Dictionary = town.layout.flat(id)
		if f.is_empty():
			continue
		var q := (p - (f.center as Vector2)).abs() - (f.half as Vector2)
		var d := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length()
		if d < near:
			near = d
			best = id
	return best


## Vorwegweiser vor Ampeln, Kreisverkehren und großen Einmündungen.
func _directions(before: Callable, n: JunctionPlan.Crossing, i: int) -> void:
	var a := n.arms[i]
	if _targets == null or n.kind in [JunctionPlan.Kind.LINK, JunctionPlan.Kind.RIGHT_FIRST] or a.room < 95.0 or a.length < 95.0:
		return
	var large := n.kind in [JunctionPlan.Kind.RING, JunctionPlan.Kind.SIGNAL]
	for b in n.arms:
		large = large or (b != a and net.roads[b.road].get("main", false) and net.roads[a.road].get("main", false))
	if not large:
		return
	var ways := []
	for ex in _targets.exits(n.id):
		var b := n.arm(ex.road, ex.sign)
		if b == null or b == a or ex.targets.is_empty():
			continue
		var names := PackedStringArray()
		for t: Dictionary in ex.targets.slice(0, 2):
			names.append(t.name)
		ways.append({"turn": JunctionPlan.turn_name(a, b), "names": names, "angle": JunctionPlan.turn_angle(a, b)})
	if ways.size() < 2:
		return
	ways.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.angle < y.angle)
	var p: Post = before.call(clampf(maxf(BOARD_AT if net.roads[a.road].kind == RoadNetwork.TOWN else BOARD_COUNTRY, a.store + a.taper + 8.0), 40.0, a.room - 20.0), [&"directions"] as Array[StringName], 2)
	p.exits = ways


# --- Regeln entlang der Straße --------------------------------------------------------------------------

func _along(out: Array[Post], ri: int, travel: int) -> void:
	var r: Dictionary = net.roads[ri]
	var length: float = r.length
	var zones: Array = plan.zones[ri].duplicate()
	if travel < 0:
		zones.reverse()
	for i in range(1, zones.size()):
		var s: float = zones[i].from if travel > 0 else zones[i].to
		if not _at_node(ri, s, 6.0):
			_wish(out, ri, travel, s, [_limit_face(ri, s, zones[i].v)] as Array[StringName], 1)
	if r.kind == RoadNetwork.COUNTRY:
		_deer(out, ri, travel)
	if plan.is_loose(ri):
		return
	if r.kind == RoadNetwork.COUNTRY:
		_curves(out, ri, travel)
	_grades(out, ri, travel)
	for sp: Dictionary in r.get("spans", []):
		if absf(float(sp.to) - float(sp.from)) < 24.0:
			continue
		var s: float = (float(sp.from) - 26.0) if travel > 0 else (float(sp.to) + 26.0)
		if s > 4.0 and s < length - 4.0:
			_wish(out, ri, travel, s, [&"tunnel" if sp.kind == &"tunnel" else &"bridge"] as Array[StringName], 3)


func _curves(out: Array[Post], ri: int, travel: int) -> void:
	var list := plan.bends(ri, CURVE_RADIUS)
	if travel < 0:
		list.reverse()
	var i := 0
	while i < list.size():
		var b: Dictionary = list[i]
		var enter: float = b.from if travel > 0 else b.to
		var leave: float = b.to if travel > 0 else b.from
		# In Straßenrichtung positiv = nach rechts; rückwärts gefahren wird daraus eine Linkskurve
		var right := signf(b.turn) * travel > 0.0
		var face := &"curve_right" if right else &"curve_left"
		if i + 1 < list.size():
			var c: Dictionary = list[i + 1]
			var gap := absf((c.from if travel > 0 else c.to) - leave)
			if gap < 45.0 and signf(c.turn) != signf(b.turn):
				face = &"curves_right" if right else &"curves_left"
				i += 1
		_wish(out, ri, travel, enter - travel * CURVE_AHEAD, [face] as Array[StringName], 3)
		i += 1


## Gefälle und Steigung ab 7 % auf mindestens 40 m, mit dem steilsten Wert.
func _grades(out: Array[Post], ri: int, travel: int) -> void:
	const STEP := 5.0
	var length: float = net.roads[ri].length
	var from := -1.0
	var most := 0.0
	var way := 0.0
	var x := 10.0
	while x <= length - 5.0:
		var s := x if travel > 0 else length - x
		var g := (net.height_on(ri, s + travel * 10.0) - net.height_on(ri, s - travel * 10.0)) / 20.0 if x < length - 10.0 else 0.0
		if absf(g) >= GRADE_FROM and (from < 0.0 or signf(g) == way):
			if from < 0.0:
				from = x
				way = signf(g)
				most = 0.0
			most = maxf(most, absf(g))
		elif from >= 0.0:
			if x - from >= GRADE_LENGTH:
				var at := maxf(from - 15.0, 4.0)
				_wish(out, ri, travel, at if travel > 0 else length - at, [&"grade_up" if way > 0.0 else &"grade_down"] as Array[StringName], 3,
					"%d %%" % roundi(most * 100.0))
			from = -1.0
		x += STEP


## Wildwechsel im Wald, weit weg von Häusern.
func _deer(out: Array[Post], ri: int, travel: int) -> void:
	var length: float = net.roads[ri].length
	var s := 150.0
	while s < length - 90.0:
		var at := s if travel > 0 else length - s
		if _is_wild(net.point_at(ri, at)) and not _at_node(ri, at, 40.0):
			_wish(out, ri, travel, at, [&"deer"] as Array[StringName], 5)
			s += DEER_STEP
		else:
			s += 40.0


func _is_wild(p: Vector2) -> bool:
	if town.layout.has_method(&"forest_weight") and float(town.layout.call(&"forest_weight", p.x, p.y)) < 0.4:
		return false
	for l in town.lots:
		if p.distance_squared_to(l.pos) < 90.0 * 90.0:
			return false
	return true


## Ein paar trockene Tafeln auf langen, leeren Strecken.
func _jokes() -> void:
	var spots: Array[Post] = []
	for ri in net.roads.size():
		var r: Dictionary = net.roads[ri]
		if r.kind != RoadNetwork.COUNTRY or r.get("surface", &"asphalt") == &"gravel":
			continue
		var s := 80.0
		while s < float(r.length) - 80.0:
			for travel: int in [1, -1]:
				var free := true
				for p: Post in _by_road.get(Vector2i(ri, travel), []):
					free = free and absf(p.s - s) > 32.0
				if free and not _at_node(ri, s, 60.0):
					var w := Post.new()
					w.road = ri
					w.travel = travel
					w.s = s
					w.prio = 6
					w.plates = [&"joke"]
					spots.append(w)
			s += 24.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var placed: Array[Post] = []
	for i in JOKES:
		for _t in 40:
			if spots.is_empty():
				return
			var w := spots[rng.randi() % spots.size()]
			spots.erase(w)
			var p := net.point_at(w.road, w.s)
			if placed.any(func(o: Post) -> bool: return o.pos.distance_to(p) < JOKE_GAP):
				continue
			w.text = JOKE_TEXTS[i % JOKE_TEXTS.size()]
			if _try(w):
				placed.append(w)
				break


# --- Aufstellen -------------------------------------------------------------------------------------------

func _wish(out: Array[Post], ri: int, travel: int, s: float, plates: Array[StringName], prio: int, text := "", node := -1, arm := -1) -> Post:
	var p := Post.new()
	p.road = ri
	p.travel = travel
	p.s = s
	p.plates = plates
	p.prio = prio
	p.text = text
	p.node = node
	p.arm = arm
	out.append(p)
	return p


func _at_node(ri: int, s: float, margin: float) -> bool:
	for e: Array in plan.marks(ri):
		if absf(float(e[0]) - s) < margin:
			return true
	return plan.near_node(ri, s, margin * 0.5)


## Stellt den Pfosten an die gewünschte Stelle oder ein paar Meter daneben.
func _try(p: Post) -> bool:
	var key := Vector2i(p.road, p.travel)
	var others: Array = _by_road.get(key, [])
	# Dasselbe Schild steht schon in der Nähe
	if p.prio > 0:
		for o: Post in others:
			if absf(o.s - p.s) < REPEAT and p.plates[0] in o.plates and (p.text == o.text or p.text == ""):
				return false
	var wanted := p.s
	# Ein höheres Limit darf nicht schon vorher stehen
	var raises := p.plates[0].begins_with("limit") and plan.limit_at(p.road, clampf(p.s - p.travel * 6.0, 0.0, net.roads[p.road].length)) < String(p.plates[0]).get_slice("_", 1).to_int()
	for step: float in ([0.0] as Array[float] if p.mast else NUDGES):
		p.s = wanted - p.travel * step        # zuerst ein Stück früher
		if raises and step > 0.0:
			continue
		if p.s < 1.0 or p.s > float(net.roads[p.road].length) - 1.0:
			continue
		var near: Post = null
		var blocked := false
		for o: Post in others:
			if absf(o.s - p.s) < (18.0 if p.is_board() or o.is_board() else APART):
				blocked = blocked or near != null
				near = o
		if near:
			if not blocked and p.prio > 0 and _may_share(near, p):
				near.plates.append_array(p.plates)
				near.text = near.text if near.text != "" else p.text
				near.prio = mini(near.prio, p.prio)
				return true
			if p.prio > 0:
				continue
		if _place(p) > 0.3 and p.prio > 0:
			continue                       # steht in einer runden Ecke
		if p.prio == 0 and p.node >= 0 and step == 0.0 or _is_free(p):
			posts.append(p)
			if not _by_road.has(key):
				_by_road[key] = []
			_by_road[key].append(p)
			return true
	return false


## Zwei runde oder dreieckige Zeichen passen übereinander; Vorfahrt und Tafeln stehen allein.
func _may_share(o: Post, p: Post) -> bool:
	return not o.is_board() and not p.is_board() and o.plates.size() == 1 and p.plates.size() == 1 and o.prio > 0 \
		and not (o.text != "" and p.text != "") and not o.mast and not (p.plates[0] in o.plates) \
		and not (o.plates[0].begins_with("limit") and p.plates[0].begins_with("limit")) \
		and not (o.plates[0].begins_with("zone") or p.plates[0].begins_with("zone"))


## Stellt p rechts neben die Fahrbahn; gibt zurück, wie weit es einer runden Ecke ausweichen musste.
func _place(p: Post) -> float:
	p.dir = net.direction_at(p.road, p.s) * p.travel
	var edge := TOWN_EDGE if net.roads[p.road].kind == RoadNetwork.TOWN else COUNTRY_EDGE
	if p.mast:
		edge = TOWN_EDGE
	elif p.is_board() and net.roads[p.road].kind == RoadNetwork.TOWN:
		edge = StreetPlan.WALK + 0.55          # Tafeln stehen hinter dem Gehweg
	elif p.is_board():
		edge += 0.6
	var out := Vector2(-p.dir.y, p.dir.x)
	p.pos = net.point_at(p.road, p.s) + out * (net.half_at(p.road, p.s) + edge)
	# An runden Ecken ist die Fahrbahn breiter
	var more := 0.0
	while more < 5.0 and net.on_patch(p.pos, edge * 0.9):
		more += 0.2
		p.pos += out * 0.2
	return more


func _is_free(p: Post) -> bool:
	if net.on_road(p.pos.x, p.pos.y, 0.25):
		return false
	for sp: Dictionary in net.roads[p.road].get("spans", []):
		if p.s > float(sp.from) - 3.0 and p.s < float(sp.to) + 3.0:
			return false                      # auf Brücken und im Tunnel ist daneben kein Platz
	var room := 1.1 if p.is_board() else 0.4
	for l in town.lots:
		if TownPlan.footprint(l).grow(room).has_point(p.pos):
			return false
	if ways.at(p.pos, 0.6).size() > 0:
		return false                          # Einfahrt, Weg zur Haustür
	var side := signf(ways.left(p.road, p.s).dot(p.pos - net.point_at(p.road, p.s)))
	for d in ways.drops(p.road, side):
		if p.s > d.x - 1.0 and p.s < d.y + 1.0:
			return false
	# Mast mit Straßennamen an der Ecke
	for n in plan.nodes:
		if n.pos.distance_squared_to(p.pos) < 900.0:
			for a in n.arms:
				if not a.host and plan.corner_post(n.id, a.road).distance_to(p.pos) < 1.4:
					return false
	return town.layout.water_weight(p.pos.x, p.pos.y) <= 0.0
