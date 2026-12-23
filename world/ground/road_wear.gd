class_name RoadWear
extends RefCounted
## Die Geschichte jeder Straße, ohne Nodes und reproduzierbar: welcher Belag wo liegt und wie alt er
## ist, wo er wechselt, wo geflickt wurde und wo er kaputt ist. RoadBuilder zeichnet das, der Van
## spürt die Schlaglöcher über dip().
##
## Abschnitt: {"from", "to", "surface", "age" (0–1), "paint" (0 = frische Linien, 1 = fast weg),
## "walk" (Belag des Gehwegs)}
## Spur: {"kind", "road", "s", "o" (quer, > 0 = links in Fahrtrichtung), "size" (halbe Maße quer und
## längs), "yaw", "strength", "seed"}; Schlaglöcher zusätzlich {"p", "angle", "depth", "y"}

enum Mark { PATCH, CRACK, POTHOLE, OIL, SKID, DAMP, TAR, SEAM, GRATE, GHOST, MANHOLE }

## Farbe auf der Straße, für marks.gdshader hinter den Spuren nummeriert
const LINE := 11
const LINE_YELLOW := 12
const SPILL := 13                ## Schotter auf dem Asphalt vor unbefestigten Straßen

const SEED := 911
const TOWN_SECTION := Vector2(38.0, 95.0)      ## Länge eines Abschnitts
const COUNTRY_SECTION := Vector2(70.0, 210.0)
const SEAM_CLEAR := 5.0          ## Nähte liegen nicht vor Kreuzungen und Zebrastreifen
const GRATE_STEP := 31.0
const MANHOLE_STEP := 47.0

const HOLE_DEPTH := Vector2(0.035, 0.065)
const HOLE_SIZE := Vector2(0.28, 0.46)         ## halbe Breite
const HOLE_STEP := Vector2(70.0, 190.0)        ## Abstand zwischen zwei Schlaglöchern
const HOLE_AGE := 0.55           ## nur auf Abschnitten, die so alt sind
const HOLE_JUNCTION := 16.0      ## Abstand zu Kreuzungen
const HOLE_WAY := 7.0            ## Abstand zu Auffahrten von Halle, Händler und Toren
const CELL := 4.0
const HOME_CLEAR := 85.0         ## rund um die Garage ist die Straße heil

var ways: WayPlan
var net: RoadNetwork
var sections: Array[Array] = []  ## je Straße
var marks: Array[Dictionary] = []
var holes: Array[Dictionary] = []
var _cells := {}                 ## Vector2i (CELL) → Array[Schlagloch]
var _rng := RandomNumberGenerator.new()


func _init(plan: WayPlan) -> void:
	ways = plan
	net = plan.net
	for ri in net.roads.size():
		BuildPulse.beat()
		_rng.seed = hash([String(net.roads[ri].id), SEED])
		sections.append(_sections(ri))
	_join_sections()
	for ri in net.roads.size():
		BuildPulse.beat()
		_rng.seed = hash([String(net.roads[ri].id), SEED, 1])
		_seams(ri)
		_grates(ri)
		for sec: Dictionary in sections[ri]:
			_marks(ri, sec)
		_holes(ri)


# --- Abfragen -----------------------------------------------------------------------------------

func section_at(ri: int, s: float) -> Dictionary:
	for sec: Dictionary in sections[ri]:
		if s < float(sec.to):
			return sec
	return sections[ri][-1]


func of_kind(kind: Mark) -> Array[Dictionary]:
	return marks.filter(func(m: Dictionary) -> bool: return m.kind == kind)


## Tiefe unter der Fahrbahn an dieser Stelle (0 = heil). Hängt nur vom Ort ab: Host und Gast fahren
## durch dieselben Löcher.
func dip(p: Vector3) -> float:
	var deep := 0.0
	var at := Vector2(p.x, p.z)
	for h: Dictionary in _cells.get(Vector2i((at / CELL).floor()), []):
		if absf(p.y - float(h.y)) > 1.5:              # andere Ebene (Brücke)
			continue
		var d := (at - Vector2(h.p)).rotated(-float(h.angle)) / Vector2(h.size)
		deep = maxf(deep, bowl(d, h.depth))
	return deep


## Mulde eines Schlaglochs: d ist der Abstand von der Mitte, gemessen in seinen halben Maßen.
static func bowl(d: Vector2, depth: float) -> float:
	return depth * (1.0 - smoothstep(0.25, 1.0, d.length()))


# --- Beläge ---------------------------------------------------------------------------------------

func _sections(ri: int) -> Array:
	var r: Dictionary = net.roads[ri]
	var length: float = r.length
	if r.surface == RoadNetwork.GRAVEL:
		return [{"from": 0.0, "to": length, "surface": &"gravel", "age": 0.5, "paint": 1.0, "walk": &"slabs"}]
	var in_town: bool = r.kind == RoadNetwork.TOWN
	var span := TOWN_SECTION if in_town else COUNTRY_SECTION
	var out: Array = []
	var s := 0.0
	var last := &""
	while s < length:
		var to := s + _rng.randf_range(span.x, span.y)
		if to > length - span.x * 0.6:
			to = length
		else:
			to = _off_mouths(ri, to)
		var surface := _pick_surface(r, last)
		var age := _rng.randf_range(0.05, 0.25)
		match surface:
			&"asphalt_old":
				age = _rng.randf_range(0.4, 0.85)
			&"asphalt_patched":
				age = _rng.randf_range(0.6, 1.0)
			&"cobble", &"brick":
				age = _rng.randf_range(0.3, 0.8)
		out.append({"from": s, "to": to, "surface": surface, "age": age, "paint": clampf(age * 0.75 + _rng.randf_range(-0.1, 0.25), 0.08, 0.92),
			"walk": ([&"slabs", &"slabs", &"slabs", &"pavers"] as Array)[_rng.randi() % 4]})
		last = surface
		s = to
	return out


## Kreuzungen sind in einem Zug asphaltiert: Jede Straße übernimmt dort Belag, Alter und Gehweg der
## Hauptstraße und wechselt erst ein Stück dahinter.
func _join_sections() -> void:
	for j in net.junctions:
		var host: Dictionary = section_at(j.host, net.nearest_on(j.host, j.pos).s)
		if host.surface == RoadNetwork.GRAVEL:
			continue
		for ri: int in j.roads:
			if ri == int(j.host) or sections[ri][0].surface == RoadNetwork.GRAVEL:
				continue
			var length: float = net.roads[ri].length
			var at_start: bool = net.nearest_on(ri, j.pos).s < 1.0
			var cut := _off_mouths(ri, _rng.randf_range(12.0, 24.0) if at_start else length - _rng.randf_range(12.0, 24.0))
			var apron := {"from": 0.0 if at_start else cut, "to": cut if at_start else length, "surface": host.surface, "age": host.age, "paint": host.paint, "walk": host.walk}
			var list: Array = sections[ri].filter(func(sec: Dictionary) -> bool: return sec.to > cut + 3.0 if at_start else sec.from < cut - 3.0)
			if list.is_empty():
				apron.from = 0.0
				apron.to = length
				list.append(apron)
			elif at_start:
				list[0].from = cut
				list.push_front(apron)
			else:
				list[-1].to = cut
				list.push_back(apron)
			sections[ri] = list


## Nie zweimal derselbe Belag nacheinander, sonst sähe man keinen Wechsel.
func _pick_surface(r: Dictionary, last: StringName) -> StringName:
	var list := [[&"asphalt_old", 45], [&"asphalt_patched", 33], [&"asphalt_new", 22]]
	if r.kind == RoadNetwork.TOWN and float(r.width) < 5.6:        # Gassen der Altstadt
		list = [[&"cobble", 70], [&"brick", 18], [&"asphalt_patched", 12]]
	return WayPlan._weighted(list.filter(func(e: Array) -> bool: return e[0] != last), _rng.randf())[0]


## Schiebt eine Naht aus dem Bereich einer Kreuzung heraus.
func _off_mouths(ri: int, s: float) -> float:
	for j in net.junctions:
		if ri not in j.roads:
			continue
		var at: float = net.nearest_on(ri, j.pos).s
		var clear := WayPlan.CORNER + WayPlan.ZEBRA.y + SEAM_CLEAR
		for r: int in j.roads:
			clear = maxf(clear, float(net.roads[r].half) + WayPlan.CORNER + WayPlan.ZEBRA.y + SEAM_CLEAR)
		if absf(s - at) < clear:
			s = at + clear * (1.0 if s >= at else -1.0)
	return clampf(s, 1.0, float(net.roads[ri].length))


# --- Spuren ---------------------------------------------------------------------------------------

func _put(kind: Mark, ri: int, s: float, o: float, size: Vector2, strength: float, yaw := 0.0) -> Dictionary:
	var m := {"kind": kind, "road": ri, "s": s, "o": o, "size": size, "yaw": yaw, "strength": strength, "seed": _rng.randf()}
	marks.append(m)
	return m


## Frei von Kreuzungen und Brücken, gemessen entlang der Straße?
func _open(ri: int, s: float, clear: float) -> bool:
	var r: Dictionary = net.roads[ri]
	if s < clear * 0.5 or s > float(r.length) - clear * 0.5:
		return false
	if ways.to_structure(ri, s) < 3.0:
		return false
	for j in net.junctions:
		if ri in j.roads and absf(s - float(net.nearest_on(ri, j.pos).s)) < clear:
			return false
	return true


func _seams(ri: int) -> void:
	for i in range(1, sections[ri].size()):
		if sections[ri][i].surface == sections[ri][i - 1].surface and absf(float(sections[ri][i].age) - float(sections[ri][i - 1].age)) < 0.05:
			continue
		var s: float = sections[ri][i].from
		var l := ways.road_half(ri, s, 1.0)
		var r := ways.road_half(ri, s, -1.0)
		_put(Mark.SEAM, ri, s, (l - r) * 0.5, Vector2((l + r) * 0.5, 0.14), 1.0)


## Gullys am Bordstein und Schachtdeckel in der Spur.
func _grates(ri: int) -> void:
	var r: Dictionary = net.roads[ri]
	if r.kind != RoadNetwork.TOWN:
		return
	var side := 1.0
	var s := 11.0
	while s < float(r.length) - 4.0:
		if _open(ri, s, 9.0) and not _at_drive(ri, s, side, 1.5):
			_put(Mark.GRATE, ri, s, side * (ways.road_half(ri, s, side) - 0.24), Vector2(0.17, 0.26), 1.0)
		side = -side
		s += GRATE_STEP * 0.5
	s = 13.0
	while s < float(r.length) - 4.0:
		if _open(ri, s, 7.0):
			_put(Mark.MANHOLE, ri, s, side * float(r.half) * 0.46, Vector2(0.62, 0.62), 1.0, _rng.randf_range(-0.2, 0.2))
		side = -side
		s += MANHOLE_STEP


func _at_drive(ri: int, s: float, side: float, clear: float) -> bool:
	for d in ways.drops(ri, side):
		if s > d.x - clear and s < d.y + clear:
			return true
	return false


func _marks(ri: int, sec: Dictionary) -> void:
	if sec.surface not in [&"asphalt_new", &"asphalt_old", &"asphalt_patched"]:
		return
	var half: float = net.roads[ri].half
	var length := float(sec.to) - float(sec.from)
	var age: float = sec.age
	var worn: bool = sec.surface == &"asphalt_patched"
	# Flicken: kleine Rechtecke in der Spur, dazwischen Aufbrüche quer bis zum Rand (Hausanschlüsse)
	for i in roundi(length * (0.075 if worn else 0.022 * age)):
		var s := _rng.randf_range(sec.from + 1.5, sec.to - 1.5)
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		if _rng.randf() < 0.3:
			var size := Vector2(half * _rng.randf_range(0.4, 0.5), _rng.randf_range(0.3, 0.55))
			if _open(ri, s, 8.0):
				_put(Mark.PATCH, ri, s, side * (ways.road_half(ri, s, side) - size.x), size, _rng.randf_range(0.5, 1.0))
		else:
			var size := Vector2(_rng.randf_range(0.35, 0.8), _rng.randf_range(0.5, 1.9))
			_put(Mark.PATCH, ri, s, side * _rng.randf_range(0.5, half - size.x - 0.35), size, _rng.randf_range(0.4, 1.0), _rng.randf_range(-0.05, 0.05))
	# Alte Linien, die beim Überteeren knapp danebenlagen
	if worn or _rng.randf() < 0.3:
		var s: float = sec.from + _rng.randf_range(4.0, 12.0)
		var shift := _rng.randf_range(0.2, 0.42) * (1.0 if _rng.randf() < 0.5 else -1.0)
		var to := minf(sec.to - 2.0, s + _rng.randf_range(18.0, 45.0))
		while s < to:
			if _open(ri, s, 10.0):
				_put(Mark.GHOST, ri, s, shift, Vector2(0.11, 1.05), _rng.randf_range(0.35, 0.7))
			s += 4.5
	if age < 0.35:
		return
	# Längs- und Querrisse, manche mit Bitumen vergossen
	for i in roundi(length * 0.05 * age):
		var s := _rng.randf_range(sec.from + 4.0, sec.to - 4.0)
		var kind := Mark.TAR if _rng.randf() < 0.4 else Mark.CRACK
		if _rng.randf() < 0.45:
			_put(kind, ri, s, 0.0, Vector2(half, 0.4), age, _rng.randf_range(-0.12, 0.12))
		else:
			var along := _rng.randf_range(1.8, 3.6)
			_put(kind, ri, s, _rng.randf_range(-half + 0.6, half - 0.6), Vector2(along, 0.4), age, PI * 0.5 + _rng.randf_range(-0.07, 0.07))
	# Öl, wo Autos stehen, und feuchte Mulden am Rand
	for i in roundi(length / 26.0):
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		var r := _rng.randf_range(0.16, 0.5)
		_put(Mark.OIL, ri, _rng.randf_range(sec.from + 1.0, sec.to - 1.0), side * half * 0.5 + _rng.randf_range(-0.25, 0.25), Vector2(r, r * _rng.randf_range(1.0, 1.7)), _rng.randf_range(0.35, 0.9))
	for i in roundi(length / 48.0 * age):
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		var size := Vector2(_rng.randf_range(0.4, 0.8), _rng.randf_range(0.9, 2.2))
		var s := _rng.randf_range(sec.from + 3.0, sec.to - 3.0)
		_put(Mark.DAMP, ri, s, side * (ways.road_half(ri, s, side) - size.x * 0.8), size, _rng.randf_range(0.4, 0.8))
	# Bremsspuren
	if _rng.randf() < 0.45:
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		var s := _rng.randf_range(sec.from + 8.0, maxf(sec.from + 8.5, sec.to - 8.0))
		for wheel: float in [-0.72, 0.72]:
			_put(Mark.SKID, ri, s + _rng.randf_range(-0.4, 0.4), side * half * 0.5 + wheel, Vector2(0.1, _rng.randf_range(3.0, 5.5)), _rng.randf_range(0.4, 0.8), _rng.randf_range(-0.03, 0.03))


# --- Schlaglöcher -----------------------------------------------------------------------------------

func _holes(ri: int) -> void:
	_rng.seed = hash([String(net.roads[ri].id), SEED, 2])
	var s := _rng.randf_range(HOLE_STEP.x * 0.3, HOLE_STEP.y)
	while s < float(net.roads[ri].length):
		if not may_break(ri, s):                   # weiter, bis der Belag dafür schlecht genug ist
			s += 6.0
			continue
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		var half: float = net.roads[ri].half
		var size := Vector2(_rng.randf_range(HOLE_SIZE.x, HOLE_SIZE.y), 0.0)
		size.y = size.x * _rng.randf_range(1.0, 1.45)
		# In einer Radspur und nie über die ganze Spur: Wer aufpasst, fährt daran vorbei
		var o := side * (half * 0.5 + (0.75 if _rng.randf() < 0.6 else -0.75))
		if absf(o) + size.x < half - 0.2:
			var m := _put(Mark.POTHOLE, ri, s, o, size, 1.0)
			var d := net.direction_at(ri, s)
			m.p = net.point_at(ri, s) + ways.left(ri, s) * o
			m.angle = atan2(d.y, d.x) - PI * 0.5
			m.y = net.height_on(ri, s)
			m.depth = lerpf(HOLE_DEPTH.x, HOLE_DEPTH.y, inverse_lerp(HOLE_SIZE.x, HOLE_SIZE.y, size.x))
			holes.append(m)
			var reach := Vector2.ONE * size.y
			var a := Vector2i(((Vector2(m.p) - reach) / CELL).floor())
			var b := Vector2i(((Vector2(m.p) + reach) / CELL).floor())
			for x in range(a.x, b.x + 1):
				for y in range(a.y, b.y + 1):
					var key := Vector2i(x, y)
					if not _cells.has(key):
						_cells[key] = []
					_cells[key].append(m)
		s += _rng.randf_range(HOLE_STEP.x, HOLE_STEP.y)


## Darf die Fahrbahn hier ein Loch haben? Nie rund um die Garage, an Kreuzungen, auf Brücken und vor
## Zufahrten, und nur auf altem Asphalt.
func may_break(ri: int, s: float) -> bool:
	var sec := section_at(ri, s)
	if float(sec.age) < HOLE_AGE or sec.surface not in [&"asphalt_old", &"asphalt_patched"]:
		return false
	if absf(s - float(sec.from)) < 4.0 or absf(s - float(sec.to)) < 4.0 or not _open(ri, s, HOLE_JUNCTION):
		return false
	var p := net.point_at(ri, s)
	if p.distance_to(Vector2(WayPlan.SITES[0].at)) < HOME_CLEAR:
		return false
	for side: float in [-1.0, 1.0]:
		if _at_drive(ri, s, side, HOLE_WAY):
			return false
	return true
