class_name RoadNetwork
extends RefCounted
## Straßennetz von Valley County ohne Nodes: Straßen als Punktlisten mit Breite. Daraus
## entstehen geglättete Mittellinien, Höhenprofile, Kreuzungen und Abfragen wie „nächste Straße“.
## ValleyLayout ebnet damit das Gelände unter den Straßen, RoadBuilder baut daraus Meshes,
## RoadStructures Brücken, Tunnel und Stützmauern. Ursprung = Garage, -Z ist Norden.
##
## Höhenprofil: Ohne "keys" folgt eine Straße dem Gelände sanft und bleibt in ebenen Flächen
## exakt auf deren Höhe. Mit "keys" (Punkt → Höhe) steigt sie gleichmäßig von Punkt zu Punkt,
## Knicke werden auf "round" Metern gerundet. An Kreuzungen ist jede Straße eben, sonst hätte
## die Einmündung eine Stufe.
##
## Zweite Ebene: "spans" sind Abschnitte, in denen die Straße nicht auf dem Gelände liegt
## (Brücke, Staumauer, Tunnel). Dort formt sie das Gelände nicht, und Abfragen mit Höhe y
## unterscheiden, ob man oben oder unten fährt.

const TOWN := &"town"          ## Ortsstraße: Bordsteine, gestrichelte Mitte
const COUNTRY := &"country"    ## Landstraße: weiße Randlinien, gestrichelte Mitte
const ASPHALT := &"asphalt"
const GRAVEL := &"gravel"      ## Schotterstrecke: keine Linien, weniger Grip
const BRIDGE := &"bridge"
const DAM := &"dam"
const TUNNEL := &"tunnel"
const PIER := &"pier"          ## Mole im Hafenbecken
const PIER_TOP := 1.55         ## Höhe der Mole: knapp über der Kaimauer, die sie quert
const SHOULDER := 1.0          ## ebener Streifen neben der Fahrbahn
const BANK_MIN := 8.0          ## Böschung bis zum Gelände, mindestens
const BANK_PER_M := 3.0        ## mehr Böschung je Meter Höhenunterschied
const BANK_MAX := 60.0
const RING_LANE := 9.8         ## Kreisverkehr: Mitte der Fahrspur
const RING_ISLAND := 7.9       ## so weit bleibt ein Fahrzeug von der Mitte weg
const RING_NEAR := 30.0
const STEP := 2.0              ## Abstand der Punkte im Höhenprofil
const SMOOTH := 40.0           ## halbe Fensterbreite der Glättung des Höhenprofils
const ROUND := 10.0            ## so weit wird ein Knick zwischen zwei "keys" gerundet
const JUNCTION_BLEND := 40.0   ## so weit gleicht sich eine einmündende Straße an
const LANDING := 5.0           ## ebenes Stück vor und hinter jeder Einmündung, plus deren halbe Breite
const LANDING_BLEND := 22.0    ## Übergang vom ebenen Stück zurück ins Gefälle
const PROBE := 12.0            ## Abstand der Messpunkte für die Reichweite der Böschungen
const CELL := 64.0             ## Rastergröße für die Suche nach nahen Straßen
const SNAP := 0.5              ## so nah muss ein Straßenende an einer anderen Straße liegen
const PULL := 8.0              ## so nahe Enden rückt der Aufbau genau auf die andere Straße
const CHAIKIN := 4             ## Glättungsdurchgänge der Ecken
const KINK := 0.06              ## so stark darf sich die Neigung je Profilschritt höchstens ändern
const MAX_GRADE := 0.08        ## höchste Steigung ohne eigene Angabe "grade"
const LOWEST := 0.8             ## Straßen ohne eigene Höhen bleiben über dem Wasserspiegel
const CLEARANCE := 3.0         ## Höhenabstand, ab dem ein Punkt zur anderen Ebene gehört

## Straßen in der Reihenfolge, in der sie aneinander anschließen: Eine Straße kann nur an
## einer weiter oben stehenden beginnen oder enden. "to" = Ziel für Wegweiser.
## Wahlweise: "keys" [x, z, Höhe], "round", "grade" (Höchststeigung), "bank" (Böschung:
## mindestens, je Meter), "surface", "smooth", "spans" [Art, x1, z1, x2, z2], "main" (Hauptweg).
const ROADS := [
	# --- Unterstadt
	{"id": &"main", "name": "Main Street", "kind": TOWN, "width": 7.0, "main": true,
		"points": [Vector2(-470, 19.5), Vector2(-290, 19.5), Vector2(-254, 19.5), Vector2(-216, 44), Vector2(-136, 44),
			Vector2(-104, 19.5), Vector2(-76, 19.5), Vector2(170, 19.5)],
		"keys": [[-470, 19.5, 0], [-218, 43, 0], [-190, 44, 1.3], [-168, 44, 1.3], [-141, 44, 0], [170, 19.5, 0]],
		"spans": [[BRIDGE, -196, 44, -156, 44]]},
	{"id": &"mill", "name": "Mill Road", "kind": COUNTRY, "width": 7.0, "to": "Industrial Park", "main": true,
		"points": [Vector2(-420, 19.5), Vector2(-424, -66), Vector2(-440, -170), Vector2(-480, -280),
			Vector2(-530, -390), Vector2(-545, -480), Vector2(-545, -606)],
		"keys": [[-420, 19.5, 0], [-424, -78, 0], [-440, -170, 2.5], [-480, -280, 6.8], [-526, -382, PLATEAU], [-545, -606, PLATEAU]]},
	{"id": &"birch", "name": "Birch Road", "kind": TOWN, "width": 6.5, "main": true,
		"points": [Vector2(-62, 19.5), Vector2(-62, -16), Vector2(-66, -48), Vector2(-96, -66), Vector2(-140, -68),
			Vector2(-280, -66), Vector2(-424, -66)],
		"keys": [[-62, 19.5, 0], [-140, -68, 0], [-168, -68, 1.1], [-194, -67, 1.1], [-222, -66, 0], [-424, -66, 0]],
		"spans": [[BRIDGE, -204, -67, -160, -68]]},
	{"id": &"depot", "name": "Depot Lane", "kind": TOWN, "width": 6.5, "main": true,
		"points": [Vector2(-278, 19.5), Vector2(-278, -66)]},
	# --- Industrie und Stausee
	{"id": &"dam", "name": "Dam Road", "kind": COUNTRY, "width": 6.0, "grade": 0.14, "bank": Vector2(6, 1.8),
		"points": [Vector2(-112, -67), Vector2(-114, -130), Vector2(-136, -210), Vector2(-160, -272), Vector2(-150, -304),
			Vector2(-104, -312), Vector2(-76, -324), Vector2(-76, -346), Vector2(-104, -354), Vector2(-146, -360),
			Vector2(-156, -386), Vector2(-160, -414), Vector2(-190, -414), Vector2(-296, -414), Vector2(-314, -414), Vector2(-338, -426),
			Vector2(-368, -450), Vector2(-410, -468), Vector2(-545, -474)],
		"keys": [[-112, -67, 0], [-116, -130, 0.8], [-136, -210, 1.4], [-160, -276, 2.0], [-150, -300, 3.4],
			[-76, -335, 13], [-150, -362, 21], [-304, -414, 21], [-376, -454, PLATEAU], [-545, -474, PLATEAU]],
		"spans": [[DAM, -186, -414, -292, -414]]},
	{"id": &"foundry", "name": "Foundry Loop", "kind": COUNTRY, "width": 6.5, "main": true,
		"points": [Vector2(-545, -606), Vector2(-545, -632), Vector2(-524, -650), Vector2(-440, -650), Vector2(-392, -640),
			Vector2(-376, -600), Vector2(-376, -550), Vector2(-382, -500), Vector2(-398, -463)]},
	# --- Altstadt am Hang
	{"id": &"winding", "name": "Winding Way", "kind": TOWN, "width": 6.5, "main": true, "bank": Vector2(5, 1.6),
		"points": [Vector2(122, 19.5), Vector2(122, 34), Vector2(144, 44), Vector2(152, 64), Vector2(136, 84), Vector2(104, 84),
			Vector2(-62, 84), Vector2(-94, 84), Vector2(-122, 98), Vector2(-122, 128), Vector2(-94, 142), Vector2(-62, 142),
			Vector2(104, 142), Vector2(150, 142), Vector2(190, 154), Vector2(190, 188), Vector2(150, 200), Vector2(104, 200),
			Vector2(-64, 200)],
		"keys": [[122, 19.5, 0], [122, 28, 0.1], [104, 84, TIER_1], [-62, 84, TIER_1], [-70, 142, TIER_2], [104, 142, TIER_2],
			[112, 200, TIER_3], [-64, 200, TIER_3]]},
	{"id": &"easy_1", "name": "Easy Street", "kind": TOWN, "width": 6.0, "grade": 0.18, "round": 4.0, "bank": Vector2(5, 1.6),
		"points": [Vector2(28, 19.5), Vector2(28, 84)],
		"keys": [[28, 19.5, 0], [28, 29, 0], [28, 76, TIER_1], [28, 84, TIER_1]]},
	{"id": &"easy_2", "name": "Easy Street", "kind": TOWN, "width": 6.0, "grade": 0.18, "round": 4.0, "bank": Vector2(5, 1.6),
		"points": [Vector2(28, 84), Vector2(28, 142)],
		"keys": [[28, 84, TIER_1], [28, 91, TIER_1], [28, 135, TIER_2], [28, 142, TIER_2]]},
	{"id": &"easy_3", "name": "Easy Street", "kind": TOWN, "width": 6.0, "grade": 0.18, "round": 4.0, "bank": Vector2(5, 1.6),
		"points": [Vector2(28, 142), Vector2(28, 200)],
		"keys": [[28, 142, TIER_2], [28, 149, TIER_2], [28, 193, TIER_3], [28, 200, TIER_3]]},
	# --- Ost und Wüste
	{"id": &"mesa", "name": "Mesa Road", "kind": COUNTRY, "width": 7.0, "to": "Desert", "main": true, "bank": Vector2(5, 1.3),
		"points": [Vector2(146, 19.5), Vector2(147, -20), Vector2(140, -80), Vector2(104, -140), Vector2(124, -200), Vector2(204, -216),
			Vector2(300, -212), Vector2(352, -262), Vector2(408, -280), Vector2(462, -250), Vector2(524, -256), Vector2(566, -312),
			Vector2(620, -336), Vector2(690, -326), Vector2(764, -342),
			Vector2(808, -392), Vector2(804, -460), Vector2(812, -540), Vector2(772, -600), Vector2(768, -664), Vector2(710, -706),
			Vector2(600, -706), Vector2(540, -670), Vector2(530, -590)],
		"keys": [[146, 19.5, 0], [140, -78, 0.3], [130, -196, 3.2], [300, -214, 7], [408, -276, 10], [500, -254, 14], [580, -318, 17.6],
			[680, -327, 20.4], [712, -331, 20.6], [806, -500, MESA], [530, -590, MESA]]},
	{"id": &"rattle", "name": "Rattlesnake Trail", "kind": COUNTRY, "width": 5.5, "surface": GRAVEL, "grade": 0.17,
		"bank": Vector2(4, 1.2),
		"points": [Vector2(292, -212), Vector2(280, -242), Vector2(304, -284), Vector2(380, -314), Vector2(428, -350), Vector2(420, -392),
			Vector2(380, -424), Vector2(392, -470), Vector2(446, -492), Vector2(490, -488), Vector2(530, -520), Vector2(530, -592)],
		"keys": [[292, -212, 6.8], [284, -246, 7.2], [424, -372, 17.2], [384, -424, 22.4], [488, -490, MESA], [530, -592, MESA]]},
	{"id": &"ridge", "name": "Ridge Road", "kind": COUNTRY, "width": 6.0, "grade": 0.11, "bank": Vector2(5, 1.8), "smooth": 26.0,
		"points": [Vector2(-161, -408), Vector2(-140, -422), Vector2(-108, -426), Vector2(-70, -424), Vector2(0, -432), Vector2(80, -436), Vector2(170, -450),
			Vector2(250, -462), Vector2(330, -450), Vector2(386, -445)]},
	# --- See und Hafen
	{"id": &"lakeshore", "name": "Lakeshore Road", "kind": COUNTRY, "width": 7.0, "to": "Harbor", "main": true, "bank": Vector2(6, 1.4),
		"points": [Vector2(170, 19.5), Vector2(180, 24), Vector2(184, 48), Vector2(184, 90), Vector2(184, 230), Vector2(188, 256), Vector2(214, 276),
			Vector2(280, 282), Vector2(326, 300), Vector2(334, 340), Vector2(326, 390), Vector2(300, 430), Vector2(296, 520),
			Vector2(276, 572), Vector2(280, 632), Vector2(328, 670), Vector2(420, 672), Vector2(676, 672)],
		"keys": [[170, 19.5, 0], [184, 90, 0.6], [184, 230, 1.0], [280, 282, 1.2], [326, 306, 1.8], [331, 352, 1.8],
			[318, 410, 1.2], [420, 672, 1.0], [676, 672, 1.0]],
		"spans": [[TUNNEL, 184, 129, 184, 215], [BRIDGE, 329, 314, 330, 372]]},
	{"id": &"viaduct", "name": "Viaduct Road", "kind": COUNTRY, "width": 6.5, "grade": 0.09, "main": true, "bank": Vector2(6, 2.0),
		"points": [Vector2(76, 200), Vector2(76, 262), Vector2(84, 300), Vector2(108, 352), Vector2(146, 402), Vector2(196, 448),
			Vector2(240, 485), Vector2(268, 500), Vector2(297, 502)],
		"keys": [[76, 200, TIER_3], [76, 256, TIER_3], [146, 402, 10.8], [176, 431, 10.4], [204, 456, 8.2], [286, 501, 1.4], [297, 502, 1.2]],
		"spans": [[BRIDGE, 76, 266, 128, 382]]},
	{"id": &"towpath", "name": "Towpath", "kind": COUNTRY, "width": 5.5, "surface": GRAVEL, "bank": Vector2(4, 1.5),
		"points": [Vector2(-132, 43), Vector2(-150, 66), Vector2(-157, 110), Vector2(-160, 170), Vector2(-160, 236), Vector2(-134, 284),
			Vector2(-80, 312), Vector2(0, 322), Vector2(80, 318), Vector2(140, 306), Vector2(201, 266)],
		"keys": [[-132, 43, 0.4], [-157, 110, 1.4], [0, 322, 1.4], [201, 266, 1.1]]},
	{"id": &"snake", "name": "Snake Lane", "kind": TOWN, "width": 6.0, "grade": 0.11, "bank": Vector2(3, 1.4),
		"points": [Vector2(-64, 200), Vector2(-82, 200), Vector2(-82, 246), Vector2(-84, 260), Vector2(-99, 260), Vector2(-101, 246),
			Vector2(-101, 206), Vector2(-103, 192), Vector2(-118, 192), Vector2(-120, 206), Vector2(-120, 238), Vector2(-128, 253),
			Vector2(-149, 260)],
		"keys": [[-64, 200, TIER_3], [-76, 201, TIER_3], [-132, 254, 1.6], [-149, 260, 1.4]]},
	{"id": &"sunrise", "name": "Sunrise Road", "kind": COUNTRY, "width": 6.5, "grade": 0.09, "main": true, "bank": Vector2(6, 1.6),
		"points": [Vector2(696, -327), Vector2(703, -292), Vector2(744, -220), Vector2(764, -120), Vector2(756, 0), Vector2(744, 110),
			Vector2(762, 230), Vector2(778, 350), Vector2(780, 470), Vector2(770, 560), Vector2(736, 610), Vector2(698, 656), Vector2(676, 672)],
		"keys": [[696, -327, 20.5], [703, -300, 20.0], [744, -220, 13.4], [764, -120, 5.5], [756, 0, 3], [744, 110, 5], [762, 230, 2.5], [778, 350, 4], [780, 470, 3.4],
			[764, 572, 4.4], [712, 640, 3.2], [676, 672, 1.0]],
		"spans": [[BRIDGE, 766, 566, 708, 644]]},
	{"id": &"timber", "name": "Timber Trail", "kind": COUNTRY, "width": 5.5, "surface": GRAVEL, "grade": 0.12, "smooth": 12.0, "bank": Vector2(4, 2.0),
		"points": [Vector2(-470, 19.5), Vector2(-500, 22), Vector2(-548, 62), Vector2(-566, 140), Vector2(-536, 226), Vector2(-560, 300),
			Vector2(-516, 372), Vector2(-430, 384), Vector2(-372, 330), Vector2(-318, 352), Vector2(-270, 420), Vector2(-170, 430),
			Vector2(-60, 416), Vector2(30, 440), Vector2(110, 440), Vector2(168, 422)]},
	{"id": &"pier", "name": "Lighthouse Pier", "kind": COUNTRY, "width": 5.0, "main": true,
		"points": [Vector2(648, 672), Vector2(648, 556)],
		"keys": [[648, 662, 1.0], [648, 642, PIER_TOP], [648, 556, PIER_TOP]], "spans": [[PIER, 648, 639, 648, 556]]},
]
const TIER_1 := ValleyLayout.TIER_1
const TIER_2 := ValleyLayout.TIER_2
const TIER_3 := ValleyLayout.TIER_3
const MESA := ValleyLayout.MESA
const PLATEAU := ValleyLayout.PLATEAU

## Je Straße: {id, name, kind, surface, width, half, to, main, grade, line (PackedVector2Array,
## geglättet), s (Bogenlänge je Linienpunkt), length, profile (Höhen im Abstand STEP),
## spans [{kind, from, to}]}
var roads: Array[Dictionary] = []
## Kreuzungen und Übergänge: {pos, height, roads (Indizes), host, link (Straße geht nur weiter)}
var junctions: Array[Dictionary] = []

var rings: Array[Dictionary] = []   ## Kreisverkehre: {"pos", "road" (durchgehende Straße), "s"} (JunctionPlan)
var _patches := {}              ## Vector2i -> Array aus {"area" (PackedVector2Array), "y"}: Ecken der Kreuzungen, Kreisflächen
var _grid := {}                 ## Vector2i -> PackedInt32Array aus Paaren (Straße, Segment)
var _base: Callable             ## Höhe des Geländes ohne Straßen: func(x, z) -> float
var _flat_height: Callable      ## func(x, z) -> Vector2(Gewicht der ebenen Fläche, ihre Höhe)
var _joins := {}                ## Straße -> Array von [s, halbe Breite der einmündenden Straße]


## base(x, z) liefert die Geländehöhe ohne Straßen, flat(x, z) Gewicht und Höhe der ebenen
## Fläche an dieser Stelle (Vector2(0, 0) außerhalb).
func _init(base: Callable, flat := Callable(), defs: Array = ROADS) -> void:
	_base = base
	_flat_height = flat
	for d: Dictionary in defs:
		_add_road(d)
	_find_joins()
	for i in roads.size():
		_build_profile(i, defs[i])
	_merge_junctions()
	_build_grid()


# --- Aufbau ---------------------------------------------------------------------------

func _add_road(d: Dictionary) -> void:
	var pts := PackedVector2Array(d.points)
	# Enden genau auf die Straße rücken, an die sie anschließen
	for end: int in [0, pts.size() - 1]:
		var hit := _host_at(roads.size(), pts[end], PULL)
		if hit.road >= 0:
			pts[end] = point_at(hit.road, hit.s)
	var line := simplify(chaikin(pts, CHAIKIN), 0.015)
	var s := PackedFloat32Array([0.0])
	var box := Rect2(line[0], Vector2.ZERO)
	for i in range(1, line.size()):
		s.append(s[i - 1] + line[i].distance_to(line[i - 1]))
		box = box.expand(line[i])
	roads.append({
		"id": d.id, "name": d.name, "kind": d.kind, "width": d.width, "half": d.width * 0.5,
		"to": d.get("to", ""), "line": line, "s": s, "length": s[s.size() - 1], "box": box,
		"surface": d.get("surface", ASPHALT), "main": bool(d.get("main", false)),
		"grade": float(d.get("grade", MAX_GRADE)), "bank": d.get("bank", Vector2(BANK_MIN, BANK_PER_M)),
		"profile": PackedFloat32Array(), "spans": [],
	})
	var ri := roads.size() - 1
	for sp: Array in d.get("spans", []):
		var a: float = nearest_on(ri, Vector2(sp[1], sp[2])).s
		var b: float = nearest_on(ri, Vector2(sp[3], sp[4])).s
		roads[ri].spans.append({"kind": sp[0], "from": minf(a, b), "to": maxf(a, b)})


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


## Punkte auf geraden Stücken weglassen (Abweichung höchstens tolerance): weniger Segmente zu suchen.
static func simplify(line: PackedVector2Array, tolerance: float) -> PackedVector2Array:
	var out := PackedVector2Array([line[0]])
	var from := 0
	for i in range(2, line.size()):
		for k in range(from + 1, i):
			if _segment(line[k], line[from], line[i]).x > tolerance:
				out.append(line[i - 1])
				from = i - 1
				break
	out.append(line[line.size() - 1])
	return out


## Wo später Straßen einmünden, bleibt die Hauptstraße eben.
func _find_joins() -> void:
	for ri in roads.size():
		var line: PackedVector2Array = roads[ri].line
		for p: Vector2 in [line[0], line[line.size() - 1]]:
			var hit := _host_at(ri, p, SNAP)
			if hit.road >= 0:
				if not _joins.has(hit.road):
					_joins[hit.road] = []
				_joins[hit.road].append([hit.s, roads[ri].half])


## Erste der Straßen 0 bis count - 1, die höchstens reach neben p liegt: {road (-1 = keine), s}.
func _host_at(count: int, p: Vector2, reach: float) -> Dictionary:
	for qi in count:
		if (roads[qi].box as Rect2).grow(reach).has_point(p):
			var near := nearest_on(qi, p)
			if near.dist <= reach:
				return {"road": qi, "s": near.s}
	return {"road": -1, "s": 0.0}


func _build_profile(ri: int, def: Dictionary) -> void:
	var r := roads[ri]
	var n := int(ceil(r.length / STEP)) + 1
	# Anschlüsse an weiter oben stehende Straßen: deren Höhe gilt
	var ends := [NAN, NAN]
	var hosts := [-1, -1]
	for end in [0, 1]:
		var p: Vector2 = r.line[0] if end == 0 else r.line[r.line.size() - 1]
		var hit := _host_at(ri, p, SNAP)
		if hit.road >= 0:
			var jh := height_on(hit.road, hit.s)
			ends[end] = jh
			hosts[end] = hit.road
			var at_end: bool = hit.s < SNAP or hit.s > float(roads[hit.road].length) - SNAP
			junctions.append({"pos": p, "height": jh, "roads": [hit.road, ri], "host": hit.road, "link": at_end})
	if def.has("keys"):
		r.profile = _key_profile(ri, def, n, hosts)
		_landings(ri)
		_soften(ri, hosts)
		return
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
	var win := int(float(def.get("smooth", SMOOTH)) / STEP)
	var h := _mean(_mean(raw, win), win)
	for k in n:
		h[k] = maxf(h[k], LOWEST)
	# In ebenen Flächen exakt deren Höhe, am Rand weich übergehen
	var pinned := PackedByteArray()
	pinned.resize(n)
	for k in n:
		h[k] = lerpf(h[k], flat_h[k], flat_w[k])
		pinned[k] = 1 if flat_w[k] >= 1.0 else 0
	r.profile = h
	for end in [0, 1]:
		if not is_nan(ends[end]):
			_blend_end(ri, end, ends[end])
			pinned[0 if end == 0 else n - 1] = 1
	for end in [0, 1]:
		var side := _beside(ri, end, hosts[end])
		for j in side.size():
			var k: int = j if end == 0 else n - 1 - j
			r.profile[k] = side[j]
			pinned[k] = 1
	_limit_grade(ri, pinned)
	_landings(ri)
	_soften(ri, hosts)


## Solange eine Straße noch neben ihrer Hauptstraße liegt (spitze Einmündung), hat sie dort
## genau deren Höhe: Beide Fahrbahnen teilen sich denselben Boden. Liefert diese Höhen vom Ende aus.
func _beside(ri: int, end: int, host: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if host < 0:
		return out
	var r := roads[ri]
	while out.size() * STEP < 60.0:
		var d := out.size() * STEP
		var s := d if end == 0 else float(r.length) - d
		var near := nearest_on(host, point_at(ri, s))
		# Quer zur Hauptstraße ist sie schneller frei als schräg daneben
		var along := absf(direction_at(ri, s).dot(direction_at(host, near.s)))
		if near.dist >= roads[host].half + SHOULDER + r.half * along:
			break
		out.append(height_on(host, near.s))
	return out


## Gleitender Mittelwert über ±win Punkte (am Rand mit weniger Punkten).
static func _mean(h: PackedFloat32Array, win: int) -> PackedFloat32Array:
	var n := h.size()
	var sum := PackedFloat64Array([0.0])
	for v in h:
		sum.append(sum[sum.size() - 1] + v)
	var out := PackedFloat32Array()
	out.resize(n)
	for k in n:
		var a := maxi(0, k - win)
		var b := mini(n - 1, k + win)
		out[k] = (sum[b + 1] - sum[a]) / (b - a + 1)
	return out


## Profil aus festen Höhen: gerade von Punkt zu Punkt, Knicke rund. Am Anfang und Ende wird
## das Fenster schmaler, damit die Höhe dort genau stimmt.
func _key_profile(ri: int, def: Dictionary, n: int, hosts: Array) -> PackedFloat32Array:
	var r := roads[ri]
	var keys: Array[Vector2] = []           # (s, Höhe)
	for key: Array in def.keys:
		keys.append(Vector2(nearest_on(ri, Vector2(key[0], key[1])).s, key[2]))
	var round_: float = def.get("round", ROUND)
	var sides := [_beside(ri, 0, hosts[0]), _beside(ri, 1, hosts[1])]
	for end in [0, 1]:
		var side: PackedFloat32Array = sides[end]
		if side.is_empty():
			continue
		# Bis die Einmündung hinter ihr liegt, bleibt die Straße auf Höhe der Hauptstraße
		var level := side[side.size() - 1]
		var from := side.size() * STEP + round_ * 0.5
		var at := Vector2(from if end == 0 else float(r.length) - from, level)
		var i0 := 0 if end == 0 else keys.size() - 1
		keys[i0].y = side[0]
		var next := keys[1 if end == 0 else keys.size() - 2]
		if absf(next.y - level) > 0.15 or absf(next.x - keys[i0].x) < side.size() * STEP - STEP:
			keys.insert(1 if end == 0 else keys.size() - 1, at)
	var h := PackedFloat32Array()
	var i := 0
	for k in n:
		var s := minf(k * STEP, r.length)
		while i < keys.size() - 2 and s > keys[i + 1].x:
			i += 1
		var t := clampf((s - keys[i].x) / maxf(keys[i + 1].x - keys[i].x, 0.01), 0.0, 1.0)
		h.append(lerpf(keys[i].y, keys[i + 1].y, t))
	var win := int(round(round_ / STEP))
	var out := h.duplicate()
	for k in n:
		var w := mini(win, mini(k, n - 1 - k))
		var sum := 0.0
		for j in range(k - w, k + w + 1):
			sum += h[j]
		out[k] = sum / (2 * w + 1)
	for end in [0, 1]:
		for j in sides[end].size():
			out[j if end == 0 else n - 1 - j] = sides[end][j]
	return out


## Ebenes Stück an jeder Einmündung, danach weich zurück ins Profil.
func _landings(ri: int) -> void:
	var h: PackedFloat32Array = roads[ri].profile
	for j: Array in _joins.get(ri, []):
		var at := height_on(ri, j[0])
		var flat: float = j[1] + LANDING
		if maxf(absf(height_on(ri, j[0] - flat) - at), absf(height_on(ri, j[0] + flat) - at)) < 0.05:
			continue      # liegt schon eben
		for k in h.size():
			var d := absf(k * STEP - float(j[0]))
			if d < flat + LANDING_BLEND:
				h[k] = lerpf(at, h[k], smoothstep(flat, flat + LANDING_BLEND, d))
	roads[ri].profile = h


## Übrig gebliebene Knicke ausrunden (Van soll dort nicht aufsetzen oder abheben). Fest bleiben
## nur beide Enden, der Bereich neben der Hauptstraße und die Kreuzungen auf dieser Straße.
func _soften(ri: int, hosts: Array) -> void:
	var h: PackedFloat32Array = roads[ri].profile
	var n := h.size()
	var free := PackedFloat32Array()
	free.resize(n)
	free.fill(1.0)
	for end in [0, 1]:
		for j in maxi(1, _beside(ri, end, hosts[end]).size()):
			free[j if end == 0 else n - 1 - j] = 0.0
	for j: Array in _joins.get(ri, []):
		var k := int(j[0] / STEP)
		free[k] = 0.0
		free[mini(k + 1, n - 1)] = 0.0
	var todo := range(1, n - 1)
	for _pass in 200:
		var next := {}
		for k: int in todo:
			var bend := h[k + 1] - 2.0 * h[k] + h[k - 1]
			var over := absf(bend) - KINK * STEP
			var give := free[k - 1] + 4.0 * free[k] + free[k + 1]
			if over < 0.001 or give == 0.0:
				continue
			var push := signf(bend) * over / give
			h[k - 1] -= push * free[k - 1]
			h[k] += 2.0 * push * free[k]
			h[k + 1] -= push * free[k + 1]
			for m in range(maxi(1, k - 2), mini(n - 2, k + 2) + 1):
				next[m] = true
		if next.is_empty():
			break
		todo = next.keys()
	roads[ri].profile = h


## Steigung begrenzen: Vor einem Anstieg (Plateau, Kreuzung) steigt die Straße früher an.
## Feste Punkte (ebene Flächen, Kreuzungen) bleiben, wo sie sind; danach sanft runden.
func _limit_grade(ri: int, pin: PackedByteArray) -> void:
	var r := roads[ri]
	var h: PackedFloat32Array = r.profile
	var n := h.size()
	var d: float = r.grade * 0.92 * STEP
	for round_ in 2:
		for k in range(1, n):
			if pin[k] == 0:
				h[k] = clampf(h[k], h[k - 1] - d, h[k - 1] + d)
		for k in range(n - 2, -1, -1):
			if pin[k] == 0:
				h[k] = clampf(h[k], h[k + 1] - d, h[k + 1] + d)
		if round_ == 0:
			# Knicke der Rampen runden (nur freie Punkte)
			for _pass in 4:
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
		var t := smoothstep(LANDING, JUNCTION_BLEND, from_end)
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
		var line: PackedVector2Array = r.line
		var ss: PackedFloat32Array = r.s
		# Höhenunterschied zum Gelände alle PROBE Meter: So weit reicht höchstens die Böschung
		var gaps := PackedFloat32Array()
		for k in ceili(r.length / PROBE) + 1:
			var s := minf(k * PROBE, r.length)
			var p := point_at(ri, s)
			var side := direction_at(ri, s).orthogonal() * 12.0
			var gap := 0.0
			for q: Vector2 in [p, p + side, p - side]:
				gap = maxf(gap, absf(_base.call(q.x, q.y) - height_on(ri, s)))
			gaps.append(gap)
		for i in line.size() - 1:
			var gap := 0.0
			for k in range(int(ss[i] / PROBE), mini(ceili(ss[i + 1] / PROBE), gaps.size() - 1) + 1):
				gap = maxf(gap, gaps[k])
			var reach: float = r.half + SHOULDER + clampf(r.bank.x + r.bank.y * (gap + 2.0), BANK_MIN, BANK_MAX)
			var lo := Vector2(minf(line[i].x, line[i + 1].x), minf(line[i].y, line[i + 1].y)) - Vector2.ONE * reach
			var hi := Vector2(maxf(line[i].x, line[i + 1].x), maxf(line[i].y, line[i + 1].y)) + Vector2.ONE * reach
			for cx in range(int(floor(lo.x / CELL)), int(floor(hi.x / CELL)) + 1):
				for cz in range(int(floor(lo.y / CELL)), int(floor(hi.y / CELL)) + 1):
					# Lange Segmente liegen schräg in ihrem Rechteck: Zellen fern der Linie auslassen
					var c := Vector2(cx + 0.5, cz + 0.5) * CELL
					if _segment(c, line[i], line[i + 1]).x > reach + CELL * 0.7072:
						continue
					var key := Vector2i(cx, cz)
					if not _grid.has(key):
						_grid[key] = PackedInt32Array()
					_grid[key].append(ri)
					_grid[key].append(i)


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
	if prof.size() == 1:
		return prof[0]
	var f := clampf(s / STEP, 0.0, prof.size() - 1.0)
	var k := mini(int(f), prof.size() - 2)
	return lerpf(prof[k], prof[k + 1], f - k)


## Art des Abschnitts bei Bogenlänge s: &"" = auf dem Gelände, sonst BRIDGE, DAM, TUNNEL oder PIER.
func span_at(ri: int, s: float) -> StringName:
	for sp: Dictionary in roads[ri].spans:
		if s >= sp.from and s <= sp.to:
			return sp.kind
	return &""


## Nächster Punkt auf einer Straße: {dist, s}.
func nearest_on(ri: int, p: Vector2) -> Dictionary:
	var line: PackedVector2Array = roads[ri].line
	var ss: PackedFloat32Array = roads[ri].s
	var dist := INF
	var s := 0.0
	# Nahe der Straße steht jedes Segment, das in Frage kommt, in der Rasterzelle
	var cand: PackedInt32Array = _grid.get(Vector2i((p / CELL).floor()), PackedInt32Array())
	for c in range(0, cand.size(), 2):
		if cand[c] == ri:
			var i := cand[c + 1]
			var hit := _segment(p, line[i], line[i + 1])
			if hit.x < dist:
				dist = hit.x
				s = ss[i] + hit.y * (ss[i + 1] - ss[i])
	if dist > float(roads[ri].half) + SHOULDER + BANK_MIN:
		dist = INF
		for i in line.size() - 1:
			var hit := _segment(p, line[i], line[i + 1])
			if hit.x < dist:
				dist = hit.x
				s = ss[i] + hit.y * (ss[i + 1] - ss[i])
	return {"dist": dist, "s": s}


## Nächste Straße überhaupt: {road (-1 = keine in Reichweite), dist, s}. Sucht nur im Raster.
## Mit y (Höhe des Fragenden) zählen nur Straßen auf dieser Ebene, etwa unter einem Viadukt.
func nearest(x: float, z: float, y := INF) -> Dictionary:
	var p := Vector2(x, z)
	var best := {"road": -1, "dist": INF, "s": 0.0}
	var cand: PackedInt32Array = _grid.get(Vector2i(floori(x / CELL), floori(z / CELL)), PackedInt32Array())
	for c in range(0, cand.size(), 2):
		var r := roads[cand[c]]
		var i := cand[c + 1]
		var line: PackedVector2Array = r.line
		var hit := _segment(p, line[i], line[i + 1])
		if hit.x < best.dist:
			var ss: PackedFloat32Array = r.s
			var s := ss[i] + hit.y * (ss[i + 1] - ss[i])
			if y != INF and absf(height_on(cand[c], s) - y) > CLEARANCE:
				continue
			best = {"road": cand[c], "dist": hit.x, "s": s}
	return best


## Nächste Stelle je Straße im Raster um p: [{road, dist, s}], leer weitab der Straßen.
func near(p: Vector2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cand: PackedInt32Array = _grid.get(Vector2i(floori(p.x / CELL), floori(p.y / CELL)), PackedInt32Array())
	var at := 0
	while at < cand.size():
		var ri := cand[at]
		var line: PackedVector2Array = roads[ri].line
		var dist := INF
		var part := 0
		var along := 0.0
		while at < cand.size() and cand[at] == ri:
			var i := cand[at + 1]
			var hit := _segment(p, line[i], line[i + 1])
			if hit.x < dist:
				dist = hit.x
				part = i
				along = hit.y
			at += 2
		var ss: PackedFloat32Array = roads[ri].s
		out.append({"road": ri, "dist": dist, "s": ss[part] + along * (ss[part + 1] - ss[part])})
	return out


## Liegt der Punkt auf einer Fahrbahn (extra = Zugabe am Rand)? Mit y nur auf dieser Ebene.
func on_road(x: float, z: float, extra := 0.0, y := INF) -> bool:
	var n := nearest(x, z, y)
	return (n.road >= 0 and n.dist <= half_at(n.road, n.s) + extra) or on_patch(Vector2(x, z), extra, y)


## Fahrbahn neben den Straßenbändern: runde Ecken der Kreuzungen und Kreisverkehre. Der
## JunctionPlan trägt sie mit add_patch ein.
func on_patch(p: Vector2, extra := 0.0, y := INF) -> bool:
	for a: Dictionary in _patches.get(Vector2i((p / CELL).floor()), []):
		if y != INF and absf(float(a.y) - y) > CLEARANCE:
			continue
		var area: PackedVector2Array = a.area
		if Geometry2D.is_point_in_polygon(p, area):
			return true
		if extra > 0.0:
			for i in area.size():
				if _segment(p, area[i], area[(i + 1) % area.size()]).x <= extra:
					return true
	return false


func add_patch(area: PackedVector2Array, y: float) -> void:
	var box := Rect2(area[0], Vector2.ZERO)
	for p in area:
		box = box.expand(p)
	box = box.grow(SHOULDER * 4.0)
	var patch := {"area": area, "y": y}
	for cx in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
		for cz in range(floori(box.position.y / CELL), floori(box.end.y / CELL) + 1):
			var key := Vector2i(cx, cz)
			if not _patches.has(key):
				_patches[key] = []
			_patches[key].append(patch)


## Zielpunkt, der rechts um einen Kreisverkehr herumführt, wenn der direkte Weg über die Insel ginge.
func past_rings(from: Vector2, aim: Vector2) -> Vector2:
	for ring in rings:
		var c: Vector2 = ring.pos
		var d := from.distance_to(c)
		if d > RING_NEAR or _segment(c, from, aim).x > RING_ISLAND:
			continue
		var at := (from - c).angle()
		var turn := fposmod(at - (aim - c).angle(), TAU)
		return c + Vector2.from_angle(at - minf(turn, 0.5 if d > RING_LANE + 4.0 else 0.8)) * RING_LANE
	return aim


## Tempo (m/s), mit dem man an dieser Stelle noch gut in den nächsten Kreisverkehr kommt.
func ring_pace(p: Vector2) -> float:
	var v := INF
	for ring in rings:
		var d := p.distance_to(ring.pos)
		if d < RING_NEAR * 2.0:
			v = minf(v, sqrt(42.0 + 6.0 * maxf(0.0, d - RING_LANE - 6.0)))
	return v


## Mitten im Kreisverkehr: die nächste Ausfahrt der durchgehenden Straße als {road, s, sign}, sonst leer.
func ring_exit(p: Vector2) -> Dictionary:
	for ring in rings:
		var out: Vector2 = p - ring.pos
		if out.length() > RING_LANE + 4.0:
			continue
		var best := {}
		var least := INF
		for sgn: float in [-1.0, 1.0]:
			var s: float = ring.s + sgn * RING_LANE
			if s < 0.0 or s > float(roads[ring.road].length):
				continue
			var way := (point_at(ring.road, s) - Vector2(ring.pos)).normalized()
			var turn := fposmod(out.angle() - way.angle(), TAU)
			if turn < least:
				least = turn
				best = {"road": ring.road, "s": ring.s + sgn * maxf(0.0, out.dot(way)), "sign": sgn}
		return best
	return {}


func clear_patches() -> void:
	_patches.clear()
	rings.clear()


## Halbe Fahrbahnbreite an dieser Stelle, samt Abbiegespuren und Kreisverkehren (JunctionPlan trägt
## sie unter "wide" ein).
func half_at(ri: int, s: float) -> float:
	var r := roads[ri]
	return JunctionPlan.widened(r.half, r.wide, s) if not r.get("wide", []).is_empty() else float(r.half)


## Fahrbahnhöhe an dieser Stelle auf der Ebene von y, NAN abseits der Straßen.
func road_height(x: float, z: float, y := INF) -> float:
	var n := nearest(x, z, y)
	if n.road < 0 or n.dist > half_at(n.road, n.s):
		return NAN
	return height_on(n.road, n.s)


## Einfluss der Straßen auf das Gelände: Vector2(Gewicht 0–1, Fahrbahnhöhe).
## base = Geländehöhe ohne Straßen an dieser Stelle (für die Breite der Böschung).
## Liegen mehrere Straßen oder zwei Kehren nah beieinander, mischt sich ihre Höhe nach Nähe.
func influence(x: float, z: float, base: float) -> Vector2:
	var cand: PackedInt32Array = _grid.get(Vector2i(floori(x / CELL), floori(z / CELL)), PackedInt32Array())
	if cand.is_empty():
		return Vector2.ZERO
	var p := Vector2(x, z)
	var top := 0.0
	var sum := 0.0
	var mix := 0.0
	var n := cand.size()
	var before := INF          # Abstand zum vorigen Segment derselben Straße
	var hit := Vector2.ZERO
	var ahead := _segment_at(p, cand, 0)
	for c in range(0, n, 2):
		var ri := cand[c]
		var i := cand[c + 1]
		hit = ahead
		var joined := c + 2 < n and cand[c + 2] == ri and cand[c + 3] == i + 1
		ahead = _segment_at(p, cand, c + 2) if c + 2 < n else Vector2(INF, 0.0)
		# Nur die nächste Stelle jeder Kehre zählt, nicht jedes Segment
		var nearest_here := hit.x <= before and (not joined or hit.x < ahead.x)
		before = hit.x if joined else INF
		if not nearest_here:
			continue
		var r := roads[ri]
		var inner: float = r.half + SHOULDER
		if hit.x > inner + BANK_MAX:
			continue
		var ss: PackedFloat32Array = r.s
		var s := ss[i] + hit.y * (ss[i + 1] - ss[i])
		var rh := height_on(ri, s)
		var gap := absf(base - rh)
		var w := 1.0 - smoothstep(inner, inner + clampf(r.bank.x + r.bank.y * gap, 2.0, BANK_MAX), hit.x)
		if w > 0.0 and not r.spans.is_empty():
			w *= _on_ground(r, s, gap)
		if w <= 0.0:
			continue
		var g := w / (1.000001 - w)
		sum += g
		mix += g * rh
		top = maxf(top, w)
	return Vector2(top, mix / sum) if sum > 0.0 else Vector2.ZERO


func _segment_at(p: Vector2, cand: PackedInt32Array, c: int) -> Vector2:
	var line: PackedVector2Array = roads[cand[c]].line
	return _segment(p, line[cand[c + 1]], line[cand[c + 1] + 1])


## Wie sehr eine Straße bei s das Gelände noch formt: im Tunnel gar nicht, unter einer Brücke
## läuft die Rampe als Böschung aus.
static func _on_ground(r: Dictionary, s: float, gap: float) -> float:
	for sp: Dictionary in r.spans:
		if s >= sp.from - 0.01 and s <= sp.to + 0.01:      # samt dem Ende einer Sackgasse
			if sp.kind != BRIDGE:
				return 0.0
			return 1.0 - smoothstep(0.0, 1.0 + 1.6 * gap, minf(s - sp.from, sp.to - s))
	return 1.0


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
