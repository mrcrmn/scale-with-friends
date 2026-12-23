class_name GroundDetail
extends Node3D
## Zeichnet, was der GroundPlan neben den Straßen vorsieht: Auffahrten, Höfe, Wege zur Haustür,
## Streifen an Hauswänden und Trampelpfade. Alles sind Bänder, die dem Gelände folgen und deren Saum
## außen in den Boden taucht; dort zeigen sie dieselbe Wiese wie das Gelände.

const TILE := 160.0
const STEP := 1.6
const SKIRT_LIFT := 0.024        ## knapp unter den Wegen, aber über deren Saum: sonst klafft daneben ein Grasspalt
const FRAY := 0.46               ## so weit bleibt der Saum über dem Gelände; sonst schneidet es die Fransen gerade ab
const HEM := 0.58                ## und hier endet er: paved.gdshader franst Kies und Erde bis 0,53 m aus
const MARK_LIFT := 0.005

var plan: GroundPlan
var look: GroundLook
var probe: GroundProbe
var _tiles := {}                 ## Vector2i → GroundMesh, solange gebaut wird
var _fields := {}                ## Vector2i → GroundMesh.fields()


func _init(ground: GroundPlan, materials: GroundLook, height_probe: GroundProbe) -> void:
	plan = ground
	look = materials
	probe = height_probe
	name = "Boden"


func _ready() -> void:
	WorldBake.plan("yards", self, [&"_fields"], _build)
	for key: Vector2i in _fields:
		add_child(GroundMesh.of(_fields[key]).instance(look.paved, "Boden_%d_%d" % [key.x, key.y]))
	_fields.clear()
	add_child(_yard_marks())


func _build() -> void:
	for sk in plan.skirts:
		_skirt(sk)
	for tr in plan.trails:
		_trail(tr)
	for w in plan.ways.ways:
		_way(w)
	for key: Vector2i in _tiles:
		if not _tiles[key].is_empty():
			_fields[key] = (_tiles[key] as GroundMesh).fields()
	_tiles.clear()


func _yard_marks() -> MeshInstance3D:
	var g := GroundMesh.new()
	for m in plan.yard_marks():
		var corners := PackedVector3Array()
		for p: Vector2 in m.pts:
			var t: float = m.way.length - absf((p - (m.way.line as PackedVector2Array)[-1]).dot(((m.way.line as PackedVector2Array)[-1] - m.way.line[0]).normalized()))
			corners.append(Vector3(p.x, plan.ways.height(m.way, t, p, probe.height) + MARK_LIFT, p.y))
		var look_at := Vector3(1.0, fposmod(corners[0].x * 0.37, 1.0), m.wear)
		var right := (corners[1] - corners[0]).normalized()
		if m.has("size"):
			g.mark(m.kind, corners, m.size, look_at, right)
		else:
			g.shape(m.kind, corners, look_at, right, Vector3.UP)
	return g.instance(look.marks, "Hofmarkierung")


func _mesh(p: Vector2) -> GroundMesh:
	var key := Vector2i((p / TILE).floor())
	if not _tiles.has(key):
		_tiles[key] = GroundMesh.new()
	return _tiles[key]


# --- Auffahrten und Wege ------------------------------------------------------------------------

func _way(w: Dictionary) -> void:
	var g := _mesh(w.line[-1])
	var lane := 0.05 if w.kind == WayPlan.Kind.DRIVE else 0.0
	var from := WayPlan.start(w)
	if int(w.road) >= 0:
		# Quer über den Gehweg (oder auf der Kante der Landstraße) schließt der Belag hart an
		var to := StreetPlan.WALK if w.kerb else 0.0
		g.paint(w.surface, w.age, GroundMesh.Rim.HARD, lane)
		for t in _steps(from, to, 0.45):
			_row(g, w, t, 0.0, WayPlan.half_at(w, t), 0.0)
		from = to
		if not w.kerb:
			g.paint(w.surface, w.age, GroundMesh.Rim.SHOULDER, lane)
			for t in _steps(from, 1.6, 0.4):
				_row(g, w, t, 0.0, WayPlan.half_at(w, t), WayPlan.MARGIN)
			from = 1.6
	var to: float = w.length
	if w.loose:
		to += WayPlan.MARGIN
	if w.twin:
		# Hinter dem Gehweg teilt sich die Auffahrt in zwei Spuren
		for side: float in [-1.0, 1.0]:
			g.paint(w.surface, w.age, GroundMesh.Rim.GRASS)
			for t in _steps(from, to, STEP):
				var split := smoothstep(from, from + 1.4, t)
				var half := WayPlan.half_at(w, t)
				_row(g, w, t, side * lerpf(half * 0.5, WayPlan.TWIN_AT, split), lerpf(half * 0.5 + 0.01, WayPlan.TWIN_HALF, split), WayPlan.MARGIN)
		return
	g.paint(w.surface, w.age, GroundMesh.Rim.GRASS, lane)
	for t in _steps(from, to, STEP):
		_row(g, w, t, 0.0, WayPlan.half_at(w, t), WayPlan.MARGIN)


## Stützstellen: am Anfang dicht, wo sich Breite, Höhe und Richtung ändern.
static func _steps(from: float, to: float, step: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var t := from
	while t < to - 0.02:
		out.append(t)
		t += minf(step, 0.35 if t < WayPlan.TURN.y else step)
	out.append(to)
	return out


## Eine Querreihe: Mitte bei u, halbe Breite half, außen der Saum.
func _row(g: GroundMesh, w: Dictionary, t: float, u: float, half: float, margin: float) -> void:
	var cols: Array[float] = [u - half, u, u + half]
	if margin > 0.0:
		cols = [u - half - margin, u - half, u, u + half, u + half + margin]
	var pts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uv := PackedVector2Array()
	var edge := PackedVector2Array()
	var center := plan.ways.point(w, t, u)
	var up := probe.normal(center.x, center.y)
	var end := float(w.length) - t if w.loose else GroundMesh.FAR
	for c in cols:
		var p := plan.ways.point(w, t, c)
		var inside := half - absf(c - u)
		var y := plan.ways.height(w, t, p, probe.height)
		var out := maxf(-inside, -end) / WayPlan.MARGIN
		if out > 0.0:
			y = lerpf(y, probe.height(p.x, p.y) - WayPlan.SINK, clampf(out, 0.0, 1.0))
		pts.append(Vector3(p.x, y, p.y))
		norms.append(up)
		uv.append(Vector2(c, t))
		edge.append(Vector2(inside, end))
	g.row(pts, norms, uv, edge, (plan.ways.point(w, t, u + 0.5) - center).normalized())


# --- Streifen und Pfade -------------------------------------------------------------------------

## Kies oder Erde rund um ein Haus.
func _skirt(sk: Dictionary) -> void:
	var r: Rect2 = sk.rect
	var g := _mesh(r.get_center())
	g.paint(sk.surface, 0.5, GroundMesh.Rim.GRASS)
	var corners: Array[Vector2] = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		var a := corners[i]
		var b := corners[(i + 1) % 4]
		var along := (b - a).normalized()
		var out := Vector2(along.y, -along.x)
		# An einem angebauten Haus bricht der Streifen ab: dort dichter, damit er bis an dessen Wand reicht
		var n := ceili(a.distance_to(b) / (0.25 if sk.has("cut") else 2.5))
		for k in n + 1:
			_skirt_row(g, sk, a.lerp(b, float(k) / n), out)
		# Um die Ecke
		for k in range(1, 4):
			_skirt_row(g, sk, b, out.rotated(PI * 0.5 * k / 4.0))


func _skirt_row(g: GroundMesh, sk: Dictionary, at: Vector2, out: Vector2) -> void:
	var wide: float = sk.wide
	if sk.has("cut") and (sk.cut as Rect2).has_point(at + out * wide):
		g.paint(sk.surface, 0.5, GroundMesh.Rim.GRASS)
		return
	var pts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uv := PackedVector2Array()
	var edge := PackedVector2Array()
	for o: float in [-0.08, wide, wide + FRAY, wide + HEM]:
		var p := at + out * o
		pts.append(Vector3(p.x, probe.height(p.x, p.y) + _hem(o - wide, SKIRT_LIFT), p.y))
		norms.append(probe.normal(p.x, p.y))
		uv.append(p)
		edge.append(Vector2(wide - o, GroundMesh.FAR))
	g.row(pts, norms, uv, edge, out)


## Höhe über dem Gelände, over = Abstand über den Rand hinaus.
static func _hem(over: float, lift: float) -> float:
	if over <= 0.001:
		return lift
	return lift * 0.6 if over <= FRAY + 0.001 else -WayPlan.SINK


func _trail(tr: Dictionary) -> void:
	var line: PackedVector2Array = tr.line
	var g := _mesh(line[line.size() / 2])
	g.paint(&"earth", 0.6, GroundMesh.Rim.GRASS)
	var way := 0.0
	var total := 0.0
	for i in line.size() - 1:
		total += line[i].distance_to(line[i + 1])
	for i in line.size():
		var dir := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		var across := Vector2(-dir.y, dir.x)
		if i > 0:
			way += line[i].distance_to(line[i - 1])
		var pts := PackedVector3Array()
		var norms := PackedVector3Array()
		var uv := PackedVector2Array()
		var edge := PackedVector2Array()
		var half: float = tr.half
		for u: float in [-half - HEM, -half - FRAY, -half, 0.0, half, half + FRAY, half + HEM]:
			var p := line[i] + across * u
			pts.append(Vector3(p.x, probe.height(p.x, p.y) + _hem(absf(u) - half, GroundPlan.TRAIL_LIFT), p.y))
			norms.append(probe.normal(p.x, p.y))
			uv.append(Vector2(u, way))
			# Zum Ende hin wird der Pfad schmaler und verliert sich
			edge.append(Vector2(half - absf(u) - half * 1.6 * smoothstep(total * 0.55, total, way) * float(tr.fades), GroundMesh.FAR))
		g.row(pts, norms, uv, edge, across)
