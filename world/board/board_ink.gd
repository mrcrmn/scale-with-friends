class_name BoardInk
extends RefCounted
## Dreiecke für die Striche eines Whiteboards. Durch die Punkte läuft eine glatte Kurve (quadratische
## B-Spline: von Mitte zu Mitte, der Punkt dazwischen zieht), als Band mit runden Enden. Ein Strich
## merkt sich nur seine letzten zwei Punkte, das Ergebnis hängt also nicht davon ab, wie das Netz
## ihn in Pakete zerlegt. Ohne Nodes, läuft beim Neuaufbau in einem eigenen Thread.
##
## uv.x = quer zum Strich (−1 und 1 sind die Kanten), uv.y = Weg entlang; color.rgb Farbe, a was es ist
## (1 Stift, 0 Schwamm, DAB Aufsetzen des Schwamms, FILL ganze Fläche; siehe board_ink.gdshader).

const PAD := 2.0                   ## Rasterpunkte Rand für die weiche Kante
const CORNER := 1.9                ## rad; schärfere Knicke bleiben Ecken
const DAB := 0.25
const FILL := 0.5
const DISC := 14                   ## Ecken eines Punkts


## Was von einem Strich bis zum nächsten Stück übrig bleibt
class Trail extends RefCounted:
	var count := 0
	var a := Vector2.ZERO              ## vorletzter und letzter Punkt
	var b := Vector2.ZERO
	var ha := 0.0                      ## halbe Breiten dazu
	var hb := 0.0
	var along := 0.0
	var left := Vector2.ZERO           ## letzte Kante des Bands
	var right := Vector2.ZERO
	var edge_u := 1.0
	var has_edge := false
	var index := -1                    ## Kante in den laufenden Feldern
	var batch := -1


var points := PackedVector2Array()
var uvs := PackedVector2Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()

var _inks: PackedColorArray
var _batch := 0
var _color := Color.BLACK


func _init(inks: PackedColorArray) -> void:
	_inks = inks


func is_empty() -> bool:
	return indices.is_empty()


## Felder leeren; angefangene Striche gehen mit ihrem Trail weiter.
func reset() -> void:
	points = PackedVector2Array()
	uvs = PackedVector2Array()
	colors = PackedColorArray()
	indices = PackedInt32Array()
	_batch += 1


## Stück eines Strichs anhängen. trails: Strichnummer → Trail, wird mitgeführt.
func add(p: BoardLog.Piece, trails: Dictionary) -> void:
	var t: Trail = trails.get(p.sid)
	if t == null or p.begins():
		t = Trail.new()
		trails[p.sid] = t
	var wipe := p.is_wipe()
	_color = Color(0, 0, 0, 0) if wipe else _inks[p.tool]
	for i in p.at.size():
		_point(t, p.at[i], BoardLog.WIPE_WIDTH * 0.5 * p.broad if wipe else p.wide[i] * 0.1)
	if p.ends():
		if t.count > 1:
			var dir := (t.b - (t.a + t.b) * 0.5).normalized()
			if dir != Vector2.ZERO:
				_edge(t, t.b, dir, t.hb)
				_disc(t.b, t.hb, t.along, dir)
		trails.erase(p.sid)


func _point(t: Trail, p: Vector2, half: float) -> void:
	if t.count == 0:
		t.along = fposmod(p.x * 7.3 + p.y * 3.1, 997.0)
		_disc(p, half, t.along)
	elif p.is_equal_approx(t.b):
		return
	elif t.count == 1:
		_edge(t, t.b, (p - t.b).normalized(), t.hb)
	else:
		_bend(t, p, half)
	t.a = t.b
	t.ha = t.hb
	t.b = p
	t.hb = half
	t.count += 1
	if t.count == 2:
		_edge(t, (t.a + t.b) * 0.5, (t.b - t.a).normalized(), (t.ha + t.hb) * 0.5)


## Kurve von der Mitte a–b zur Mitte b–p, b zieht.
func _bend(t: Trail, p: Vector2, half: float) -> void:
	var m0 := (t.a + t.b) * 0.5
	var m1 := (t.b + p) * 0.5
	var h0 := (t.ha + t.hb) * 0.5
	var h1 := (t.hb + half) * 0.5
	var d0 := (t.b - t.a).normalized()
	var d1 := (p - t.b).normalized()
	var turn := absf(d0.angle_to(d1))
	if turn > CORNER:
		_edge(t, t.b, d0, t.hb)
		_disc(t.b, t.hb, t.along)
		t.has_edge = false
		_edge(t, t.b, d1, t.hb)
		_edge(t, m1, d1, h1)
		return
	# So fein, dass man auch von nahem keine Ecken sieht: Abstand zur Sehne unter einem halben Bildpunkt
	var n := clampi(ceili(maxf(turn / 0.5, sqrt(m0.distance_to(m1) * turn * 0.25))), 1, 9)
	for k in range(1, n + 1):
		var s := float(k) / n
		var u := m0.lerp(t.b, s)
		var v := t.b.lerp(m1, s)
		_edge(t, u.lerp(v, s), (v - u).normalized(), lerpf(h0, h1, s))


## Band bis hierher verlängern.
func _edge(t: Trail, at: Vector2, dir: Vector2, half: float) -> void:
	var side := dir.orthogonal() * (half + PAD)
	var u := (half + PAD) / half
	var left := at + side
	var right := at - side
	if t.has_edge:
		if t.batch != _batch:
			t.index = _pair(t.left, t.right, t.edge_u, t.along)
			t.batch = _batch
		t.along += ((left + right) - (t.left + t.right)).length() * 0.5
		var i := t.index
		var j := _pair(left, right, u, t.along)
		indices.append_array(PackedInt32Array([i, i + 1, j, i + 1, j + 1, j]))
		t.index = j
	else:
		t.has_edge = true
		t.index = _pair(left, right, u, t.along)
		t.batch = _batch
	t.left = left
	t.right = right
	t.edge_u = u


func _pair(left: Vector2, right: Vector2, u: float, along: float) -> int:
	var i := points.size()
	points.append(left)
	points.append(right)
	uvs.append(Vector2(-u, along))
	uvs.append(Vector2(u, along))
	colors.append(_color)
	colors.append(_color)
	return i


## Runder Punkt; mit Richtung nur die vordere Hälfte (Ende des Bands).
func _disc(at: Vector2, half: float, along: float, dir := Vector2.ZERO) -> void:
	var full := dir == Vector2.ZERO
	var steps := DISC if half < 20.0 else DISC * 2
	var r := half + PAD
	var u := r / half
	var start := 0.0 if full else dir.angle() - PI * 0.5
	var sweep := TAU if full else PI
	if not full:
		steps /= 2
	var c := _color if _color.a > 0.0 else Color(0, 0, 0, DAB)
	var base := points.size()
	points.append(at)
	uvs.append(Vector2(0, along))
	colors.append(c)
	for k in steps + 1:
		points.append(at + Vector2.from_angle(start + sweep * k / steps) * r)
		uvs.append(Vector2(u, along))
		colors.append(c)
		if k > 0:
			indices.append_array(PackedInt32Array([base, base + k, base + k + 1]))


## Alles weiß: der Anfang jeder Leinwand und das Ergebnis von „alles wischen“.
func fill() -> void:
	var i := points.size()
	for corner: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		points.append(corner * Vector2(BoardLog.SIZE))
		uvs.append(Vector2.ZERO)
		colors.append(Color(1, 1, 1, FILL))
	indices.append_array(PackedInt32Array([i, i + 1, i + 2, i, i + 2, i + 3]))


## Ein ganzes Protokoll in Paketen zu höchstens so vielen Ecken (für den Thread beim Neuaufbau).
static func build(data: PackedByteArray, inks: PackedColorArray, trails: Dictionary, limit := 20000) -> Array[BoardInk]:
	var out: Array[BoardInk] = []
	var list: Variant = BoardLog.unpack(data)
	if list == null:
		return out
	var ink := BoardInk.new(inks)
	ink.fill()
	for p: BoardLog.Piece in list:
		ink.add(p, trails)
		if ink.points.size() > limit:
			out.append(ink)
			var next := BoardInk.new(inks)
			next._batch = ink._batch + 1
			ink = next
	if not ink.is_empty():
		out.append(ink)
	return out
