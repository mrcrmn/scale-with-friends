class_name RoadNetwork
extends RefCounted
## Straßennetz von Valley County ohne Nodes: Straßen als Punktlisten mit Breite. Daraus
## entstehen geglättete Mittellinien, Höhenprofile (folgen dem Gelände sanft und bleiben
## in ebenen Flächen exakt auf deren Höhe), Kreuzungen und Abfragen wie „nächste Straße“.
## ValleyLayout ebnet damit das Gelände unter den Straßen, RoadBuilder baut daraus Meshes.
## Ursprung = Garage, -Z ist Norden.

const TOWN := &"town"          ## Ortsstraße: Bordsteine, gestrichelte Mitte
const COUNTRY := &"country"    ## Landstraße: weiße Randlinien, gestrichelte Mitte
const SHOULDER := 1.0          ## ebener Streifen neben der Fahrbahn
const BANK_MIN := 8.0          ## Böschung bis zum Gelände, mindestens
const BANK_PER_M := 3.0        ## mehr Böschung je Meter Höhenunterschied
const BANK_MAX := 60.0
const STEP := 4.0              ## Abstand der Punkte im Höhenprofil
const SMOOTH := 40.0           ## halbe Fensterbreite der Glättung des Höhenprofils
const JUNCTION_BLEND := 40.0   ## so weit gleicht sich eine einmündende Straße an
const CELL := 64.0             ## Rastergröße für die Suche nach nahen Straßen
const SNAP := 0.5              ## so nah muss ein Straßenende an einer anderen Straße liegen
const CHAIKIN := 4             ## Glättungsdurchgänge der Ecken
const MAX_GRADE := 0.08        ## höchste Steigung; davor steigt die Straße früher an (Damm)

## Straßen in der Reihenfolge, in der sie aneinander anschließen: Eine Straße kann nur an
## einer weiter oben stehenden beginnen oder enden. "to" = Ziel für Wegweiser.
const ROADS := [
	{"id": &"main", "name": "Main Street", "kind": TOWN, "width": 7.0,
		"points": [Vector2(-470, 19.5), Vector2(150, 19.5)]},
	{"id": &"birch_n", "name": "Birch Road", "kind": TOWN, "width": 6.0,
		"points": [Vector2(-85, 19.5), Vector2(-85, -52)]},
	{"id": &"birch_s", "name": "Birch Road", "kind": TOWN, "width": 6.0,
		"points": [Vector2(-85, 19.5), Vector2(-85, 62)]},
	{"id": &"lakeshore", "name": "Lakeshore Road", "kind": COUNTRY, "width": 7.0, "to": "Harbor",
		"points": [Vector2(150, 19.5), Vector2(200, 19.5), Vector2(255, 50), Vector2(300, 140),
			Vector2(292, 320), Vector2(318, 470), Vector2(385, 578), Vector2(470, 605), Vector2(585, 605)]},
	{"id": &"mesa", "name": "Mesa Road", "kind": COUNTRY, "width": 6.5, "to": "Desert",
		"points": [Vector2(100, 19.5), Vector2(104, -40), Vector2(130, -120), Vector2(200, -210),
			Vector2(290, -300), Vector2(380, -390), Vector2(480, -460), Vector2(620, -500)]},
	{"id": &"mill", "name": "Mill Road", "kind": COUNTRY, "width": 7.0, "to": "Industrial Park",
		"points": [Vector2(-420, 19.5), Vector2(-424, -60), Vector2(-440, -170), Vector2(-480, -280),
			Vector2(-530, -390), Vector2(-545, -500), Vector2(-545, -610)]},
]

## Je Straße: {id, name, kind, width, half, to, line (PackedVector2Array, geglättet),
## s (Bogenlänge je Linienpunkt), length, profile (Höhen im Abstand STEP)}
var roads: Array[Dictionary] = []
## Kreuzungen und Übergänge: {pos, height, roads (Indizes), host, link (Straße geht nur weiter)}
var junctions: Array[Dictionary] = []

var _grid := {}                 ## Vector2i -> Array von [Straße, Segment]
var _base: Callable             ## Höhe des Geländes ohne Straßen: func(x, z) -> float
var _flat_height: Callable      ## func(x, z) -> Vector2(Gewicht der ebenen Fläche, ihre Höhe)


## base(x, z) liefert die Geländehöhe ohne Straßen, flat(x, z) Gewicht und Höhe der ebenen
## Fläche an dieser Stelle (Vector2(0, 0) außerhalb).
func _init(base: Callable, flat := Callable(), defs: Array = ROADS) -> void:
	_base = base
	_flat_height = flat
	for d: Dictionary in defs:
		_add_road(d)
	for i in roads.size():
		_build_profile(i)
	_merge_junctions()
	_build_grid()


# --- Aufbau ---------------------------------------------------------------------------

func _add_road(d: Dictionary) -> void:
	var pts := PackedVector2Array(d.points)
	var line := chaikin(pts, CHAIKIN)
	var s := PackedFloat32Array([0.0])
	for i in range(1, line.size()):
		s.append(s[i - 1] + line[i].distance_to(line[i - 1]))
	roads.append({
		"id": d.id, "name": d.name, "kind": d.kind, "width": d.width, "half": d.width * 0.5,
		"to": d.get("to", ""), "line": line, "s": s, "length": s[s.size() - 1],
		"profile": PackedFloat32Array(),
	})


## Ecken abrunden (Chaikin), Anfang und Ende bleiben, wo sie sind.
static func chaikin(pts: PackedVector2Array, passes: int) -> PackedVector2Array:
	var cur := pts
	for _p in passes:
		if cur.size() < 3:
			return cur
		var nxt := PackedVector2Array([cur[0]])
		for i in cur.size() - 1:
			var a := cur[i]
			var b := cur[i + 1]
			if i > 0:
				nxt.append(a.lerp(b, 0.25))
			if i < cur.size() - 2:
				nxt.append(a.lerp(b, 0.75))
		nxt.append(cur[cur.size() - 1])
		cur = nxt
	return cur


func _build_profile(ri: int) -> void:
	var r := roads[ri]
	var n := int(ceil(r.length / STEP)) + 1
	var raw := PackedFloat32Array()
	var flat_w := PackedFloat32Array()
	var flat_h := PackedFloat32Array()
	for k in n:
		var p := point_at(ri, minf(k * STEP, r.length))
		raw.append(_base.call(p.x, p.y))
		var fw := Vector2.ZERO
		if _flat_height.is_valid():
			fw = _flat_height.call(p.x, p.y)
		flat_w.append(fw.x)
		flat_h.append(fw.y)
	# Gleitender Mittelwert, zweimal: Kuppen und Mulden des Geländes werden sanfte Wellen
	var h := raw
	var win := int(SMOOTH / STEP)
	for _pass in 2:
		var out := PackedFloat32Array()
		out.resize(n)
		for k in n:
			var sum := 0.0
			var cnt := 0
			for j in range(maxi(0, k - win), mini(n, k + win + 1)):
				sum += h[j]
				cnt += 1
			out[k] = sum / cnt
		h = out
	# In ebenen Flächen exakt deren Höhe, am Rand weich übergehen
	var pinned := PackedByteArray()
	pinned.resize(n)
	for k in n:
		h[k] = lerpf(h[k], flat_h[k], flat_w[k])
		pinned[k] = 1 if flat_w[k] >= 1.0 else 0
	r.profile = h
	r["pinned"] = pinned
	# An eine weiter oben stehende Straße anschließen: Höhe dort übernehmen
	for end in [0, 1]:
		var p: Vector2 = r.line[0] if end == 0 else r.line[r.line.size() - 1]
		for qi in ri:
			var near := nearest_on(qi, p)
			if near.dist > SNAP:
				continue
			var jh := height_on(qi, near.s)
			_blend_end(ri, end, jh)
			var q := roads[qi]
			var at_end: bool = near.s < SNAP or near.s > float(q.length) - SNAP
			junctions.append({"pos": p, "height": jh, "roads": [qi, ri], "host": qi, "link": at_end})
			var pin: PackedByteArray = r.pinned
			pin[0 if end == 0 else pin.size() - 1] = 1
			r.pinned = pin
			break
	_limit_grade(ri)


## Steigung begrenzen: Vor einem Anstieg (Plateau, Kreuzung) steigt die Straße früher an.
## Feste Punkte (ebene Flächen, Kreuzungen) bleiben, wo sie sind; danach sanft runden.
func _limit_grade(ri: int) -> void:
	var r := roads[ri]
	var h: PackedFloat32Array = r.profile
	var pin: PackedByteArray = r.pinned
	var n := h.size()
	var d := MAX_GRADE * STEP
	for round_ in 2:
		for k in range(1, n):
			if pin[k] == 0:
				h[k] = clampf(h[k], h[k - 1] - d, h[k - 1] + d)
		for k in range(n - 2, -1, -1):
			if pin[k] == 0:
				h[k] = clampf(h[k], h[k + 1] - d, h[k + 1] + d)
		if round_ == 0:
			# Knicke der Rampen runden (nur freie Punkte)
			var soft := h.duplicate()
			for k in range(1, n - 1):
				if pin[k] == 0:
					soft[k] = (h[k - 1] + h[k] * 2.0 + h[k + 1]) * 0.25
			h = soft
	r.profile = h


## Profil zum Ende hin auf die Höhe der Anschlussstraße ziehen.
func _blend_end(ri: int, end: int, target: float) -> void:
	var r := roads[ri]
	var prof: PackedFloat32Array = r.profile
	var n := prof.size()
	for k in n:
		var length: float = r.length
		var from_end: float = k * STEP if end == 0 else length - minf(k * STEP, length)
		if from_end >= JUNCTION_BLEND:
			continue
		var t := smoothstep(0.0, JUNCTION_BLEND, from_end)
		prof[k] = lerpf(target, prof[k], t)
	r.profile = prof


## Kreuzungen am selben Punkt zusammenlegen (zwei Einmündungen gegenüber = Vierer-Kreuzung).
func _merge_junctions() -> void:
	var merged: Array[Dictionary] = []
	for j: Dictionary in junctions:
		var found := false
		for m: Dictionary in merged:
			if m.pos.distance_to(j.pos) < 1.0 and m.host == j.host and not m.link and not j.link:
				for ri: int in j.roads:
					if ri not in m.roads:
						m.roads.append(ri)
				found = true
				break
		if not found:
			merged.append(j)
	junctions = merged


func _build_grid() -> void:
	for ri in roads.size():
		var r := roads[ri]
		var reach: float = r.half + SHOULDER + BANK_MAX
		var line: PackedVector2Array = r.line
		for i in line.size() - 1:
			var lo := Vector2(minf(line[i].x, line[i + 1].x), minf(line[i].y, line[i + 1].y)) - Vector2.ONE * reach
			var hi := Vector2(maxf(line[i].x, line[i + 1].x), maxf(line[i].y, line[i + 1].y)) + Vector2.ONE * reach
			for cx in range(int(floor(lo.x / CELL)), int(floor(hi.x / CELL)) + 1):
				for cz in range(int(floor(lo.y / CELL)), int(floor(hi.y / CELL)) + 1):
					var key := Vector2i(cx, cz)
					if not _grid.has(key):
						_grid[key] = []
					_grid[key].append([ri, i])


# --- Abfragen -------------------------------------------------------------------------

## Punkt auf der Mittellinie nach Bogenlänge s.
func point_at(ri: int, s: float) -> Vector2:
	var r := roads[ri]
	var line: PackedVector2Array = r.line
	var ss: PackedFloat32Array = r.s
	var i := clampi(ss.bsearch(s) - 1, 0, line.size() - 2)
	var seg := ss[i + 1] - ss[i]
	var t := clampf((s - ss[i]) / seg, 0.0, 1.0) if seg > 0.0 else 0.0
	return line[i].lerp(line[i + 1], t)


## Fahrtrichtung (normiert) bei Bogenlänge s.
func direction_at(ri: int, s: float) -> Vector2:
	var a := point_at(ri, clampf(s - 1.0, 0.0, roads[ri].length))
	var b := point_at(ri, clampf(s + 1.0, 0.0, roads[ri].length))
	return (b - a).normalized()


## Fahrbahnhöhe bei Bogenlänge s.
func height_on(ri: int, s: float) -> float:
	var prof: PackedFloat32Array = roads[ri].profile
	if prof.is_empty():
		return 0.0
	var f := clampf(s / STEP, 0.0, prof.size() - 1.0)
	var k := mini(int(f), prof.size() - 2)
	if prof.size() == 1:
		return prof[0]
	return lerpf(prof[k], prof[k + 1], f - k)


## Nächster Punkt auf einer Straße: {dist, s}.
func nearest_on(ri: int, p: Vector2) -> Dictionary:
	var line: PackedVector2Array = roads[ri].line
	var ss: PackedFloat32Array = roads[ri].s
	var best := {"dist": INF, "s": 0.0}
	for i in line.size() - 1:
		var hit := _segment(p, line[i], line[i + 1])
		if hit.x < best.dist:
			best = {"dist": hit.x, "s": ss[i] + hit.y * (ss[i + 1] - ss[i])}
	return best


## Nächste Straße überhaupt: {road (-1 = keine in Reichweite), dist, s}. Sucht nur im Raster.
func nearest(x: float, z: float) -> Dictionary:
	var p := Vector2(x, z)
	var best := {"road": -1, "dist": INF, "s": 0.0}
	var cand: Array = _grid.get(Vector2i(int(floor(x / CELL)), int(floor(z / CELL))), [])
	for c: Array in cand:
		var r := roads[c[0]]
		var line: PackedVector2Array = r.line
		var hit := _segment(p, line[c[1]], line[c[1] + 1])
		if hit.x < best.dist:
			var ss: PackedFloat32Array = r.s
			best = {"road": c[0], "dist": hit.x, "s": ss[c[1]] + hit.y * (ss[c[1] + 1] - ss[c[1]])}
	return best


## Liegt der Punkt auf einer Fahrbahn (extra = Zugabe am Rand)?
func on_road(x: float, z: float, extra := 0.0) -> bool:
	var n := nearest(x, z)
	return n.road >= 0 and n.dist <= roads[n.road].half + extra


## Einfluss der Straßen auf das Gelände: Vector2(Gewicht 0–1, Fahrbahnhöhe).
## base = Geländehöhe ohne Straßen an dieser Stelle (für die Breite der Böschung).
func influence(x: float, z: float, base: float) -> Vector2:
	var p := Vector2(x, z)
	var cand: Array = _grid.get(Vector2i(int(floor(x / CELL)), int(floor(z / CELL))), [])
	if cand.is_empty():
		return Vector2.ZERO
	# Je Straße nur das nächste Segment
	var per_road := {}
	for c: Array in cand:
		var line: PackedVector2Array = roads[c[0]].line
		var hit := _segment(p, line[c[1]], line[c[1] + 1])
		if not per_road.has(c[0]) or hit.x < per_road[c[0]].x:
			var ss: PackedFloat32Array = roads[c[0]].s
			per_road[c[0]] = Vector2(hit.x, ss[c[1]] + hit.y * (ss[c[1] + 1] - ss[c[1]]))
	var best := Vector2.ZERO
	for ri: int in per_road:
		var hit: Vector2 = per_road[ri]
		var rh := height_on(ri, hit.y)
		var inner: float = roads[ri].half + SHOULDER
		var bank := clampf(BANK_MIN + BANK_PER_M * absf(base - rh), BANK_MIN, BANK_MAX)
		var w := 1.0 - smoothstep(inner, inner + bank, hit.x)
		if w > best.x:
			best = Vector2(w, rh)
	return best


func road_index(id: StringName) -> int:
	for i in roads.size():
		if roads[i].id == id:
			return i
	return -1


## Sind alle Straßen über Kreuzungen mit der ersten verbunden?
func connected() -> bool:
	if roads.is_empty():
		return true
	var seen := {0: true}
	var changed := true
	while changed:
		changed = false
		for j: Dictionary in junctions:
			var any := false
			for ri: int in j.roads:
				if seen.has(ri):
					any = true
			if any:
				for ri: int in j.roads:
					if not seen.has(ri):
						seen[ri] = true
						changed = true
	return seen.size() == roads.size()


## Abstand und Anteil (0–1) des nächsten Punkts auf der Strecke a–b.
static func _segment(p: Vector2, a: Vector2, b: Vector2) -> Vector2:
	var ab := b - a
	var len2 := ab.length_squared()
	var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0) if len2 > 0.0 else 0.0
	return Vector2(p.distance_to(a + ab * t), t)
