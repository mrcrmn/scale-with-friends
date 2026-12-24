class_name RoadBuilder
extends Node3D
## Baut das Straßennetz (RoadNetwork) als Meshes nach dem GroundPlan: Fahrbahn mit wechselnden Belägen,
## darauf alles, was sich über die Jahre angesammelt hat (Linien, Flicken, Risse, Schlaglöcher).
## Ortsstraßen bekommen gerundete Bordsteine (abgesenkt an Auffahrten und Zebrastreifen), Gehwege,
## runde Ecken an den Kreuzungen und einen runden Abschluss, wo sie enden; an Landstraßen läuft der
## Rand über ein Schotterbankett ins Gelände aus. An Kreuzungen stehen Straßenschilder und Wegweiser
## aus street.glb (Ziele aus Signposts); Form der Kreuzungen, Breiten und Markierungen kommen aus dem
## JunctionPlan, Verkehrszeichen und Ampeln bauen RoadSigns und Signals; der Text kommt über Label3D und tr(), nichts ist ins Bild
## gebacken. Reine Optik: Gefahren und gelaufen wird auf dem Terrain3D-Boden.

const LIFT := WayPlan.ROAD_LIFT    ## Fahrbahn über dem Gelände
const MARK_LIFT := LIFT + 0.01
const SINK := 0.008                ## so tief taucht das Ende einer Nebenstraße unter den Asphalt der Einmündung
const BEND := 0.08                 ## so viel Richtung (rad) ändert sich höchstens von Querschnitt zu Querschnitt
const SAMPLE := 2.0                ## Abstand der Querschnitte
const LINES_FROM := 5.0            ## schmalere Straßen haben keine Mittellinie
const CURB_HEIGHT := 0.08
const CURB_LOW := 0.12             ## Rest der Höhe, wo der Bordstein abgesenkt ist
const CURB_RAMP := 1.5             ## so lang läuft er dorthin aus
## Querschnitt des Bordsteins: [Abstand vom Fahrbahnrand, Anteil der Höhe, Normale nach außen, nach oben]
const CURB_PROFILE := [[0.0, -0.1, -0.95, 0.3], [0.035, 1.0, -0.45, 0.9], [0.205, 1.0, 0.45, 0.9], [StreetPlan.CURB, -0.4, 0.95, 0.3]]
const RULES := [JunctionPlan.Line.STOP, JunctionPlan.Line.YIELD, JunctionPlan.Line.CROSSING, JunctionPlan.Line.WORD]
const RULE_WORN := 0.5             ## Was die Vorfahrt regelt, wird nachgemalt und bleibt lesbar
const SEAM := 0.8                  ## so weit gleicht eine Einmündung ihre Höhe an die Straßen an
const SPILL := 5.2                 ## Schotter auf dem Asphalt: Länge samt Anfang auf dem Schotter
const SPILL_BACK := 0.9
const SPILL_SIDE := 0.35
const WALK_LIFT := WayPlan.WALK_LIFT
const WALK_OVER := 0.03          ## Außenkante mindestens so weit über dem Gelände
const WALK_TILT := 0.3           ## so viel höher darf sie am Hang liegen
const WALK_FROM := StreetPlan.CURB - 0.04   ## beginnt unter der Schräge des Bordsteins, sonst klafft ein Spalt
const SLAB := 1.5                  ## Abstand der Querschnitte am Gehweg
const CORNER := WayPlan.CORNER     ## Radius der Ecken an Kreuzungen
const CORNER_STEPS := 7
## Bankett an Landstraßen: [Abstand vom Fahrbahnrand, Höhe über dem Gelände]
const VERGE := [[0.9, 0.02], [1.35, 0.0], [1.95, -0.06]]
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
const FINGER_MAX := 4            ## so viele hängen höchstens an einem Mast
const FINGER_LOW := 1.3          ## tiefster Wegweiser: darunter wachsen Hecken und stehen Kästen
const BLADE_END := 0.1             ## Breite von „blade_end“
const FINGER_TAIL := 0.06          ## Breite von „finger_tail“
const FINGER_START := 0.1          ## Abstand des Wegweisers von der Mastmitte
const SIGN_TILE := 320.0
const SIGN_RANGE := 520.0
const TEXT_SIGHT := 90.0
const SIGN_SIGHT := 180.0

## Was vor den Linien da war; alles andere kam später und liegt darüber
const UNDER := [RoadWear.Mark.GHOST, RoadWear.Mark.SEAM, RoadWear.Mark.CRACK]

var net: RoadNetwork
var layout: ValleyLayout
var ground: GroundPlan
var look: GroundLook
var probe: GroundProbe
var posts: Signposts             ## Ziele der Wegweiser (null = nur die Straßenziele "to")
var junctions: JunctionPlan      ## Form der Kreuzungen, Breiten und Markierungen
var _rises := {}                 ## [Straße, Seite] → (Bogenlänge, Höhe des Rands über der Mitte) je Querschnitt
var _mark: BreakPiece                 ## Mast, zu dem die nächsten Teile gehören (Umfahren)
var _parts: Array[Dictionary] = []   ## Schildteile, am Ende je Kachel in MultiMeshes
var _axis_road := -1             ## letzter Querschnitt, siehe _axis()
var _axis_s := 0.0
var _axis_last := PackedVector2Array()


func _init(plan: GroundPlan, materials: GroundLook, height_probe: GroundProbe, signposts: Signposts = null) -> void:
	posts = signposts
	ground = plan
	look = materials
	probe = height_probe
	layout = plan.layout
	net = layout.roads
	name = "Strassen"
	junctions = plan.town.junctions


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


## Einzeln gebaute Schilder (Landmarks) nur zeichnen, solange man sie sieht: Schrift bis TEXT_SIGHT,
## Pfosten und Tafeln bis SIGN_SIGHT. Schatten werfen nur die Pfosten.
static func limit_sight(post: Node) -> void:
	for g: GeometryInstance3D in post.find_children("*", "GeometryInstance3D", true, false):
		g.visibility_range_end = TEXT_SIGHT if g is Label3D else SIGN_SIGHT
		if g.get_parent() != post:
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- Fahrbahn ---------------------------------------------------------------------------------

## Bereich zwischen den Kreuzungen, an denen die Straße selbst einmündet.
func _span(ri: int) -> Vector2:
	return junctions.span(ri)


## Halbe Fahrbahnbreite (side 1 = links). Alle Querschnitte, Bordsteine und Einmündungen fragen hier.
func _half(ri: int, s: float, side: float) -> float:
	return ground.ways.road_half(ri, s, side)


## Mittellinie des JunctionPlan. Für denselben Querschnitt wird sie oft hintereinander gebraucht.
func _axis(ri: int, s: float) -> PackedVector2Array:
	if ri != _axis_road or s != _axis_s:
		_axis_road = ri
		_axis_s = s
		_axis_last = junctions.axis(ri, s)
	return _axis_last


## Links der Straße (in Fahrtrichtung), in Kurven weich gedreht.
func _left(ri: int, s: float) -> Vector2:
	var d := _axis(ri, s)[1]
	return Vector2(d.y, -d.x)


static func _in_gap(s: float, gaps: Array[Vector2]) -> bool:
	for g in gaps:
		if s >= g.x and s <= g.y:
			return true
	return false


## Ist das Straßenende frei, also weder Kreuzung noch Übergang?
func _is_loose(ri: int, s: float) -> bool:
	var p := net.point_at(ri, s)
	for j in net.junctions:
		if ri in j.roads and p.distance_to(j.pos) < 2.5:
			return false
	return true


func _build_road(ri: int) -> void:
	var r: Dictionary = net.roads[ri]
	var nets := WorldBake.nets("road/%s" % r.id, _road_nets.bind(ri))
	add_child(nets[0].instance(look.paved, "Fahrbahn_%s" % r.id))
	if not nets[1].is_empty():
		add_child(nets[1].instance(look.paved, ("Gehweg_%s" if r.kind == RoadNetwork.TOWN else "Bankett_%s") % r.id))
	if not nets[2].is_empty():
		add_child(nets[2].instance(look.marks, "Linien_%s" % r.id))


## Fahrbahn, ihre Ränder und die Markierungen darauf.
func _road_nets(ri: int) -> Array[GroundMesh]:
	var r: Dictionary = net.roads[ri]
	var span := _span(ri)
	var mouths := junctions.mouths(ri)
	var road := GroundMesh.new()
	var rims := GroundMesh.new()
	var rows := _carriageway(road, ri, span, mouths)
	for m in mouths:
		_mouth(road, ri, m, rows)
	_rims(rims, road, ri, mouths)
	var marks := GroundMesh.new()
	_wear(marks, ri, span, true)
	if r.surface != RoadNetwork.GRAVEL:
		_draw_lines(marks, ri, junctions.lines(ri))
	_wear(marks, ri, span, false)
	for m in mouths:
		_spill(marks, ri, m)
	return [road, rims, marks]


## Belag der Fahrbahn wählen; rim = wie ihr Rand aussieht.
func _paint_road(g: GroundMesh, ri: int, sec: Dictionary) -> void:
	var r: Dictionary = net.roads[ri]
	var rim := GroundMesh.Rim.GUTTER if r.kind == RoadNetwork.TOWN else GroundMesh.Rim.SHOULDER
	g.paint(sec.surface, sec.age, rim, float(r.half) * 0.5 if float(r.width) >= LINES_FROM else 0.05)


## Baut den Streifen der Straße und gibt seine Querschnitte zurück (Bogenlängen).
func _carriageway(g: GroundMesh, ri: int, span: Vector2, mouths: Array[Dictionary]) -> PackedFloat32Array:
	var rows := PackedFloat32Array()
	# Wo sich der Rand an Einmündungen öffnet oder verzieht, braucht es eigene Querschnitte
	var cuts := junctions.cuts(ri)
	cuts.append_array([span.x + CORNER, span.y - CORNER])
	for m in mouths:
		cuts.append_array([float(m.from) - CORNER, float(m.to) + CORNER])
	for sec: Dictionary in ground.wear.sections[ri]:
		var a := maxf(sec.from, span.x)
		var b := minf(sec.to, span.y)
		if b - a < 0.05:
			continue
		_paint_road(g, ri, sec)
		for s in _refined(ri, _samples(a, b, SAMPLE, cuts)):
			rows.append(s)
			var pts := PackedVector3Array()
			var uv := PackedVector2Array()
			var edge := PackedVector2Array()
			for o: float in [_half(ri, s, 1.0), 0.0, -_half(ri, s, -1.0)]:
				if o != 0.0 and mouths.any(func(m: Dictionary) -> bool: return m.side == signf(o) and s > float(m.from) + 0.02 and s < float(m.to) - 0.02):
					var p := _cross(ri, s, o, 0.0)
					_raise(ri, s, signf(o), _seam_y(ri, s, Vector2(p.x, p.z)) - p.y)
				elif o != 0.0:
					_raise(ri, s, signf(o), 0.0)
				pts.append(_cross(ri, s, o, LIFT - _sink(s, span)))
				uv.append(Vector2(o, s))
				edge.append(Vector2(2.0 if o == 0.0 else _open(ri, signf(o), s, span, mouths), GroundMesh.FAR))
			g.row(pts, _repeat(_road_normal(ri, s), 3), uv, edge, _left(ri, s))
	return rows


## Am Ende einer Straße überlappt ihr Streifen den Asphalt der Einmündung. Lägen beide gleich hoch,
## flimmerten sie.
static func _sink(s: float, span: Vector2) -> float:
	return SINK * (1.0 - smoothstep(CORNER * 0.5, CORNER, minf(s - span.x, span.y - s)))


## Merkt sich, wie viel höher der Rand an diesem Querschnitt liegt als die Mitte (Einmündungen am Hang).
func _raise(ri: int, s: float, side: float, by: float) -> void:
	if not _rises.has([ri, side]):
		_rises[[ri, side]] = PackedVector2Array()
	_rises[[ri, side]].append(Vector2(s, by))


## Wie viel höher liegt die Fahrbahn hier? Genau wie das Netz gerade zwischen den Querschnitten, damit
## Linien und Flicken darauf liegen.
func _rise(ri: int, s: float, o: float) -> float:
	var list: PackedVector2Array = _rises.get([ri, signf(o)], PackedVector2Array())
	if list.size() < 2 or o == 0.0:
		return 0.0
	var i := clampi(list.bsearch(Vector2(s, -INF)), 1, list.size() - 1)
	var a := list[i - 1]
	var b := list[i]
	if a.y == 0.0 and b.y == 0.0:
		return 0.0
	var by := lerpf(a.y, b.y, clampf((s - a.x) / maxf(b.x - a.x, 0.001), 0.0, 1.0))
	return by * minf(absf(o) / net.half_at(ri, s), 1.0)


## Asphalt einer Einmündung zwischen den beiden runden Ecken; rows = Querschnitte der Hauptstraße.
func _mouth(g: GroundMesh, ri: int, m: Dictionary, rows: PackedFloat32Array) -> void:
	var mesh := junctions.mouth_mesh(m, rows)
	_paint_road(g, ri, ground.wear.section_at(ri, (float(m.from) + float(m.to)) * 0.5))
	var at := PackedVector3Array()
	var edge := PackedVector2Array()
	for p: Vector2 in mesh.points:
		at.append(Vector3(p.x, _mouth_y(m, p) + LIFT, p.y))
		var rim := CORNER
		for f: JunctionPlan.Fillet in [m.first, m.last]:
			for i in f.path.size() - 1:
				rim = minf(rim, Geometry2D.get_closest_point_to_segment(p, f.path[i], f.path[i + 1]).distance_to(p))
		edge.append(Vector2(rim, GroundMesh.FAR))
	g.faces(at, mesh.tris, func(p: Vector3) -> Vector2: return Vector2(100.0, p.x + p.z), edge)


## Höhe an einer Einmündung; am Hang liegt das Gelände dazwischen manchmal etwas höher. An den Nähten
## zu beiden Straßen zählt nur deren Höhe, sonst stünde dort eine Kante.
func _mouth_y(m: Dictionary, p: Vector2) -> float:
	var a: JunctionPlan.Arm = m.arm
	var host: int = (m.node as JunctionPlan.Crossing).host
	var y := junctions.height_near(m.node, p)
	var top := clampf(probe.height(p.x, p.y), y, y + 0.5)
	var on_host := net.nearest_on(host, p)
	var to_host := float(on_host.dist) - net.half_at(host, on_host.s)
	var to_gate := (net.point_at(a.road, a.at(a.gate)) - p).dot(net.direction_at(a.road, a.at(a.gate)) * a.side)
	top = lerpf(net.height_on(a.road, a.at(a.gate)), top, smoothstep(0.04, SEAM, to_gate))
	return lerpf(_seam_y(host, on_host.s, p), top, smoothstep(0.04, SEAM, to_host))


## Höhe am offenen Rand der Hauptstraße; steigt die Nebenstraße an, liegt das Gelände dort etwas höher.
func _seam_y(ri: int, s: float, p: Vector2) -> float:
	var y := net.height_on(ri, s)
	return clampf(probe.height(p.x, p.y), y, y + 0.15)


## Schotter, den Reifen von der unbefestigten Straße auf den Asphalt tragen: vom Ende des Asphalts aus
## immer dünner, in den Fahrspuren am weitesten.
func _spill(g: GroundMesh, ri: int, m: Dictionary) -> void:
	var a: JunctionPlan.Arm = m.arm
	if junctions.is_loose(ri) == junctions.is_loose(a.road):
		return
	var out := -1.0 if junctions.is_loose(a.road) else 1.0      # in diese Richtung (entlang des Arms) liegt Asphalt
	var half := net.half_at(a.road, a.at(a.gate)) + SPILL_SIDE
	var size := Vector2(half, SPILL * 0.5)
	g.brush(RoadWear.SPILL, Vector3(1.0, _dice(a.gate + m.from), float(net.roads[a.road].half) * 0.5 / 8.0))
	var n := ceili(SPILL / 0.7)
	for i in n + 1:
		var y := lerpf(-size.y, size.y, float(i) / n)
		var d := a.gate + out * (y + size.y - SPILL_BACK)
		var s := a.at(d)
		var pts := PackedVector3Array()
		var uv := PackedVector2Array()
		var edge := PackedVector2Array()
		for k in 7:
			var o := lerpf(half, -half, k / 6.0)
			var p := _cross(a.road, s, o, 0.0)
			if d < a.gate:
				p.y = _mouth_y(m, Vector2(p.x, p.z))
			pts.append(p + Vector3.UP * (MARK_LIFT + 0.012))
			uv.append(Vector2(o, y))
			edge.append(size)
		g.row(pts, _repeat(_road_normal(a.road, s), 7), uv, edge, _left(a.road, s))


## Abstand zum Rand der Fahrbahn: 0 am Bordstein, vor Einmündungen bis CORNER, denn dort geht der
## Asphalt weiter.
func _open(ri: int, side: float, s: float, span: Vector2, mouths: Array[Dictionary]) -> float:
	var e := 0.0
	for m in mouths:
		if float(m.side) == side:
			e = maxf(e, CORNER - maxf(maxf(float(m.from) - s, s - float(m.to)), 0.0))
	if span.x > 0.0:
		e = maxf(e, CORNER * 0.5 - (s - span.x))
	if span.y < float(net.roads[ri].length):
		e = maxf(e, CORNER * 0.5 - (span.y - s))
	return e


static func _repeat(v: Vector3, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(n)
	out.fill(v)
	return out


func _road_normal(ri: int, s: float) -> Vector3:
	var rise := net.height_on(ri, s + 1.0) - net.height_on(ri, s - 1.0)
	var d := net.direction_at(ri, s)
	return Vector3(-d.x * rise, 2.0, -d.y * rise).normalized()


# --- Linien und Spuren der Zeit -----------------------------------------------------------------

## Malt Linien auf die Straße, verwittert wie der Abschnitt, auf dem sie liegen. Jede Linie ist
## entweder ein Strich {"path": Punkte (s entlang der Straße, Versatz nach links), "width", "dash" =
## Vector2(Strich, Lücke) für gestrichelte} oder eine gefüllte Fläche {"shape": Eckpunkte (s, Versatz),
## konvex} für Pfeilspitzen, Dreiecke und Sperrflächen; dazu wahlweise "wear" (so viel stärker oder
## schwächer verwaschen als der Abschnitt).
func _draw_lines(g: GroundMesh, ri: int, list: Array[Dictionary]) -> void:
	for l in list:
		if l.has("shape"):
			var corners := PackedVector3Array()
			for c: Vector2 in l.shape:
				corners.append(_cross(ri, c.x, c.y, MARK_LIFT))
			var s: float = l.shape[0].x
			g.shape(RoadWear.LINE, corners, _paint(ri, s, l), _flat(_left(ri, s)), _road_normal(ri, s))
			continue
		var pts := _follow(l.path)
		if not l.has("dash"):
			_stroke(g, ri, pts, l)
			continue
		var dash: Vector2 = l.dash
		var at := 0.0
		var length := _measure(pts)
		while at + dash.x <= length:
			# Auf alten Abschnitten fehlt auch mal ein ganzer Strich
			var piece := _cut(pts, at, at + dash.x)
			var worn: float = ground.wear.section_at(ri, piece[0].x).paint
			if _dice(piece[0].x) > (worn - 0.55) * 0.5:
				_stroke(g, ri, piece, l)
			at += dash.x + dash.y


## Zufall je Linie, auf 10 cm gerundet: Die letzte Stelle von s fällt auf macOS und Linux verschieden aus und würde
## sonst einen ganz anderen Wert ergeben.
static func _dice(s: float) -> float:
	return fposmod(sin(snappedf(s, 0.1) * 12.9) * 437.5, 1.0)


## Aussehen einer Linie bei s: Stärke, Zufall, Abnutzung.
func _paint(ri: int, s: float, l: Dictionary) -> Vector3:
	var worn := clampf(float(ground.wear.section_at(ri, s).paint) + float(l.get("wear", 0.0)), 0.0, 1.0)
	if l.get("kind", -1) in RULES:
		worn = minf(worn, RULE_WORN)
	return Vector3(1.0, _dice(s), worn)


## Zwischenpunkte, damit eine lange Linie der Kurve folgt.
static func _follow(path: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array([path[0]])
	for i in path.size() - 1:
		var n := maxi(1, ceili(absf(path[i + 1].x - path[i].x) / SAMPLE))
		for k in n:
			out.append(path[i].lerp(path[i + 1], float(k + 1) / n))
	return out


static func _measure(pts: PackedVector2Array) -> float:
	var sum := 0.0
	for i in pts.size() - 1:
		sum += pts[i].distance_to(pts[i + 1])
	return sum


## Stück eines Linienzugs von a bis b Metern.
static func _cut(pts: PackedVector2Array, a: float, b: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var at := 0.0
	for i in pts.size() - 1:
		var step := pts[i].distance_to(pts[i + 1])
		if at + step > a and out.is_empty():
			out.append(pts[i].lerp(pts[i + 1], (a - at) / step))
		if not out.is_empty():
			if at + step >= b - 0.001:
				out.append(pts[i].lerp(pts[i + 1], (b - at) / step))
				return out
			out.append(pts[i + 1])
		at += step
	return out


func _stroke(g: GroundMesh, ri: int, pts: PackedVector2Array, l: Dictionary) -> void:
	var half := float(l.width) * 0.5
	var total := _measure(pts) * 0.5
	var at := -total
	var rim := PackedVector3Array()          # je Punkt beide Ränder der Linie
	for i in pts.size():
		var dir := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := Vector2(-dir.y, dir.x) * half
		rim.append(_cross(ri, pts[i].x - side.x, pts[i].y - side.y, MARK_LIFT))
		rim.append(_cross(ri, pts[i].x + side.x, pts[i].y + side.y, MARK_LIFT))
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var next := at + a.distance_to(b)
		var corners := PackedVector3Array([rim[i * 2], rim[i * 2 + 1], rim[i * 2 + 3], rim[i * 2 + 2]])
		g.mark(RoadWear.LINE, corners, Vector2(half, total), _paint(ri, a.x, l), _flat(_left(ri, a.x)), _road_normal(ri, a.x), Vector2(at, next))
		at = next


static func _flat(v: Vector2) -> Vector3:
	return Vector3(v.x, 0.0, v.y)


## Spuren aus RoadWear. first: was vor den Linien da war (alte Flicken, Risse), sonst der Rest.
func _wear(g: GroundMesh, ri: int, span: Vector2, first: bool) -> void:
	for m in ground.wear.marks:
		if int(m.road) != ri or float(m.s) < span.x or float(m.s) > span.y:
			continue
		if (m.kind in UNDER or (m.kind == RoadWear.Mark.PATCH and float(m.seed) < 0.55)) != first:
			continue
		var size: Vector2 = m.size
		if m.kind == RoadWear.Mark.POTHOLE:
			size *= 1.7                     # ringsum Risse und Krümel
		var right := _left(ri, m.s).rotated(m.yaw)
		var ahead := net.direction_at(ri, m.s).rotated(m.yaw)
		var mid := net.point_at(ri, m.s) + _left(ri, m.s) * float(m.o)
		var up := _road_normal(ri, m.s)
		var y := net.height_on(ri, m.s) + MARK_LIFT
		var corners := PackedVector3Array()
		var rises := PackedFloat32Array()
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var off := right * c.x * size.x + ahead * c.y * size.y
			rises.append(_rise(ri, float(m.s) + off.dot(net.direction_at(ri, m.s)), float(m.o) + off.dot(_left(ri, m.s))))
			corners.append(Vector3(mid.x + off.x, y + rises[-1] - (up.x * off.x + up.z * off.y) / up.y, mid.y + off.y))
		rises.sort()
		if rises[-1] - rises[0] > 0.02:     # läge schräg im Asphalt
			continue
		g.mark(m.kind, corners, size, Vector3(m.strength, m.seed, 0.0), _flat(right), up)


# --- Ränder: Bordstein und Gehweg, Bankett ----------------------------------------------------------

## Ränder einer Straße. Jeder Rand ist eine Folge von Punkten {"p", "n" (nach außen), "y", "s" (Meter
## entlang), "sec" (Abschnitt), "k" (Höhe des Bordsteins 0–1), "walk" (Gehweg ab hier), "bare"
## (Brücke: kein Bankett), "end" (Abstand zum freien Ende)}.
func _rims(g: GroundMesh, road: GroundMesh, ri: int, mouths: Array[Dictionary]) -> void:
	var r: Dictionary = net.roads[ri]
	var linked: Array[float] = []             # hier geht eine andere Straße nahtlos weiter
	for s: float in [0.0, r.length]:
		if _continues(ri, s):
			linked.append(s)
	var span := _span(ri)
	for side: float in [-1.0, 1.0]:
		var at := span.x
		for m in mouths:
			if m.side == side:
				_edge(g, ri, _straight(ri, side, at, m.from, linked))
				at = m.to
		_edge(g, ri, _straight(ri, side, at, span.y, linked))
	for m in mouths:
		for fillet: JunctionPlan.Fillet in [m.first, m.last]:
			_corner(g, ri, m, fillet)
	if r.kind == RoadNetwork.TOWN:
		for s: float in [0.0, r.length]:
			if _is_loose(ri, s):
				_cap(g, road, ri, s)


## Geht die Straße an diesem Ende in eine Landstraße über?
func _continues(ri: int, s: float) -> bool:
	for j in net.junctions:
		if j.link and ri in j.roads and absf(net.nearest_on(ri, j.pos).s - s) < 1.0:
			return j.roads.any(func(r: int) -> bool: return net.roads[r].kind == RoadNetwork.COUNTRY)
	return false


func _straight(ri: int, side: float, s0: float, s1: float, linked: Array[float]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if s1 - s0 < 0.05:
		return out
	var in_town: bool = net.roads[ri].kind == RoadNetwork.TOWN
	var low: Array[Vector2] = []             # Überwege, Auffahrten
	for node in junctions.nodes:
		for a in node.arms:
			if a.road == ri and a.cross != Vector2.ZERO:
				low.append(Vector2(minf(a.at(a.cross.x), a.at(a.cross.y)), maxf(a.at(a.cross.x), a.at(a.cross.y))))
	low.append_array(ground.ways.drops(ri, side))
	# Zur Landstraße hin läuft der Bordstein aus
	for end in linked:
		low.append(Vector2(end - 1.0, end + 1.0))
	var cuts := junctions.cuts(ri)
	for l in low:
		cuts.append_array([l.x - CURB_RAMP, l.x, l.y, l.y + CURB_RAMP])
	for sp: Dictionary in net.roads[ri].spans:
		cuts.append_array([float(sp.from) - WayPlan.ABUTMENT, float(sp.to) + WayPlan.ABUTMENT])
	for sec: Dictionary in ground.wear.sections[ri]:
		cuts.append(sec.to)
	for s in _refined(ri, _samples(s0, s1, SLAB if in_town else SAMPLE, cuts)):
		var k := 1.0
		for l in low:
			k = minf(k, smoothstep(0.0, CURB_RAMP, maxf(l.x - s, s - l.y)))
		# Wo die Fahrbahn breiter wird, steht der Bordstein schräg
		var grow := (_half(ri, s + 0.2, side) - _half(ri, s - 0.2, side)) / 0.4
		var n := (_left(ri, s) * side - _axis(ri, s)[1] * grow).normalized()
		var clear := ground.ways.to_structure(ri, s)       # auf Brücken bringt das Bauwerk seinen Rand mit
		var end := clampf(clear, 0.0, GroundMesh.FAR)
		for l in linked:
			end = minf(end, absf(l - s))
		out.append({"p": junctions.edge_point(ri, s, side), "n": n, "y": net.height_on(ri, s), "s": s,
			"sec": ground.wear.section_at(ri, s + 0.01), "k": maxf(k, CURB_LOW), "walk": in_town, "bare": clear < -0.01, "end": end})
	return out


## Runde Ecke zwischen Haupt- und Nebenstraße. Mündet eine Landstraße in den Ort, läuft der Bordstein aus
## und der Gehweg endet (mit Überweg erst dahinter).
func _corner(g: GroundMesh, ri: int, m: Dictionary, f: JunctionPlan.Fillet) -> void:
	var path: Array[Dictionary] = []
	var a: JunctionPlan.Arm = m.arm
	var away: Vector2 = m.node.pos + a.dir * 30.0
	var points := f.path.duplicate()
	if points[0].distance_to(away) < points[-1].distance_to(away):
		points.reverse()                     # immer von der Haupt- zur Nebenstraße
	var sec := ground.wear.section_at(ri, (float(m.from) + float(m.to)) * 0.5)
	var bare := ground.ways.to_structure(ri, (float(m.from) + float(m.to)) * 0.5) < 0.0
	for i in points.size():
		var p := points[i]
		path.append({"p": p, "n": (f.center - p).normalized(), "y": _mouth_y(m, p), "sec": sec, "walk": m.town, "bare": bare,
			"k": 1.0 if m.town else maxf(CURB_LOW, 1.0 - 1.2 * float(i) / (points.size() - 1)), "end": GroundMesh.FAR})
	var gate := a.at(a.gate)
	var side := signf(_left(a.road, gate).dot(points[-1] - net.point_at(a.road, gate)))
	if net.roads[a.road].kind == RoadNetwork.TOWN:
		# Nahtlos an den Gehweg der Nebenstraße, auch wenn sie gleich in eine Kurve geht
		path.append({"p": junctions.edge_point(a.road, gate, side), "n": _left(a.road, gate) * side, "y": net.height_on(a.road, gate), "sec": sec,
			"walk": m.town, "bare": bare, "k": 1.0, "end": GroundMesh.FAR})
	elif m.town:
		var length := a.stop + 1.2 - a.gate
		for s in _samples(0.0, length, SLAB):
			var at := a.at(a.gate + maxf(s, 0.05))
			path.append({"p": junctions.edge_point(a.road, at, side), "n": _left(a.road, at) * side, "y": net.height_on(a.road, at), "sec": sec, "walk": true, "bare": false,
				"k": 1.0 if s < a.cross.x - a.gate - 1.0 or s > a.cross.y - a.gate + 0.6 else CURB_LOW, "end": length - s})
	else:
		# Bankett bis zum eigenen Streifen der Nebenstraße, der oft erst ein Stück hinter der Ecke beginnt
		var verge: Array[Dictionary] = [path[-1]]
		var to := junctions.edge_point(a.road, gate, side)
		var n := ceili(points[-1].distance_to(to) / SLAB)
		for i in range(1, n + 1):
			var k := float(i) / n
			var p := points[-1].lerp(to, k)
			var out: Vector2 = (path[-1].n as Vector2).lerp(_left(a.road, gate) * side, k).normalized()
			verge.append({"p": p, "n": out, "y": _mouth_y(m, p), "sec": sec, "walk": false, "bare": bare, "k": CURB_LOW, "end": GroundMesh.FAR})
		if n > 0:
			_measured(verge)
			_verge(g, a.road, verge)
	_measured(path)
	_edge(g, ri, path)


## Trägt die Meter entlang des Rands ein.
static func _measured(path: Array[Dictionary]) -> void:
	var walked := 0.0
	for i in path.size():
		if i > 0:
			walked += path[i].p.distance_to(path[i - 1].p)
		path[i]["s"] = walked


## Runder Abschluss einer Straße, die im Ort endet.
func _cap(g: GroundMesh, road: GroundMesh, ri: int, s: float) -> void:
	var out := net.direction_at(ri, s) * (-1.0 if s == 0.0 else 1.0)
	var pos := net.point_at(ri, s)
	var half: float = _half(ri, s, 1.0)
	var sec := ground.wear.section_at(ri, s)
	var path: Array[Dictionary] = []
	var steps := CORNER_STEPS * 2
	for i in steps + 1:
		var n := out.rotated(PI * (float(i) / steps - 0.5))
		path.append({"p": pos + n * half, "n": n, "y": net.height_on(ri, s), "s": PI * half * i / steps, "sec": sec, "k": 1.0, "walk": true, "bare": false, "end": GroundMesh.FAR})
	_edge(g, ri, path)
	_fill(road, ri, sec, pos, half, path)


func _fill(road: GroundMesh, ri: int, sec: Dictionary, mid: Vector2, reach: float, path: Array[Dictionary]) -> void:
	_paint_road(road, ri, sec)
	var rim := PackedVector3Array()
	for e in path:
		rim.append(_out(e, 0.0, LIFT))
	road.fan(Vector3(mid.x, float(path[0].y) + LIFT, mid.y), reach, rim, func(p: Vector3) -> Vector2: return Vector2(100.0, p.x + p.z))


## Punkt im Abstand o hinter dem Fahrbahnrand.
static func _out(e: Dictionary, o: float, lift: float) -> Vector3:
	var q: Vector2 = e.p + e.n * o
	return Vector3(q.x, e.y + lift, q.y)


func _edge(g: GroundMesh, ri: int, path: Array[Dictionary]) -> void:
	if path.is_empty():
		return
	if net.roads[ri].kind == RoadNetwork.TOWN:
		for part in _off_structures(path):
			_curb(g, part)
			_walk(g, part)
	else:
		_verge(g, ri, path)


## Stücke eines Rands, die nicht auf einem Bauwerk liegen.
static func _off_structures(path: Array[Dictionary]) -> Array[Array]:
	var out: Array[Array] = [[]]
	for e in path:
		if not e.bare:
			out[-1].append(e)
		elif not out[-1].is_empty():
			out.append([])
	return out.filter(func(part: Array) -> bool: return part.size() > 1)


func _curb(g: GroundMesh, path: Array) -> void:
	g.paint(&"curb", 0.55, GroundMesh.Rim.HARD)
	for e: Dictionary in path:
		var pts := PackedVector3Array()
		var norms := PackedVector3Array()
		var uv := PackedVector2Array()
		for c: Array in CURB_PROFILE:
			pts.append(_out(e, c[0], LIFT + CURB_HEIGHT * float(c[1]) * float(e.k)))
			norms.append(Vector3(e.n.x * c[2], c[3], e.n.y * c[2]).normalized())
			uv.append(Vector2(c[0] + 1.8, e.s))
		g.row(pts, norms, uv, _edges(pts.size(), GroundMesh.FAR), e.n)


static func _edges(n: int, v: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(n)
	out.fill(Vector2(v, v))
	return out


## Gehweg aus Platten; außen wächst das Gras über die Kante.
func _walk(g: GroundMesh, path: Array) -> void:
	var surface := &""
	for i in path.size():
		var e: Dictionary = path[i]
		if not e.walk:
			return
		for turn in 2:
			if turn == 1:
				if e.sec.walk == surface:
					break
				surface = e.sec.walk
				g.paint(surface, clampf(float(e.sec.age) * 0.8, 0.2, 0.8), GroundMesh.Rim.GRASS)
			elif surface == &"":
				continue
			var pts := PackedVector3Array()
			var norms := PackedVector3Array()
			var uv := PackedVector2Array()
			var edge := PackedVector2Array()
			for o: float in [WALK_FROM, StreetPlan.WALK, StreetPlan.WALK + WayPlan.MARGIN]:
				var p := _out(e, o, WALK_LIFT)
				if o > StreetPlan.WALK:
					p.y = probe.height(p.x, p.z) - WayPlan.SINK
				elif o == StreetPlan.WALK:
					p.y += _tilt(e)
				pts.append(p)
				norms.append(probe.normal(p.x, p.z))
				uv.append(Vector2(o - StreetPlan.CURB, e.s))
				edge.append(Vector2(StreetPlan.WALK - o, e.end))
			g.row(pts, norms, uv, edge, e.n)


## Am Hang liegt der Gehweg außen etwas höher, sonst wüchse der Hang durch die Platten. Gefragt wird auch
## vor, hinter und innerhalb der Kante, damit kein Grat zwischen zwei Querschnitten hindurchschaut.
func _tilt(e: Dictionary) -> float:
	var up := 0.0
	for o: float in [StreetPlan.WALK, StreetPlan.WALK * 0.62]:
		for along: float in [-SLAB * 0.5, 0.0, SLAB * 0.5]:
			var p := _out(e, o, WALK_LIFT)
			var over := probe.height(p.x - e.n.y * along, p.z + e.n.x * along) + WALK_OVER - p.y
			up = maxf(up, over * (StreetPlan.WALK - WALK_FROM) / (o - WALK_FROM))
	return minf(up, WALK_TILT)


## Rand einer Landstraße: Der Asphalt bricht aus, dahinter Schotter und dann Gras.
func _verge(g: GroundMesh, ri: int, path: Array[Dictionary]) -> void:
	var sec := {}
	for e in path:
		if e.bare:
			sec = {}
			continue
		for turn in 2:
			if turn == 1:
				if e.sec == sec:
					break
				sec = e.sec
				_paint_road(g, ri, sec)
			elif sec.is_empty():
				continue
			var pts := PackedVector3Array([_out(e, 0.0, LIFT)])
			var norms := PackedVector3Array([probe.normal(e.p.x, e.p.y)])
			var uv := PackedVector2Array([Vector2(50.0, e.s)])
			var edge := PackedVector2Array([Vector2(0.0, GroundMesh.FAR)])
			for v: Array in VERGE:
				var p := _out(e, v[0], 0.0)
				p.y = probe.height(p.x, p.z) + float(v[1])
				pts.append(p)
				norms.append(probe.normal(p.x, p.z))
				uv.append(Vector2(50.0, e.s))
				edge.append(Vector2(-float(v[0]), GroundMesh.FAR))
			g.row(pts, norms, uv, edge, e.n)


## Stützstellen von s0 bis s1; cuts sind Stellen, die auf jeden Fall dabei sind.
static func _samples(s0: float, s1: float, step: float, cuts := PackedFloat32Array()) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var s := s0
	while s < s1 - 0.01:
		out.append(s)
		s += step
	out.append(s1)
	for c in cuts:
		if c > s0 + 0.01 and c < s1 - 0.01 and absf(out[out.bsearch(c)] - c) > 0.01 and absf(out[out.bsearch(c) - 1] - c) > 0.01:
			out.insert(out.bsearch(c), c)
	return out


## Zwischen zwei Querschnitten ändert sich die Richtung höchstens um BEND, sonst werden enge Kurven eckig.
func _refined(ri: int, samples: PackedFloat32Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in samples.size() - 1:
		var a := samples[i]
		var b := samples[i + 1]
		var n := clampi(ceili(absf(_axis(ri, a)[1].angle_to(_axis(ri, b)[1])) / BEND), 1, 4)
		for k in n:
			out.append(lerpf(a, b, float(k) / n))
	out.append(samples[-1])
	return out


## Punkt quer zur Straße: o > 0 = links (in Fahrtrichtung), Höhe = Fahrbahn + lift.
func _cross(ri: int, s: float, o: float, lift: float) -> Vector3:
	var at := _axis(ri, s)
	var q := at[0] + Vector2(at[1].y, -at[1].x) * o
	return Vector3(q.x, net.height_on(ri, s) + _rise(ri, s, o) + lift, q.y)


# --- Schilder -------------------------------------------------------------------------

## Straßenschilder (und Wegweiser) an jeder Ecke, an der eine Straße abzweigt.
func _junction_signs(j: Dictionary, ji: int) -> void:
	var host: int = j.host
	var host_dir := net.direction_at(host, net.nearest_on(host, j.pos).s)
	# Alle Richtungen der Kreuzung hängen am ersten Mast, übereinander
	var stack := _targets(ji, -1)
	for bi: int in j.roads:
		if bi == host:
			continue
		var b: Dictionary = net.roads[bi]
		var sb: float = net.nearest_on(bi, j.pos).s
		var out := net.direction_at(bi, sb)
		var from_end := sb > 1.0
		if from_end:
			out = -out
		if posts == null and b.to != "":
			stack = [{"dir": out, "text": "%s · %.1f km" % [tr(b.to), b.length / 1000.0]}]
		# An der Ecke rechts der abzweigenden Straße, hinter dem Gehweg
		var lift := mast_lift(stack.size())
		var post := _post(junctions.corner_post(ji, bi), lift)
		_blade(post, BLADE_HIGH, host_dir, tr(net.roads[host].name), SIGN_GREEN, lift)
		_blade(post, BLADE_LOW, out, tr(b.name), SIGN_GREEN, lift)
		_fingers(post, stack, lift)
		stack = []


## Ziele je Ausfahrt einer Kreuzung für einen Mast (except = diese Straße auslassen, -1 = keine).
func _targets(ji: int, except: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if posts == null:
		return out
	for ex in posts.exits(ji):
		if ex.road == except:
			continue
		for t: Dictionary in (ex.targets as Array).slice(0, FINGER_TARGETS):
			if out.size() < FINGER_MAX:
				out.append({"dir": ex.dir, "text": "%s · %s" % [tr(t.name), distance_text(t.dist)]})
	return out


## Um so viel ist ein Mast länger, damit auch der unterste von count Wegweisern über den Hecken hängt.
static func mast_lift(count: int) -> float:
	return maxf(0.0, FINGER_LOW + (count - 1) * FINGER_STEP - FINGER_Y)


## Wegweiser an einem Mast, von oben nach unten.
func _fingers(post: Vector3, stack: Array[Dictionary], lift: float) -> void:
	for i in stack.size():
		_finger(post, FINGER_Y + lift - i * FINGER_STEP, stack[i].dir, stack[i].text)


## Entfernung auf Schildern: unter 1 km auf 10 m gerundet, darüber in km.
static func distance_text(m: float) -> String:
	if m < 10.0:
		return "%d m" % roundi(m)
	if m < 950.0:
		return "%d m" % (roundi(m / 10.0) * 10)
	return "%.1f km" % (m / 1000.0)


## Platz für den Mast vor dem Übergang in die nächste Straße: rechts hinter dem Gehweg.
static func link_post(roads: RoadNetwork, j: Dictionary) -> Vector2:
	var dir := roads.direction_at(j.host, roads.nearest_on(j.host, j.pos).s)
	return j.pos - dir * 14.0 + Vector2(-dir.y, dir.x) * (float(roads.roads[j.host].half) + 1.6)


## Wegweiser kurz vor dem Übergang in die nächste Straße (Main Street → Lakeshore Road).
func _link_sign(j: Dictionary, ji: int) -> void:
	var nxt: int = j.roads[1]
	var b: Dictionary = net.roads[nxt]
	if b.to == "" and posts == null:
		return
	var host: int = j.host
	var dir := net.direction_at(host, net.nearest_on(host, j.pos).s)
	# Nur nach vorn: wer hier steht, kommt von der Hauptstraße
	var stack := _targets(ji, host)
	if posts == null:
		stack = [{"dir": dir, "text": "%s · %.1f km" % [tr(b.to), b.length / 1000.0]}]
	var lift := mast_lift(stack.size())
	var post := _post(link_post(net, j), lift)
	_fingers(post, stack, lift)
	_blade(post, BLADE_LOW, dir, tr(b.name), SIGN_GREEN, lift)


## Mast an dieser Stelle, um lift länger als üblich; gibt seinen Fuß zurück, an dem Schilder und
## Wegweiser hängen.
func _post(pos: Vector2, lift := 0.0) -> Vector3:
	var foot := Vector3(pos.x, layout.height(pos.x, pos.y), pos.y)
	_mark = BreakMark.kit(&"sign_post", Transform3D(Basis(), foot))
	_part(&"sign_post", Transform3D(Basis.from_scale(Vector3(1, (POLE + lift) / POLE, 1)), foot))
	return foot


func _part(piece: StringName, xf: Transform3D, color := Color.WHITE) -> void:
	_parts.append({"piece": piece, "xf": xf, "color": color, "mark": _mark})


## Lage eines Schilds in Höhe y am Mast, +X zeigt entlang der Straße.
static func _arm(post: Vector3, y: float, dir: Vector2) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(-dir.y, dir.x)), post + Vector3(0, y, 0))


## Straßenschild: Schild längs zur Straße, Text auf beiden Seiten.
func _blade(post: Vector3, y: float, dir: Vector2, text: String, color: Color, lift := 0.0) -> void:
	var arm := _arm(post, y + lift, dir)
	var mid := _text_width(text) + 0.3 - 2.0 * BLADE_END
	_part(&"blade_mid", arm.scaled_local(Vector3(mid, 1, 1)), color)
	_part(&"blade_end", arm.translated_local(Vector3(mid * 0.5, 0, 0)), color)
	_part(&"blade_end", arm.translated_local(Vector3(-mid * 0.5, 0, 0)).rotated_local(Vector3.UP, PI), color)
	if y == BLADE_HIGH:
		_part(&"sign_joint", _arm(post, (BLADE_LOW + BLADE_HIGH) * 0.5 + lift, dir))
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
