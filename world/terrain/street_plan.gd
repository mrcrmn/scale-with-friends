class_name StreetPlan
extends RefCounted
## Was entlang der Straßen steht, ohne Nodes und reproduzierbar (gleicher Seed = gleiche Straße
## bei allen Spielern): im Ort Laternen, Bäume, Vorgärten mit Zaun oder Hecke, Briefkästen,
## Mülltonnen, Hydranten, Bänke, Kübel und Schachtdeckel, auf dem Land Leitpfosten und dort
## Leitplanken, wo es neben der Straße abwärts oder ins Wasser geht. Frei bleiben Fahrbahnen,
## Kreuzungen, Auffahrten und Wege (GroundPlan), Hallentore und der Händler.
##
## Querschnitt im Ort ab Fahrbahnrand (Meter): Bordstein bis 0,25, Gehweg bis 1,75, Grünstreifen
## mit Bäumen, Gartenzaun bei 3,1, Häuser ab 6.
##
## items: Eintrag für Instances ({"piece", "color", "pos", "yaw", "scale"} oder {"piece", "color", "xf"}), dazu
## "kind" (was es ist) und "form" (welche Ausführung): Zum Schluss sucht Variants für jedes Teil eine
## Ausführung aus data/variants/ aus, passend zur Umgebung und anders als bei den Nachbarn
## solids: Kollision ({"xf" (Mitte), "size"} Kasten oder {"xf", "radius", "height"} Zylinder)

const SEED := 4242
const SIGHT: Array[float] = [10.0, 18.0]   ## so weit davor sieht der Fahrer ein Schild frei
const SIGHT_CLEAR := 0.35
const CURB := 0.25
const WALK := 1.75               ## Außenkante des Gehwegs
const LAMP_AT := 0.62
const TREE_AT := 2.4
const FENCE_AT := 3.1
const SPAN_SIDE := 4.0          ## so weit neben Bauwerken steht nichts
const NARROW := 4.5             ## näher am Haus liegt die Straße nur in Gassen (Altstadt)
const LAMP_STEP := 27.0
const TREE_STEP := 10.0
const TREE_ROOM := 2.6           ## so viel Abstand zur Hauswand braucht eine ausladende Krone
const SLIM_ROOM := 1.25          ## und eine schmale; in engeren Gassen steht gar kein Baum
const POST_STEP := 25.0          ## Leitpfosten
const RAIL := 4.0                ## Länge eines Leitplankenstücks
const RAIL_AT := 0.85
const RAIL_MIN := 4              ## so viele Stücke am Stück, sonst lohnt es nicht
const DROP := 2.0                ## so tief geht es neben einer Leitplanke hinunter
const JUNCTION_CLEAR := 7.0      ## ab Rand der Kreuzung

## Garage mit Vorgarten, Hof der Halle und Händler (der Grünstreifen vor dem Garten zählt nicht dazu)
const PLOTS: Array[Rect2] = [Rect2(-14.0, -8.0, 30.0, 20.5), TownPlan.RESERVED[1], TownPlan.RESERVED[2], TownPlan.RESERVED[3],
	TownPlan.BAR_LOT, TownPlan.CURLING_LOT, TownPlan.STACK_LOT]
## Platz vor der Garage: Hier schwenkt der Van ein und aus, und man sieht die Schilder im Vorgarten.
const TURN := Rect2(-12.0, 4.0, 19.0, 24.0)

const TREES: Array[StringName] = [&"tree_round", &"tree_round_b"]
const FENCES: Array[Color] = [Color("fbf8f2"), Color("f3e3c7"), Color("c9d9ea"), Color("e6d3c0")]
const HEDGES: Array[Color] = [Color("8fc49a"), Color("9fd4a8"), Color("86bd8c")]
const BOXES: Array[Color] = [Color("8ec5e8"), Color("ffb4a2"), Color("c7b8ea"), Color("f7d774"), Color("9ad0c2")]
## Tonnen: Rest, Papier, Bio, Wertstoff
const BINS: Array[Color] = [Color("7c7a90"), Color("8fb6dc"), Color("b58f6d"), Color("f0cf7a")]

var layout: ValleyLayout
var net: RoadNetwork
var town: TownPlan
var ground: GroundPlan
var items: Array[Dictionary] = []
var solids: Array[Dictionary] = []
var lamps: Array[Vector3] = []   ## Leuchtpunkt jeder Laterne
var posts: Array[Vector3] = []   ## Verkehrszeichen und Ampeln (x, z, Radius), stehen schon
var _rng := RandomNumberGenerator.new()
var _taken := {}                 ## Zelle (16 m) → Kreise {"p", "r"}
var _garden_at := Vector2.ZERO   ## Garten, zu dem Zaun oder Hecke gerade gehören


func _init(plan: TownPlan, ground_plan: GroundPlan = null, seed_value := SEED, signs: SignPlan = null) -> void:
	town = plan
	ground = ground_plan if ground_plan else GroundPlan.new(plan)
	layout = plan.layout
	net = layout.roads
	_rng.seed = seed_value
	WorldBake.plan("street", self, [&"items", &"solids", &"lamps", &"posts"], _place_all.bind(signs, seed_value))


func _place_all(signs: SignPlan, seed_value: int) -> void:
	for s in town.signals.stands:
		posts.append(Vector3(s.pos.x, s.pos.y, 0.7 if s.part == SignalPlan.Part.CABINET else 0.35))
	if signs:
		for p in signs.posts:
			posts.append(Vector3(p.pos.x, p.pos.y, 1.3 if p.is_board() else 0.35))
			for q in _sight(p):
				_claim(q, SIGHT_CLEAR)
	for p in posts:
		_claim(Vector2(p.x, p.y), p.z)
	for t in Landmarks.taken(town):       # Parklaternen, Bänke und Schilder der Wahrzeichen
		_claim(Vector2(t.x, t.y), t.z)
	_garage_hedge()
	for lot in town.lots:
		BuildPulse.beat()
		match lot.kind:
			&"house":
				_garden(lot)
			&"office", &"cafe":
				_entrance(lot)
			&"warehouse", &"factory":
				_block_gate(lot)
			&"store":
				for out: float in [1.0, 3.0, 5.0, 7.0]:
					_claim(_before(lot, door_x(lot), out), 2.2)
	for ri in net.roads.size():
		BuildPulse.beat()
		if net.roads[ri].kind == RoadNetwork.TOWN:
			_street(ri)
		else:
			_country(ri)
	_dress(seed_value)


## Alle Ausführungen eines Teils, z. B. jeden Zaun mit of_piece(&"fence").
func of_piece(piece: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for it in items:
		if it.kind == piece:
			out.append(it)
	return out


## Darf hier etwas stehen? Fahrbahnen, Zufahrten und Gebäude bleiben immer frei.
func is_clear(p: Vector2, margin := 0.2) -> bool:
	var near := net.nearest(p.x, p.y)
	if near.road >= 0:
		var beside: float = near.dist - net.half_at(near.road, near.s)
		if beside <= margin:
			return false
		# Brücke, Staumauer, Tunnel und Mole bringen ihr Geländer selbst mit
		if beside < SPAN_SIDE and ground.ways.to_structure(near.road, near.s) < 0.0:
			return false
	if net.on_patch(p, margin) or TURN.has_point(p) or TownPlan.JUMP.grow(margin).has_point(p):
		return false
	for r in PLOTS:
		if r.grow(margin).has_point(p):
			return false
	if not ground.ways.at(p, margin + 0.15).is_empty():
		return false
	for l in town.lots:
		if TownPlan.footprint(l).grow(margin).has_point(p):
			return false
	return true


# --- Ausführungen ---------------------------------------------------------------------------

## Sucht für jedes Teil eine Ausführung. Bäume folgen eigenen Familien, Zaun und Hecke haben je Garten
## einen Stil, der dann von Stück zu Stück den Zustand wechselt.
func _dress(seed_value: int) -> void:
	var variants := Variants.new(seed_value)
	var styles := {}                 # Garten und Teil → {"form", "color"}
	var lamp := 0
	for it in items:
		it.kind = it.piece
		var spot := Instances.place(it).origin
		var place := Variants.place_at(layout, Vector2(spot.x, spot.z))
		if it.get("slim", false):
			it.kind = &"tree_round"
			variants.dress(it, &"street_tree_slim", place)
			continue
		match it.kind:
			&"tree_round", &"tree_round_b":
				it.kind = &"tree_round"
				variants.dress(it, &"street_tree", place)
			&"fence", &"fence_post", &"hedge":
				var kind := &"hedge_kind" if it.kind == &"hedge" else &"fence_kind"
				var key := [it.garden, kind]
				if not styles.has(key):
					styles[key] = variants.pick(kind, it.garden, place)
				var style: VariantForm = styles[key].form
				it.color = styles[key].color
				if it.kind == &"fence_post":
					it.piece = style.tail
					continue
				variants.dress(it, style.piece, place)
				if style.level:
					var b: Basis = it.xf.basis
					it.xf.basis = Basis(b.x, b.y.normalized(), b.z)
			_:
				variants.dress(it, it.kind, place)
				if it.kind == &"lamp":
					lamps[lamp] = it.pos + Basis(Vector3.UP, it.yaw) * it.form.light
					lamp += 1


# --- Merken und Ablegen -----------------------------------------------------------------

func _pick(list: Array) -> Variant:
	return list[_rng.randi() % list.size()]


func _claim(p: Vector2, r: float) -> void:
	var key := Vector2i((p / 16.0).floor())
	if not _taken.has(key):
		_taken[key] = []
	_taken[key].append({"p": p, "r": r})


## Blick des Fahrers auf ein Schild: Dort steht keine Laterne und kein Baum davor.
func _sight(p: SignPlan.Post) -> PackedVector2Array:
	var out := PackedVector2Array()
	for far in SIGHT:
		var s := clampf(p.s - p.travel * far, 0.0, net.roads[p.road].length)
		var ahead := net.direction_at(p.road, s) * p.travel
		var eye := net.point_at(p.road, s) + Vector2(-ahead.y, ahead.x) * float(net.roads[p.road].half) * 0.5
		for i in range(1, int(far)):
			out.append(p.pos.lerp(eye, i / far))
	return out


func _free(p: Vector2, r: float) -> bool:
	if not is_clear(p):
		return false
	var key := Vector2i((p / 16.0).floor())
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for t: Dictionary in _taken.get(key + Vector2i(dx, dz), []):
				if p.distance_to(t.p) < r + float(t.r):
					return false
	return true


## Abstand zur nächsten Hauswand.
func _wall_room(p: Vector2) -> float:
	var room := INF
	for lot in town.lots:
		var r := TownPlan.footprint(lot)
		room = minf(room, p.distance_to(p.clamp(r.position, r.end)))
	return room


func _ground(p: Vector2) -> Vector3:
	return Vector3(p.x, layout.height(p.x, p.y), p.y)


func _put(piece: StringName, p: Vector2, yaw: float, color := Color.WHITE, s := 1.0) -> void:
	items.append({"piece": piece, "pos": _ground(p), "yaw": yaw, "scale": s, "color": color})


func _box(p: Vector2, yaw: float, size: Vector3) -> void:
	solids.append({"xf": Transform3D(Basis(Vector3.UP, yaw), _ground(p) + Vector3(0, size.y * 0.5, 0)), "size": size})


func _pole(p: Vector2, radius: float, height: float) -> void:
	solids.append({"xf": Transform3D(Basis(), _ground(p) + Vector3(0, height * 0.5, 0)), "radius": radius, "height": height})


# --- Vorgärten und Eingänge ---------------------------------------------------------------

## Punkt vor einem Gebäude: x entlang der Vorderseite, out = Abstand davor.
static func _before(lot: Dictionary, x: float, out: float) -> Vector2:
	var front := TownPlan.front(lot)
	var right := Vector2(front.y, -front.x)
	return Vector2(lot.pos) + front * (float(lot.size.y) * 0.5 + out) + right * x


## Mitte der Haustür entlang der Vorderseite (Modul n/2, wie Scenery sie baut).
static func door_x(lot: Dictionary) -> float:
	if lot.kind == &"store":                    # Schiebetür in der Mitte der Fassade
		return 0.0
	var n := int(float(lot.size.x) / TownPlan.MODULE)
	return -float(lot.size.x) * 0.5 + TownPlan.MODULE * (n / 2 + 0.5)


func _garden(lot: Dictionary) -> void:
	var yaw: float = lot.yaw
	var door := door_x(lot)
	var half := float(lot.size.x) * 0.5 + 1.4
	_garden_at = lot.pos
	var road := ground.ways.reach(_before(lot, door, 0.0), TownPlan.front(lot), 30.0)
	var edge: float = road.dist if not road.is_empty() else TownPlan.SETBACK
	if edge < NARROW:            # in engen Gassen gibt es keinen Vorgarten
		return
	# Briefkasten neben dem Weg zur Tür, zur Straße gedreht
	var side := 1.0 if _rng.randf() < 0.5 else -1.0
	var box := _before(lot, door + side * 1.15, edge - 2.2)
	if _free(box, 0.2):
		_put(&"mailbox", box, yaw + _rng.randf_range(-0.08, 0.08), _pick(BOXES))
		_box(box, yaw, Vector3(0.3, 1.25, 0.45))
		_claim(box, 0.5)
	# Tonnen an der Hauswand
	var gable := (1.0 if _rng.randf() < 0.5 else -1.0) * (float(lot.size.x) * 0.5 + 0.45)
	var first := _rng.randi() % BINS.size()
	for i in _rng.randi_range(1, 3):
		var at := _before(lot, gable, -1.0 - i * 0.78)
		if is_clear(at, 0.1):
			_put(&"bin", at, yaw + signf(gable) * PI * 0.5 + _rng.randf_range(-0.1, 0.1), BINS[(first + i) % BINS.size()])
			_box(at, yaw, Vector3(0.75, 1.05, 0.65))
	# Einfassung: Zaun, Hecke oder offener Rasen
	var style := _rng.randf()
	var line := edge - FENCE_AT
	if style > 0.8:
		return
	var piece := &"fence" if style < 0.45 else &"hedge"
	var color: Color = _pick(FENCES if piece == &"fence" else HEDGES)
	# Neben einer Auffahrt endet er vor ihr
	var left := _until_clear(lot, -half, line)
	var right := _until_clear(lot, half, line)
	var gate := _gate_half(lot, line)
	_run(piece, _before(lot, left, line), _before(lot, door - gate, line), color)
	_run(piece, _before(lot, door + gate, line), _before(lot, right, line), color)
	_run(piece, _before(lot, right, line), _before(lot, right, -0.6 if absf(right) == half else 0.3), color)
	_run(piece, _before(lot, left, -0.6 if absf(left) == half else 0.3), _before(lot, left, line), color)


## Halbe Lücke im Zaun vor der Haustür. Steht dort eine Veranda, die bis über die Zaunlinie reicht,
## endet der Zaun links und rechts an ihr.
func _gate_half(lot: Dictionary, line: float) -> float:
	var porch: Vector2 = FacadePlan.FOOTING[&"porch"]
	var facade := StoryPlan.of(town).facades.get(lot.id) as FacadePlan
	return porch.x * 0.5 + 0.1 if facade and facade.has(&"porch") and line < porch.y + 0.15 else 0.85


## Rückt x entlang der Vorderseite zur Tür hin, bis dort Platz für den Zaun ist.
func _until_clear(lot: Dictionary, x: float, out: float) -> float:
	while absf(x) > 2.0 and not (is_clear(_before(lot, x, out), 0.35) and is_clear(_before(lot, x, out * 0.4), 0.35)):
		x -= signf(x) * 0.2
	return x


## Gerade Reihe aus Zaun- oder Heckenstücken von a nach b, passend gestreckt.
func _run(piece: StringName, a: Vector2, b: Vector2, color: Color) -> void:
	var length := a.distance_to(b)
	var step := 2.0 if piece == &"fence" else 1.3
	if length < step * 0.5:
		return
	var n := maxi(1, roundi(length / step))
	var dir := (b - a) / length
	var yaw := atan2(-dir.y, dir.x)
	for i in n:
		if not is_clear(a.lerp(b, (i + 0.5) / n), 0.3):
			return
	for i in n:
		var p := a.lerp(b, (i + 0.5) / n)
		var turn := yaw
		if piece == &"hedge" and _rng.randf() < 0.5:
			turn += PI       # Hecke wirkt so weniger gestempelt
		var stretch := Vector3(length / n / step, _rng.randf_range(0.92, 1.06) if piece == &"hedge" else 1.0, 1.0)
		items.append({"piece": piece, "color": color, "garden": _garden_at, "xf": Transform3D(Basis(Vector3.UP, turn).scaled_local(stretch), _ground(p))})
	if piece == &"fence":
		_put(&"fence_post", b, yaw, color)
		items[-1].garden = _garden_at
	_box((a + b) * 0.5, yaw, Vector3(length, 0.9, 0.12 if piece == &"fence" else 0.6))


## Zwei Kübel neben der Eingangstür von Büro und Café.
func _entrance(lot: Dictionary) -> void:
	for s: float in [-1.0, 1.0]:
		var p := _before(lot, door_x(lot) + s * 1.5, 0.75)
		_put(&"planter", p, lot.yaw, _pick(TownPlan.CONTAINERS))
		_box(p, lot.yaw, Vector3(0.95, 0.9, 0.95))
	for out: float in [1.0, 3.0, 5.0]:
		_claim(_before(lot, door_x(lot), out), 1.2)


## Vor Hallentoren nichts abstellen (Doppelmodul in der Mitte der Vorderseite).
func _block_gate(lot: Dictionary) -> void:
	for out: float in [1.0, 4.0, 7.0, 10.0]:
		_claim(_before(lot, gate_x(lot), out), 3.4)


static func gate_x(lot: Dictionary) -> float:
	var n := int(float(lot.size.x) / TownPlan.MODULE)
	return -float(lot.size.x) * 0.5 + TownPlan.MODULE * (maxi(0, n / 2 - 1) + 1.0)


## Hecke rechts neben der Garage (ohne Kollision, man kann hindurchlaufen).
func _garage_hedge() -> void:
	for i in 8:
		var p := Vector2(5.05 + i * 1.3, 5.0 + _rng.randf_range(-0.05, 0.05))
		items.append({"piece": &"hedge", "color": HEDGES[0], "garden": Vector2.ZERO, "xf": Transform3D(
			Basis(Vector3.UP, PI * (i % 2)).scaled_local(Vector3(1.0, _rng.randf_range(1.15, 1.3), 1.15)), _ground(p))})


# --- Ortsstraßen --------------------------------------------------------------------------

## Punkt neben der Straße: side > 0 = links in Fahrtrichtung, out = Abstand vom Fahrbahnrand.
func _beside(ri: int, s: float, side: float, out: float) -> Vector2:
	var d := net.direction_at(ri, s)
	return net.point_at(ri, s) + Vector2(d.y, -d.x) * side * (ground.ways.road_half(ri, s, side) + out)


## Drehung, mit der die Vorderseite (+Z) eines Teils von dieser Seite zur Straße zeigt.
func _facing(ri: int, s: float, side: float) -> float:
	var d := net.direction_at(ri, s)
	var to_road := Vector2(d.y, -d.x) * -side
	return atan2(to_road.x, to_road.y)


## Weit genug weg von allen Kreuzungen (und deren Schildern)?
func _off_junction(ri: int, s: float, clear := JUNCTION_CLEAR) -> bool:
	var p := net.point_at(ri, s)
	for j in net.junctions:
		if j.link:
			# Übergang: Kurz davor steht der Wegweiser
			if ri in j.roads and p.distance_to(j.pos) < 17.0 and p.distance_to(j.pos) > 11.0:
				return false
			continue
		var widest := 0.0
		for r: int in j.roads:
			widest = maxf(widest, net.roads[r].half)
		if p.distance_to(j.pos) < widest + clear:
			return false
	return not town.junctions.near_node(ri, s, 1.0)


func _lamp(ri: int, s: float, side: float, out: float) -> bool:
	var p := _beside(ri, s, side, out)
	if not _off_junction(ri, s) or not _free(p, 0.4):
		return false
	var yaw := _facing(ri, s, side)
	_put(&"lamp", p, yaw)
	_pole(p, 0.1, 4.0)
	_claim(p, 2.6)
	lamps.append(_ground(p) + Vector3(sin(yaw) * 1.05, 4.0, cos(yaw) * 1.05))
	return true


func _street(ri: int) -> void:
	var length: float = net.roads[ri].length
	# Laternen im Wechsel links und rechts; passt es nicht, ein Stück weiter
	var k := 0
	var s := 9.0
	while s < length - 3.0:
		var side := 1.0 if k % 2 == 0 else -1.0
		for shift: float in [0.0, 2.5, -2.5, 5.0, -5.0]:
			if _lamp(ri, s + shift, side, LAMP_AT):
				break
		k += 1
		s += LAMP_STEP
	_along(ri, 22.0, 88.0, func(at: float, side: float) -> void:
		var p := _beside(ri, at, side, 0.7)
		if _free(p, 0.4):
			_put(&"hydrant", p, _facing(ri, at, side))
			_pole(p, 0.16, 0.75)
			_claim(p, 1.2))
	_along(ri, 34.0, 52.0, func(at: float, side: float) -> void:
		for shift: float in [0.0, 4.0, -4.0, 8.0, -8.0]:
			if _bench(ri, at + shift, side):
				return)
	for m in ground.wear.of_kind(RoadWear.Mark.MANHOLE):
		if int(m.road) == ri:
			var p := net.point_at(ri, m.s) + ground.ways.left(ri, m.s) * float(m.o)
			items.append({"piece": &"manhole", "color": Color.WHITE, "pos": _ground(p) + Vector3(0, WayPlan.ROAD_LIFT + 0.006, 0), "yaw": _rng.randf() * TAU, "scale": 1.0})
	# Straßenbäume auf dem Grünstreifen
	for side: float in [-1.0, 1.0]:
		s = 5.0
		while s < length - 3.0:
			var at := s + _rng.randf_range(-1.6, 1.6)
			var skip := _rng.randf() < 0.28
			var it := {"piece": _pick(TREES), "yaw": _rng.randf() * TAU, "scale": _rng.randf_range(0.68, 0.86), "color": _pick(NaturePlan.LEAVES)}
			if net.roads[ri].id != &"main":
				it.piece = NaturePlan.BIRCH      # die Birch Road ist eine Birkenallee
			s += TREE_STEP
			var p := _beside(ri, at, side, TREE_AT)
			var room := _wall_room(p)
			if skip or room < SLIM_ROOM or not _off_junction(ri, at, 4.0) or not _free(p, 0.9):
				continue
			if room < TREE_ROOM:
				it.slim = true
			it.pos = _ground(p) - Vector3(0, 0.05, 0)
			items.append(it)
			_pole(p, 0.2, 2.4)
			_claim(p, 1.6)


## Ruft put(s, Seite) in Abständen entlang der Straße auf, abwechselnd links und rechts.
func _along(ri: int, first: float, step: float, put: Callable) -> void:
	var s := first
	var side := -1.0
	while s < float(net.roads[ri].length) - 4.0:
		if _off_junction(ri, s):
			put.call(s, side)
		side = -side
		s += step


func _bench(ri: int, s: float, side: float) -> bool:
	var p := _beside(ri, s, side, TREE_AT)
	var q := _beside(ri, s + 1.35, side, TREE_AT)
	if not _off_junction(ri, s) or not _free(p, 1.0) or not _free(q, 0.3):
		return false
	var yaw := _facing(ri, s, side)
	_put(&"bench", p, yaw)
	_box(p, yaw, Vector3(1.5, 0.46, 0.5))
	_put(&"litter", q, yaw)
	_pole(q, 0.22, 0.78)
	_claim(p, 1.3)
	_claim(q, 0.6)
	return true


# --- Landstraßen --------------------------------------------------------------------------

func _country(ri: int) -> void:
	var length: float = net.roads[ri].length
	var railed := {}                    # Seite → besetzte Abschnitte (Vector2 von–bis)
	for side: float in [-1.0, 1.0]:
		railed[side] = _rails(ri, side)
	var s := POST_STEP * 0.5
	while s < length:
		if _off_junction(ri, s):
			for side: float in [-1.0, 1.0]:
				var p := _beside(ri, s, side, RAIL_AT)
				var behind_rail := false
				for span: Vector2 in railed[side]:
					behind_rail = behind_rail or (s > span.x - 2.5 and s < span.y + 2.5)
				if not behind_rail and _free(p, 0.3):
					_put(&"delineator", p, _facing(ri, s, side) + PI * 0.5)
					_claim(p, 0.4)
		s += POST_STEP
	# In Industrie und Hafen brennt nachts auch Licht
	s = 14.0
	var k := 0
	while s < length - 4.0:
		var zone := layout.flat_at(net.point_at(ri, s).x, net.point_at(ri, s).y)
		if zone == &"industrie" or zone == &"hafen":
			_lamp(ri, s, 1.0 if k % 2 == 0 else -1.0, 1.4)
			k += 1
		s += LAMP_STEP * 1.25


## Geht es neben der Straße hier steil hinunter oder ins Wasser?
func _drops(ri: int, s: float, side: float) -> bool:
	var road := net.height_on(ri, s)
	var p := _beside(ri, s, side, 7.0)
	var h := layout.height(p.x, p.y)
	return h < road - DROP or (h < ValleyLayout.WATER_LEVEL and road - h > 0.6)


func _rails(ri: int, side: float) -> Array[Vector2]:
	var spans: Array[Vector2] = []
	var n := int(float(net.roads[ri].length) / RAIL)
	var start := -1
	for i in n + 1:
		var s := (i + 0.5) * RAIL
		var need := i < n and _off_junction(ri, s, 12.0) and _drops(ri, s, side) \
			and _rail_fits(ri, i, side)
		if need and start < 0:
			start = i
		elif not need and start >= 0:
			if i - start >= RAIL_MIN:
				spans.append(Vector2(start * RAIL, i * RAIL))
				_rail(ri, side, start, i)
			start = -1
	return spans


## Anfang, Mitte und Ende des Stücks müssen frei sein, sonst ragt es in eine Kreuzung.
func _rail_fits(ri: int, i: int, side: float) -> bool:
	for k: float in [0.0, 0.5, 1.0]:
		if not is_clear(_beside(ri, (i + k) * RAIL, side, RAIL_AT), 0.3):
			return false
	return true


func _rail(ri: int, side: float, from: int, to: int) -> void:
	for i in range(from, to):
		var a := _rail_point(ri, i * RAIL, side)
		var b := _rail_point(ri, (i + 1) * RAIL, side)
		# x läuft so, dass die Vorderseite (+Z) zur Fahrbahn zeigt
		var x := (b - a) if side > 0.0 else (a - b)
		var xf := _rail_frame((a + b) * 0.5, x)
		items.append({"piece": &"guardrail", "color": Color.WHITE, "xf": Transform3D(xf.basis.scaled_local(Vector3(x.length() / RAIL, 1, 1)), xf.origin)})
		solids.append({"xf": xf.translated_local(Vector3(0, 0.45, -0.02)), "size": Vector3(x.length(), 0.75, 0.14)})
		# Enden: vom Fahrer der Fahrbahnseite aus gesehen rechts (+X) und links (-X)
		var last := i == (to - 1 if side > 0.0 else from)
		var first := i == (from if side > 0.0 else to - 1)
		if last:
			items.append({"piece": &"guardrail_end", "color": Color.WHITE, "xf": xf.translated_local(Vector3(x.length() * 0.5, 0, 0))})
		if first:
			items.append({"piece": &"guardrail_start", "color": Color.WHITE, "xf": xf.translated_local(Vector3(-x.length() * 0.5, 0, 0))})


func _rail_point(ri: int, s: float, side: float) -> Vector3:
	var p := _beside(ri, s, side, RAIL_AT)
	return Vector3(p.x, net.height_on(ri, s) - 0.02, p.y)


static func _rail_frame(origin: Vector3, along: Vector3) -> Transform3D:
	var x := along.normalized()
	var z := x.cross(Vector3.UP).normalized()
	return Transform3D(Basis(x, z.cross(x), z), origin)
