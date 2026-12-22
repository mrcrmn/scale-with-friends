class_name RoadMarks
extends RefCounted
## Fahrbahnmarkierungen aller Straßen aus dem JunctionPlan, ohne Nodes. Jede Markierung ist ein Strich
## {"kind", "path" (Punkte: s entlang der Straße, Versatz nach links), "width", "dash" (Vector2(Strich,
## Lücke), nur gestrichelte)} oder eine gefüllte Fläche {"kind", "shape" (Eckpunkte, konvex)}.
## kind ist JunctionPlan.Line. RoadBuilder malt sie auf den Belag.

const FROM_WIDTH := 5.0            ## schmalere Straßen haben keine Mittellinie
const LINE := JunctionPlan.LINE
const THICK := 0.5                 ## Haltelinie
const SOLID := 13.0                ## durchgezogene Mittellinie vor einer Haltelinie
const BEND := 72.0                 ## in engeren Kurven auf dem Land nicht überholen
const HATCH_STEP := 2.2
const LANE_DASH := Vector2(1.5, 1.5)
const EDGE_DASH := Vector2(0.6, 0.6)
const ARROW := 3.4                 ## Länge eines Pfeils

var plan: JunctionPlan
var net: RoadNetwork


func _init(junctions: JunctionPlan) -> void:
	plan = junctions
	net = plan.net


func of_road(ri: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var r: Dictionary = net.roads[ri]
	if r.get("surface", &"asphalt") == &"gravel":
		return out
	var arms := _arms(ri)
	if float(r.width) >= FROM_WIDTH:
		_center(out, ri, arms)
	for e: Array in arms:
		var n: JunctionPlan.Crossing = e[0]
		var a: JunctionPlan.Arm = e[1]
		if a.store > 0.0:
			_pocket(out, ri, n, a)
		_front(out, ri, n, a)
		if a.cross != Vector2.ZERO:
			_zebra(out, ri, a)
	for n in plan.nodes:
		if n.kind == JunctionPlan.Kind.RING and n.host == ri:
			_ring(out, ri, n)
		if n.kind == JunctionPlan.Kind.RING:
			for a in n.arms:
				if a.road == ri:
					_splitter(out, a)
	if r.kind == RoadNetwork.COUNTRY:
		_edges(out, ri, arms)
	return out


func _arms(ri: int) -> Array:
	var out := []
	for n in plan.nodes:
		if n.kind == JunctionPlan.Kind.LINK:
			continue
		for a in n.arms:
			if a.road == ri:
				out.append([n, a])
	return out


static func _stroke(kind: JunctionPlan.Line, path: PackedVector2Array, width: float, dash := Vector2.ZERO) -> Dictionary:
	var l := {"kind": kind, "path": path, "width": width}
	if dash != Vector2.ZERO:
		l["dash"] = dash
	return l


static func _shape(kind: JunctionPlan.Line, corners: PackedVector2Array) -> Dictionary:
	return {"kind": kind, "shape": corners}


# --- Mittellinie -------------------------------------------------------------------------------

## Von der Mitte aus: keine Linie auf der Kreuzung und an Aufweitungen, durchgezogen vor Haltelinien
## und in engen Kurven, sonst gestrichelt.
func _center(out: Array[Dictionary], ri: int, arms: Array) -> void:
	var length: float = net.roads[ri].length
	var none: Array[Vector2] = []
	var solid: Array[Vector2] = []
	var span := plan.span(ri)
	if span.x > 0.0:
		none.append(Vector2(-1.0, span.x))
	if span.y < length:
		none.append(Vector2(span.y, length + 1.0))
	for e: Array in arms:
		var n: JunctionPlan.Crossing = e[0]
		var a: JunctionPlan.Arm = e[1]
		var bare := a.stop
		if n.kind == JunctionPlan.Kind.PRIORITY and a.host and a.cross == Vector2.ZERO:
			bare = 0.0                     # auf der Vorfahrtstraße läuft die Leitlinie durch
		if n.kind == JunctionPlan.Kind.RING:
			bare = JunctionPlan.RING_R + 9.5
		if a.store > 0.0:
			bare = a.store + a.taper - 1.0
		if bare > 0.0:
			none.append(_range(a, -0.1, bare))
		if n.kind != JunctionPlan.Kind.RIGHT_FIRST and (bare > 0.0 or a.store > 0.0):
			solid.append(_range(a, 0.0, bare + SOLID))
	if net.roads[ri].kind == RoadNetwork.COUNTRY:
		for b in plan.bends(ri, BEND):
			solid.append(Vector2(float(b.from) - 12.0, float(b.to) + 12.0))
	for sp: Dictionary in net.roads[ri].get("spans", []):
		if sp.kind == &"tunnel":
			solid.append(Vector2(float(sp.from) - 15.0, float(sp.to) + 15.0))
	var cuts := PackedFloat32Array([0.6, length - 0.6])
	for v: Vector2 in none + solid:
		cuts.append_array([clampf(v.x, 0.6, length - 0.6), clampf(v.y, 0.6, length - 0.6)])
	cuts.sort()
	var from := cuts[0]
	var was := -1
	for i in range(1, cuts.size()):
		var mid := (cuts[i - 1] + cuts[i]) * 0.5
		var now := 0 if _inside(none, mid) else (2 if _inside(solid, mid) else 1)
		if cuts[i] - cuts[i - 1] < 0.01:
			continue
		if now != was:
			_center_piece(out, was, from, cuts[i - 1])
			from = cuts[i - 1]
			was = now
	_center_piece(out, was, from, cuts[-1])


static func _range(a: JunctionPlan.Arm, d0: float, d1: float) -> Vector2:
	return Vector2(minf(a.at(d0), a.at(d1)), maxf(a.at(d0), a.at(d1)))


static func _inside(list: Array[Vector2], s: float) -> bool:
	for v in list:
		if s > v.x and s < v.y:
			return true
	return false


func _center_piece(out: Array[Dictionary], kind: int, from: float, to: float) -> void:
	if kind <= 0 or to - from < 1.5:
		return
	var path := PackedVector2Array([Vector2(from, 0.0), Vector2(to, 0.0)])
	out.append(_stroke(JunctionPlan.Line.CENTER, path, LINE, Vector2.ZERO if kind == 2 else JunctionPlan.DASH))


# --- Aufweitung ----------------------------------------------------------------------------------

func _pocket(out: Array[Dictionary], ri: int, n: JunctionPlan.Crossing, a: JunctionPlan.Arm) -> void:
	var end := a.store + a.taper
	var half := JunctionPlan.TURN_LANE * 0.5
	var against := PackedVector2Array()        # zum Gegenverkehr
	var beside := PackedVector2Array()         # zur eigenen Spur
	for d in JunctionPlan._steps(a.stop, end, 1.5):
		var x := half * plan.pocket_at(ri, a.at(d))
		against.append(a.spot(d, -x))
		beside.append(a.spot(d, x))
	out.append(_stroke(JunctionPlan.Line.CENTER, against, LINE))
	if a.turns.has(&"left"):
		# Durchgezogen im Stauraum, davor kurze Striche zum Einordnen
		var solid := minf(a.stop + 9.0, a.store - 2.0)
		var near := PackedVector2Array()
		var far := PackedVector2Array()
		for d in JunctionPlan._steps(a.stop, solid, 1.5):
			near.append(a.spot(d, half))
		for d in JunctionPlan._steps(solid + 1.0, a.store + a.taper * 0.55, 1.5):
			far.append(a.spot(d, half * plan.pocket_at(ri, a.at(d))))
		out.append(_stroke(JunctionPlan.Line.LANE, near, LINE))
		out.append(_stroke(JunctionPlan.Line.LANE, far, LINE, LANE_DASH))
		var spots := [a.stop + 3.0]
		if a.store - a.stop > 12.5:
			spots.append(a.store - ARROW - 0.6)
		for d: float in spots:
			_arrow(out, a, d, 0.0, [&"left"])
			var others: Array[StringName] = []
			for t: StringName in [&"ahead", &"right"]:
				if a.turns.has(t):
					others.append(t)
			_arrow(out, a, d, plan.lane_offset(ri, a.at(d)), others)
	else:
		# Niemand biegt hier links ab: Sperrfläche
		out.append(_stroke(JunctionPlan.Line.CENTER, beside, LINE))
		var d := a.stop + 0.4
		while d < end - 2.0:
			var w := half * plan.pocket_at(ri, a.at(d + 0.6)) - 0.12
			if w > 0.25:
				var lean := w * 1.1
				out.append(_shape(JunctionPlan.Line.HATCH, PackedVector2Array([a.spot(d, -w), a.spot(d + 0.45, -w),
					a.spot(d + 0.45 + lean, w), a.spot(d + lean, w)])))
			d += HATCH_STEP


## Pfeil auf der Spur mit Mitte x; die Spitze zeigt zur Kreuzung, d = Abstand der Spitze.
func _arrow(out: Array[Dictionary], a: JunctionPlan.Arm, d: float, x: float, turns: Array) -> void:
	const W := 0.09
	var put := func(points: Array) -> void:
		var list := PackedVector2Array()
		for p: Vector2 in points:
			list.append(a.spot(d + ARROW - p.y, x + p.x))
		out.append(_shape(JunctionPlan.Line.ARROW, list))
	if turns.has(&"ahead") or turns.is_empty():
		put.call([Vector2(-W, 0.0), Vector2(W, 0.0), Vector2(W, 2.2), Vector2(-W, 2.2)])
		put.call([Vector2(-0.36, 2.2), Vector2(0.36, 2.2), Vector2(0.0, ARROW)])
	for t: StringName in [&"left", &"right"]:
		if not turns.has(t):
			continue
		var k := -1.0 if t == &"left" else 1.0
		if turns.has(&"ahead"):
			put.call([Vector2(0.0, 0.55), Vector2(0.0, 0.95), Vector2(k * 0.5, 1.75), Vector2(k * 0.5, 1.4)])
			put.call([Vector2(k * 0.5, 0.95), Vector2(k * 0.5, 2.2), Vector2(k * 0.98, 1.58)])
		else:
			put.call([Vector2(-W, 0.0), Vector2(W, 0.0), Vector2(W, 1.7), Vector2(-W, 1.9)])
			put.call([Vector2(-k * W, 1.9), Vector2(k * W, 1.6), Vector2(k * 0.42, 2.3), Vector2(k * 0.42, 2.65)])
			put.call([Vector2(k * 0.42, 1.75), Vector2(k * 0.42, 3.2), Vector2(k * 0.98, 2.48)])


# --- Vor der Kreuzung --------------------------------------------------------------------------------

func _front(out: Array[Dictionary], ri: int, n: JunctionPlan.Crossing, a: JunctionPlan.Arm) -> void:
	var inner := -JunctionPlan.TURN_LANE * 0.5 if a.has_pocket() else (JunctionPlan.TURN_LANE * 0.5 if a.store > 0.0 else 0.0)
	var edge := net.half_at(ri, a.at(a.stop)) - 0.18
	if float(net.roads[ri].width) < FROM_WIDTH and n.kind != JunctionPlan.Kind.RIGHT_FIRST:
		inner = 0.2
	match n.kind:
		JunctionPlan.Kind.SIGNAL:
			out.append(_stroke(JunctionPlan.Line.STOP, PackedVector2Array([a.spot(a.stop + THICK * 0.5, inner + 0.08), a.spot(a.stop + THICK * 0.5, edge)]), THICK))
		JunctionPlan.Kind.PRIORITY:
			if a.rule == JunctionPlan.Rule.STOP:
				out.append(_stroke(JunctionPlan.Line.STOP, PackedVector2Array([a.spot(a.stop + THICK * 0.5, inner + 0.08), a.spot(a.stop + THICK * 0.5, edge)]), THICK))
				_word(out, a, a.stop + 1.7, a.base * 0.5)
			elif a.rule == JunctionPlan.Rule.YIELD:
				var x := inner + 0.42
				while x + 0.28 < edge:
					out.append(_shape(JunctionPlan.Line.YIELD, PackedVector2Array([a.spot(a.stop, x - 0.25), a.spot(a.stop, x + 0.25), a.spot(a.stop + 0.65, x)])))
					x += 0.72
			elif a.cross != Vector2.ZERO:
				out.append(_stroke(JunctionPlan.Line.STOP, PackedVector2Array([a.spot(a.stop + 0.1, inner + 0.12), a.spot(a.stop + 0.1, edge)]), 0.3, Vector2(0.5, 0.35)))


## „STOP“ in gestreckten Blockbuchstaben, lesbar für den, der auf die Linie zufährt.
func _word(out: Array[Dictionary], a: JunctionPlan.Arm, d: float, x: float) -> void:
	const H := 1.5
	const W := 0.4
	const V := 0.1                         # Strichbreite quer
	const U := 0.22                        # Strichbreite längs
	const M := (H - U) * 0.5
	const GLYPHS := [
		[Rect2(0, 0, W, U), Rect2(W - V, U, V, M - U), Rect2(0, M, W, U), Rect2(0, M + U, V, M - U), Rect2(0, H - U, W, U)],
		[Rect2(0, H - U, W, U), Rect2((W - V) * 0.5, 0, V, H - U)],
		[Rect2(0, 0, W, U), Rect2(0, H - U, W, U), Rect2(0, U, V, H - 2.0 * U), Rect2(W - V, U, V, H - 2.0 * U)],
		[Rect2(0, 0, V, H), Rect2(V, H - U, W - V, U), Rect2(V, M, W - V, U), Rect2(W - V, M + U, V, M - U)],
	]
	var at := x - (W * 4.0 + 0.16 * 3.0) * 0.5
	for glyph: Array in GLYPHS:
		for r: Rect2 in glyph:
			var list := PackedVector2Array()
			for p: Vector2 in [r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]:
				list.append(a.spot(d + H - p.y, at + p.x))
			out.append(_shape(JunctionPlan.Line.WORD, list))
		at += W + 0.16


func _zebra(out: Array[Dictionary], ri: int, a: JunctionPlan.Arm) -> void:
	var half := net.half_at(ri, a.at(a.cross.x))
	var n := maxi(3, roundi((2.0 * half - 0.9) / 1.0))
	for i in n + 1:
		var x := lerpf(-half + 0.5, half - 0.5, float(i) / n)
		out.append(_stroke(JunctionPlan.Line.CROSSING, PackedVector2Array([a.spot(a.cross.x, x), a.spot(a.cross.y, x)]), 0.5))


# --- Kreisverkehr ---------------------------------------------------------------------------------------

## Alles in den Koordinaten der durchgehenden Straße, auch an der Einmündung.
func _ring(out: Array[Dictionary], ri: int, n: JunctionPlan.Crossing) -> void:
	var inner := PackedVector2Array()
	for i in 49:
		inner.append(project(ri, n.pos + Vector2.from_angle(TAU * i / 48.0) * (JunctionPlan.RING_ISLAND + 0.45)))
	out.append(_stroke(JunctionPlan.Line.EDGE, inner, 0.14))
	for a in n.arms:
		var right := Vector2(a.dir.y, -a.dir.x)          # rechts für den, der hineinfährt
		var yield_line := PackedVector2Array()
		var reach := JunctionPlan.RING_R + 0.2
		var from := asin(1.35 / reach)
		var to := asin((a.base + 1.55) / reach)
		for i in 9:
			var w := lerpf(from, to, i / 8.0)
			yield_line.append(project(ri, n.pos + (a.dir * cos(w) + right * sin(w)) * reach))
		out.append(_stroke(JunctionPlan.Line.YIELD, yield_line, 0.42, Vector2(0.55, 0.4)))


## Leitlinien um die Verkehrsinsel einer Zufahrt; sie gehören zur Straße des Arms und folgen ihrer Höhe.
func _splitter(out: Array[Dictionary], a: JunctionPlan.Arm) -> void:
	for side: float in [-1.0, 1.0]:
		var path := PackedVector2Array()
		for i in 9:
			var d := lerpf(JunctionPlan.RING_R + 0.9, JunctionPlan.RING_R + 10.0, i / 8.0)
			path.append(Vector2(a.at(d), a.side * side * splitter_half(d)))
		out.append(_stroke(JunctionPlan.Line.EDGE, path, 0.14))


## Halbe Breite der Verkehrsinsel (samt Rand) im Abstand d von der Mitte des Kreisverkehrs.
static func splitter_half(d: float) -> float:
	return 1.3 * (1.0 - smoothstep(JunctionPlan.RING_R + 0.5, JunctionPlan.RING_R + 10.0, d))


## Weltpunkt als (s, Versatz nach links) einer Straße.
func project(ri: int, p: Vector2) -> Vector2:
	var s: float = net.nearest_on(ri, p).s
	var d := net.direction_at(ri, s)
	return Vector2(s, Vector2(d.y, -d.x).dot(p - net.point_at(ri, s)))


# --- Randlinien auf dem Land ---------------------------------------------------------------------------------

func _edges(out: Array[Dictionary], ri: int, arms: Array) -> void:
	var length: float = net.roads[ri].length
	var span := plan.span(ri)
	var ring: Array[Vector2] = []
	for e: Array in arms:
		if (e[0] as JunctionPlan.Crossing).kind == JunctionPlan.Kind.RING:
			ring.append(_range(e[1], -0.1, (e[1] as JunctionPlan.Arm).corner))
	for side: float in [-1.0, 1.0]:
		var open: Array[Vector2] = ring.duplicate()
		for m in plan.mouths(ri):
			if float(m.side) == side:
				open.append(Vector2(m.from, m.to))
				var kind := (m.node as JunctionPlan.Crossing).kind
				if kind == JunctionPlan.Kind.PRIORITY:
					# Über die Einmündung hinweg nur kurze Striche
					out.append(_edge(ri, side, m.from, m.to, EDGE_DASH))
		open.sort()
		var s := span.x
		for v in open:
			if v.x - s > 1.0:
				out.append(_edge(ri, side, s, v.x))
			s = maxf(s, v.y)
		if minf(span.y, length) - s > 1.0:
			out.append(_edge(ri, side, s, minf(span.y, length)))


func _edge(ri: int, side: float, from: float, to: float, dash := Vector2.ZERO) -> Dictionary:
	var path := PackedVector2Array()
	for s in JunctionPlan._steps(from, to, 2.0):
		path.append(Vector2(s, side * (net.half_at(ri, s) - JunctionPlan.EDGE_INSET)))
	return _stroke(JunctionPlan.Line.EDGE, path, 0.14, dash)
