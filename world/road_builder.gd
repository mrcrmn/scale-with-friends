class_name RoadBuilder
extends Node3D
## Baut das Straßennetz (RoadNetwork) als Meshes: Fahrbahn als Band über dem eingeebneten
## Gelände, gestrichelte Mittellinie, bei Landstraßen weiße Randlinien. Ortsstraßen bekommen
## gerundete Bordsteine (abgesenkt an Zufahrten und Zebrastreifen), Gehwege aus Platten, runde
## Ecken an den Kreuzungen und einen runden Abschluss, wo sie enden. An Kreuzungen stehen
## Straßenschilder und Wegweiser aus street.glb (Ziele aus Signposts); der Text kommt über
## Label3D und tr(), nichts ist ins Bild gebacken. Reine Optik: Gefahren und gelaufen wird auf
## dem Terrain3D-Boden, deshalb liegt der Gehweg so flach wie die Fahrbahn.

const LIFT := 0.05             ## Fahrbahn über dem Gelände
const LINE_LIFT := 0.065
const SAMPLE := 2.0            ## Abstand der Querschnitte
const DASH := 2.0
const DASH_PERIOD := 4.5
const LINE_WIDTH := 0.16
const EDGE_WIDTH := 0.14
const EDGE_INSET := 0.3
const CURB_HEIGHT := 0.08
const CURB_LOW := 0.12             ## Rest der Höhe, wo der Bordstein abgesenkt ist
const CURB_RAMP := 1.5             ## so lang läuft er dorthin aus
## Querschnitt des Bordsteins: [Abstand vom Fahrbahnrand, Anteil der Höhe, Normale nach außen, nach oben]
const CURB_PROFILE := [[0.0, -0.1, -0.95, 0.3], [0.035, 1.0, -0.45, 0.9], [0.205, 1.0, 0.45, 0.9], [StreetPlan.CURB, -0.4, 0.95, 0.3]]
const WALK_LIFT := 0.045
const WALK_FROM := StreetPlan.CURB - 0.04   ## beginnt unter der Schräge des Bordsteins, sonst klafft ein Spalt
const SLAB := 1.5                  ## Länge einer Gehwegplatte
const JOINT := 0.05
const CORNER := 2.5                ## Radius der Ecken an Kreuzungen
const CORNER_STEPS := 7
const ZEBRA := Vector2(0.6, 3.1)   ## Zebrastreifen: von–bis hinter der Ecke
const WALK_COLOR := Color("e9e3d9")
const JOINT_COLOR := Color("cdc6ba")
const SIGN_GREEN := Color("5f9f86")
const FINGER := Color("ffe08a")    ## Wegweiser
const FONT_SIZE := 52
const LABEL_PIXEL := 0.004         ## wie Shapes.label
const POLE := 2.3                  ## Höhe von „sign_post“; Straßenschilder sitzen oben drauf
const BLADE_LOW := POLE + 0.17     ## Schild der abzweigenden Straße
const BLADE_HIGH := POLE + 0.5     ## Schild der Hauptstraße (quer dazu)
const FINGER_Y := 1.85
const FINGER_STEP := 0.4         ## Abstand der Wegweiser übereinander
const FINGER_TARGETS := 2        ## Ziele je Richtung auf einem Wegweiser
const BLADE_END := 0.1             ## Breite von „blade_end“
const FINGER_TAIL := 0.06          ## Breite von „finger_tail“
const FINGER_START := 0.1          ## Abstand des Wegweisers von der Mastmitte
const SIGN_TILE := 320.0
const SIGN_RANGE := 520.0

var net: RoadNetwork
var layout: ValleyLayout
var posts: Signposts             ## Ziele der Wegweiser (null = nur die Straßenziele "to")
var _parts: Array[Dictionary] = []   ## Schildteile, am Ende je Kachel in MultiMeshes


func _init(valley: ValleyLayout, signposts: Signposts = null) -> void:
	posts = signposts
	layout = valley
	net = valley.roads
	name = "Strassen"


func _ready() -> void:
	for ri in net.roads.size():
		_build_road(ri)
	for ji in net.junctions.size():
		var j: Dictionary = net.junctions[ji]
		if j.link:
			_link_sign(j, ji)
		else:
			_junction_signs(j, ji)
	var tiles := Instances.tiles(_parts, SIGN_TILE)
	for key: Vector2i in tiles:
		for piece: StringName in tiles[key]:
			var mmi := Instances.batch(piece, tiles[key][piece], Instances.center(key, SIGN_TILE))
			if mmi:
				Instances.limit(mmi, SIGN_RANGE)
				add_child(mmi)


# --- Fahrbahn und Markierungen --------------------------------------------------------

## Bereich der Straße, der gebaut wird: Einmündungen beginnen erst am Rand der Hauptstraße.
func _span(ri: int) -> Vector2:
	var r: Dictionary = net.roads[ri]
	var s0 := 0.0
	var s1: float = r.length
	for ji in net.junctions.size():
		var j: Dictionary = net.junctions[ji]
		if j.link or j.host == ri or ri not in j.roads:
			continue
		var host_half: float = net.roads[j.host].half
		var s: float = net.nearest_on(ri, j.pos).s
		if s < 1.0:
			s0 = host_half
		else:
			s1 = r.length - host_half
	return Vector2(s0, s1)


## Einmündungen in diese Straße: {s, half (der Nebenstraße), side (1 = links), town}.
func _mouths(ri: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for j in net.junctions:
		if j.link or j.host != ri:
			continue
		var s: float = net.nearest_on(ri, j.pos).s
		for bi: int in j.roads:
			if bi != ri:
				var side := signf(_left(ri, s).dot(net.direction_at(bi, 0.0)))
				out.append({"s": s, "half": net.roads[bi].half, "side": side, "town": net.roads[bi].kind == RoadNetwork.TOWN})
	return out


func _left(ri: int, s: float) -> Vector2:
	var d := net.direction_at(ri, s)
	return Vector2(d.y, -d.x)


static func _in_gap(s: float, gaps: Array[Vector2]) -> bool:
	for g in gaps:
		if s >= g.x and s <= g.y:
			return true
	return false


func _build_road(ri: int) -> void:
	var r: Dictionary = net.roads[ri]
	var span := _span(ri)
	var half: float = r.half
	var road := _tool()
	var lines := _tool()
	var samples := _samples(span.x, span.y, SAMPLE)
	for i in samples.size() - 1:
		_strip(road, ri, samples[i], samples[i + 1], -half, half, LIFT)

	# Mittellinie gestrichelt; an Einmündungen und Zebrastreifen bleibt Platz
	var mouths := _mouths(ri)
	var gaps: Array[Vector2] = []
	for m in mouths:
		var reach: float = m.half + CORNER + (ZEBRA.y + 0.5 if m.town else 0.0)
		gaps.append(Vector2(m.s - reach, m.s + reach))
	var s := span.x + (CORNER + 1.5 if span.x > 0.0 else 1.0)
	while s + DASH < span.y:
		if not _in_gap(s, gaps) and not _in_gap(s + DASH, gaps):
			_strip(lines, ri, s, s + DASH * 0.5, -LINE_WIDTH * 0.5, LINE_WIDTH * 0.5, LINE_LIFT)
			_strip(lines, ri, s + DASH * 0.5, s + DASH, -LINE_WIDTH * 0.5, LINE_WIDTH * 0.5, LINE_LIFT)
		s += DASH_PERIOD
	_crossings(lines, ri, mouths)
	if span.x > 0.0:
		_give_way(lines, ri, span.x + CORNER + 0.5)

	if r.kind == RoadNetwork.COUNTRY:
		# Durchgezogene Randlinien
		for i in samples.size() - 1:
			if samples[i] < span.x + CORNER and span.x > 0.0:
				continue
			for side: float in [-1.0, 1.0]:
				var o := side * (half - EDGE_INSET)
				_strip(lines, ri, samples[i], samples[i + 1], o - EDGE_WIDTH * 0.5, o + EDGE_WIDTH * 0.5, LINE_LIFT)
	else:
		var edges := _tool()
		_town_edges(edges, road, ri, span, mouths)
		_add_mesh(edges, _painted(), "Gehweg_%s" % r.id)
	_add_mesh(road, Palette.mat(Palette.ROAD), "Fahrbahn_%s" % r.id)
	_add_mesh(lines, Palette.mat(Palette.ROAD_LINE), "Linien_%s" % r.id)


## Zebrastreifen über die Hauptstraße, beiderseits jeder Einmündung einer Ortsstraße.
func _crossings(st: SurfaceTool, ri: int, mouths: Array[Dictionary]) -> void:
	for z in _zebras(mouths):
		var o: float = -net.roads[ri].half + 0.45
		while o < net.roads[ri].half - 0.4:
			_strip(st, ri, z.x, z.y, o, o + 0.5, LINE_LIFT)
			o += 0.99


## Abschnitte mit Zebrastreifen (gegenüberliegende Einmündungen teilen sich ihre).
static func _zebras(mouths: Array[Dictionary]) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for m in mouths:
		if not m.town:
			continue
		for t: float in [-1.0, 1.0]:
			var a: float = m.s + t * (m.half + CORNER + ZEBRA.x)
			var b: float = m.s + t * (m.half + CORNER + ZEBRA.y)
			var z := Vector2(minf(a, b), maxf(a, b))
			if z not in out:
				out.append(z)
	return out


## Wartelinie aus Dreiecken in der Spur, die auf die Hauptstraße zuläuft.
func _give_way(st: SurfaceTool, ri: int, s: float) -> void:
	var o := 0.35
	while o + 0.5 < float(net.roads[ri].half) - 0.2:
		_face(st, [_cross(ri, s, o, LINE_LIFT), _cross(ri, s, o + 0.5, LINE_LIFT), _cross(ri, s + 0.65, o + 0.25, LINE_LIFT)], Vector3.UP)
		o += 0.72


# --- Bordstein und Gehweg ---------------------------------------------------------------

## Ränder einer Ortsstraße. Jeder Rand ist eine Folge von Punkten {"p", "n" (nach außen), "y",
## "k" (Höhe des Bordsteins 0–1), "walk" (Gehweg ab hier)}.
func _town_edges(st: SurfaceTool, road: SurfaceTool, ri: int, span: Vector2, mouths: Array[Dictionary]) -> void:
	var from := span.x + (CORNER if span.x > 0.0 else 0.0)
	var linked := _continues(ri)
	for side: float in [-1.0, 1.0]:
		var at := from
		for m in mouths:
			if m.side == side:
				_edge(st, _straight(ri, side, at, m.s - m.half - CORNER, mouths, linked))
				at = m.s + m.half + CORNER
		_edge(st, _straight(ri, side, at, span.y, mouths, linked))
	for m in mouths:
		for t: float in [-1.0, 1.0]:
			_corner(st, road, ri, m, t)
	if span.x == 0.0:
		_cap(st, road, ri, 0.0)
	if not linked:
		_cap(st, road, ri, span.y)


## Geht die Straße am Ende in eine andere über?
func _continues(ri: int) -> bool:
	for j in net.junctions:
		if j.link and j.host == ri:
			return true
	return false


func _straight(ri: int, side: float, s0: float, s1: float, mouths: Array[Dictionary], linked: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var low: Array[Vector2] = _zebras(mouths)
	var bare: Array[Vector2] = []
	if net.roads[ri].id == &"main":
		for d: Dictionary in StreetPlan.DRIVES:
			if signf((_left(ri, s0) * side).y) == float(d.side):
				var a: float = net.nearest_on(ri, Vector2(d.x0, Street.Z)).s
				var b: float = net.nearest_on(ri, Vector2(d.x1, Street.Z)).s
				low.append(Vector2(a, b))
				if d.x1 - d.x0 > 8.0:
					bare.append(Vector2(a - 1.0, b + 1.0))    # Hof und Parkplatz sind selbst gepflastert
	if linked:
		low.append(Vector2(net.roads[ri].length - 1.0, INF))
	for s in _samples(s0, s1, SLAB):
		var k := 1.0
		for l in low:
			k = minf(k, smoothstep(0.0, CURB_RAMP, maxf(l.x - s, s - l.y)))
		var n := _left(ri, s) * side
		out.append({"p": net.point_at(ri, s) + n * float(net.roads[ri].half), "n": n, "y": net.height_on(ri, s),
			"k": maxf(k, CURB_LOW), "walk": not _in_gap(s + SLAB * 0.5, bare)})
	return out


## Runde Ecke zwischen Haupt- und Nebenstraße (t = Seite entlang der Hauptstraße), mit
## Asphalt bis an den Bogen. An Landstraßen läuft der Bordstein aus, der Gehweg endet.
func _corner(st: SurfaceTool, road: SurfaceTool, ri: int, m: Dictionary, t: float) -> void:
	var along := net.direction_at(ri, m.s) * t
	var out := _left(ri, m.s) * float(m.side)
	var pos := net.point_at(ri, m.s)
	var y := net.height_on(ri, m.s)
	var half: float = net.roads[ri].half
	var mid := pos + along * (float(m.half) + CORNER) + out * (half + CORNER)
	var path: Array[Dictionary] = []
	for i in CORNER_STEPS + 1:
		var a := PI * 0.5 * i / CORNER_STEPS
		var n := out * cos(a) + along * sin(a)
		path.append({"p": mid - n * CORNER, "n": n, "y": y, "walk": m.town,
			"k": 1.0 if m.town else maxf(CURB_LOW, 1.0 - 1.2 * float(i) / CORNER_STEPS)})
	_edge(st, path)
	_fan(road, pos + along * float(m.half) + out * half, path)


## Runder Abschluss einer Straße, die im Ort endet.
func _cap(st: SurfaceTool, road: SurfaceTool, ri: int, s: float) -> void:
	var out := net.direction_at(ri, s) * (-1.0 if s == 0.0 else 1.0)
	var pos := net.point_at(ri, s)
	var path: Array[Dictionary] = []
	var steps := CORNER_STEPS * 2
	for i in steps + 1:
		var n := out.rotated(PI * (float(i) / steps - 0.5))
		path.append({"p": pos + n * float(net.roads[ri].half), "n": n, "y": net.height_on(ri, s), "k": 1.0, "walk": true})
	_edge(st, path)
	_fan(road, pos, path)


func _fan(st: SurfaceTool, mid: Vector2, path: Array[Dictionary]) -> void:
	for i in path.size() - 1:
		_face(st, [Vector3(mid.x, path[i].y + LIFT, mid.y), _out(path[i], 0.0, LIFT), _out(path[i + 1], 0.0, LIFT)], Vector3.UP)


## Punkt im Abstand o hinter dem Fahrbahnrand.
static func _out(e: Dictionary, o: float, lift: float) -> Vector3:
	var q: Vector2 = e.p + e.n * o
	return Vector3(q.x, e.y + lift, q.y)


static func _edge(st: SurfaceTool, path: Array[Dictionary]) -> void:
	for i in path.size() - 1:
		var a := path[i]
		var b := path[i + 1]
		st.set_color(Palette.natural(Palette.CONCRETE))
		for c in CURB_PROFILE.size() - 1:
			var lo: Array = CURB_PROFILE[c]
			var hi: Array = CURB_PROFILE[c + 1]
			var ring: Array[Vector3] = []
			var normals: Array[Vector3] = []
			for v: Array in [[a, lo], [b, lo], [b, hi], [a, hi]]:
				var e: Dictionary = v[0]
				var q: Array = v[1]
				ring.append(_out(e, q[0], LIFT + CURB_HEIGHT * float(q[1]) * float(e.k)))
				normals.append(Vector3(e.n.x * q[2], q[3], e.n.y * q[2]).normalized())
			_patch(st, ring, normals)
		if not a.walk:
			continue
		# Fuge und Platte; die Platten sind leicht verschieden hell
		var length: float = a.p.distance_to(b.p)
		var f := {"p": a.p.lerp(b.p, JOINT / length), "n": a.n, "y": a.y}
		var tone := 0.05 * fposmod(sin(a.p.x * 12.7 + a.p.y * 78.2) * 437.5, 1.0)
		for part: Array in [[a, f, JOINT_COLOR], [f, b, WALK_COLOR.darkened(tone)]]:
			st.set_color(Palette.natural(part[2]))
			_patch(st, [_out(part[0], WALK_FROM, WALK_LIFT), _out(part[1], WALK_FROM, WALK_LIFT),
				_out(part[1], StreetPlan.WALK, WALK_LIFT), _out(part[0], StreetPlan.WALK, WALK_LIFT)], [])


static func _samples(s0: float, s1: float, step: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var s := s0
	while s < s1 - 0.01:
		out.append(s)
		s += step
	out.append(s1)
	return out


## Punkt quer zur Straße: o > 0 = links (in Fahrtrichtung), Höhe = Fahrbahn + lift.
func _cross(ri: int, s: float, o: float, lift: float) -> Vector3:
	var p := net.point_at(ri, s)
	var d := net.direction_at(ri, s)
	var left := Vector2(d.y, -d.x)
	var q := p + left * o
	return Vector3(q.x, net.height_on(ri, s) + lift, q.y)


## Flaches Band von s0 bis s1 zwischen den Querabständen o0 und o1.
func _strip(st: SurfaceTool, ri: int, s0: float, s1: float, o0: float, o1: float, lift: float) -> void:
	_patch(st, [_cross(ri, s0, o0, lift), _cross(ri, s0, o1, lift), _cross(ri, s1, o1, lift), _cross(ri, s1, o0, lift)], [])


## Viereck als zwei Dreiecke; ohne Normalen liegt es flach (Vorderseite nach oben).
static func _patch(st: SurfaceTool, v: Array[Vector3], n: Array[Vector3]) -> void:
	for t: Array in [[0, 1, 2], [0, 2, 3]]:
		var up := Vector3.UP if n.is_empty() else n[t[0]] + n[t[1]] + n[t[2]]
		# Godot: Vorderseite im Uhrzeigersinn
		if (v[t[1]] - v[t[0]]).cross(v[t[2]] - v[t[0]]).dot(up) > 0.0:
			t = [t[0], t[2], t[1]]
		for i: int in t:
			st.set_normal(Vector3.UP if n.is_empty() else n[i])
			st.add_vertex(v[i])


static func _face(st: SurfaceTool, v: Array[Vector3], n: Vector3) -> void:
	if (v[1] - v[0]).cross(v[2] - v[0]).dot(n) > 0.0:
		v = [v[0], v[2], v[1]]
	for p in v:
		st.set_normal(n)
		st.add_vertex(p)


static func _tool() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _add_mesh(st: SurfaceTool, mat: Material, label: String) -> void:
	st.index()
	var mi := MeshInstance3D.new()
	mi.name = label
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Mattes Material, das die Farbe je Ecke nimmt.
static func _painted() -> Material:
	var m: StandardMaterial3D = Palette.mat(Palette.WHITE).duplicate()
	m.albedo_color = Color.WHITE
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	return m


# --- Schilder -------------------------------------------------------------------------

## Straßenschilder (und Wegweiser) an jeder Ecke, an der eine Straße abzweigt.
func _junction_signs(j: Dictionary, ji: int) -> void:
	var host: int = j.host
	var host_half: float = net.roads[host].half
	var host_dir := net.direction_at(host, net.nearest_on(host, j.pos).s)
	var first_post := Vector3.INF
	for bi: int in j.roads:
		if bi == host:
			continue
		var b: Dictionary = net.roads[bi]
		var sb: float = net.nearest_on(bi, j.pos).s
		var out := net.direction_at(bi, sb)
		var from_end := sb > 1.0
		if from_end:
			out = -out
		# Ecke rechts der abzweigenden Straße, kurz hinter dem Rand der Hauptstraße
		var right := Vector2(-out.y, out.x)
		var pos: Vector2 = j.pos + out * (host_half + 1.6) + right * (float(b.half) + 1.6)
		var post := _post(pos)
		_blade(post, BLADE_HIGH, host_dir, tr(net.roads[host].name), SIGN_GREEN)
		_blade(post, BLADE_LOW, out, tr(b.name), SIGN_GREEN)
		if first_post == Vector3.INF:
			first_post = post
		# Vorfahrt gewähren, rechts für den, der auf die Kreuzung zufährt
		var edge := 0.6 if b.kind == RoadNetwork.TOWN else 1.0
		var stop: Vector2 = j.pos + out * (host_half + CORNER + 1.3) - right * (float(b.half) + edge)
		_part(&"sign_yield", Transform3D(Basis(Vector3.UP, atan2(out.x, out.y)), Vector3(stop.x, layout.height(stop.x, stop.y), stop.y)))
		if posts == null and b.to != "":
			_finger(post, FINGER_Y, out, "%s · %.1f km" % [tr(b.to), b.length / 1000.0])
	# Alle Richtungen der Kreuzung an einem Mast, übereinander
	if posts and first_post != Vector3.INF:
		_fingers(first_post, posts.exits(ji), -1)


## Wegweiser je Ausfahrt (except = diese Straße auslassen, -1 = keine), von oben nach unten.
func _fingers(post: Vector3, exits: Array[Dictionary], except: int) -> void:
	var y := FINGER_Y
	for ex in exits:
		if ex.road == except:
			continue
		for t: Dictionary in (ex.targets as Array).slice(0, FINGER_TARGETS):
			_finger(post, y, ex.dir, "%s · %s" % [tr(t.name), distance_text(t.dist)])
			y -= FINGER_STEP
			if y < 0.5:
				return


## Entfernung auf Schildern: unter 1 km auf 10 m gerundet, darüber in km.
static func distance_text(m: float) -> String:
	if m < 10.0:
		return "%d m" % roundi(m)
	if m < 950.0:
		return "%d m" % (roundi(m / 10.0) * 10)
	return "%.1f km" % (m / 1000.0)


## Wegweiser kurz vor dem Übergang in die nächste Straße (Main Street → Lakeshore Road).
func _link_sign(j: Dictionary, ji: int) -> void:
	var nxt: int = j.roads[1]
	var b: Dictionary = net.roads[nxt]
	if b.to == "" and posts == null:
		return
	var host: int = j.host
	var dir := net.direction_at(host, net.nearest_on(host, j.pos).s)
	var right := Vector2(-dir.y, dir.x)
	var pos: Vector2 = j.pos - dir * 14.0 + right * (float(net.roads[host].half) + 1.6)
	var post := _post(pos)
	if posts:
		# Nur nach vorn: wer hier steht, kommt von der Hauptstraße
		_fingers(post, posts.exits(ji), host)
	else:
		_finger(post, FINGER_Y, dir, "%s · %.1f km" % [tr(b.to), b.length / 1000.0])
	_blade(post, BLADE_LOW, dir, tr(b.name), SIGN_GREEN)


## Mast an dieser Stelle; gibt seinen Fuß zurück, an dem Schilder und Wegweiser hängen.
func _post(pos: Vector2) -> Vector3:
	var foot := Vector3(pos.x, layout.height(pos.x, pos.y), pos.y)
	_part(&"sign_post", Transform3D(Basis(), foot))
	return foot


func _part(piece: StringName, xf: Transform3D, color := Color.WHITE) -> void:
	_parts.append({"piece": piece, "xf": xf, "color": color})


## Lage eines Schilds in Höhe y am Mast, +X zeigt entlang der Straße.
static func _arm(post: Vector3, y: float, dir: Vector2) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(-dir.y, dir.x)), post + Vector3(0, y, 0))


## Straßenschild: Schild längs zur Straße, Text auf beiden Seiten.
func _blade(post: Vector3, y: float, dir: Vector2, text: String, color: Color) -> void:
	var arm := _arm(post, y, dir)
	var mid := _text_width(text) + 0.3 - 2.0 * BLADE_END
	_part(&"blade_mid", arm.scaled_local(Vector3(mid, 1, 1)), color)
	_part(&"blade_end", arm.translated_local(Vector3(mid * 0.5, 0, 0)), color)
	_part(&"blade_end", arm.translated_local(Vector3(-mid * 0.5, 0, 0)).rotated_local(Vector3.UP, PI), color)
	if y == BLADE_HIGH:
		_part(&"sign_joint", _arm(post, (BLADE_LOW + BLADE_HIGH) * 0.5, dir))
	_text(arm, text)


## Wegweiser: Pfeilschild an einer Schelle, das in die Richtung der Straße zeigt.
func _finger(post: Vector3, y: float, dir: Vector2, text: String) -> void:
	var arm := _arm(post, y, dir)
	var mid := _text_width(text) + 0.2
	var x := FINGER_START + FINGER_TAIL
	_part(&"sign_clamp", arm)
	_part(&"finger_tail", arm.translated_local(Vector3(x, 0, 0)).rotated_local(Vector3.UP, PI), FINGER)
	_part(&"finger_mid", arm.translated_local(Vector3(x + mid * 0.5, 0, 0)).scaled_local(Vector3(mid, 1, 1)), FINGER)
	_part(&"finger_tip", arm.translated_local(Vector3(x + mid, 0, 0)), FINGER)
	_text(arm.translated_local(Vector3(x + mid * 0.5, 0, 0)), text, Palette.INK)


## Breite eines Schildtexts in Metern (Schriftgröße und Pixelgröße wie in _text).
static func _text_width(text: String) -> float:
	var font: Font = ThemeDB.fallback_font
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x * LABEL_PIXEL


func _text(at: Transform3D, text: String, color := Palette.WHITE) -> void:
	for back in [false, true]:
		var l := Shapes.label(text, FONT_SIZE, color)
		l.double_sided = false
		l.outline_size = 0
		l.transform = at.translated_local(Vector3(0, 0, -0.03 if back else 0.03))
		if back:
			l.rotate_object_local(Vector3.UP, PI)
		add_child(l)
