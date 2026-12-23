class_name RayWords
extends RefCounted
## Schrift (Label3D) für das Raytracing. Die Engine malt sie als Bild mit durchsichtigem Grund, und davon
## gibt es zu viele verschiedene für den Bilderstapel. Ein Strahl trifft aber gern Dreiecke: Hier werden
## dieselben Buchstaben aus ihren Umrissen als Netz ausgeschnitten. Der helle Rand sind vier versetzte
## Kopien dahinter. TextMesh der Engine taugt dafür nicht: Es scheitert an Schriften, deren Umrisse sich
## überschneiden (Fredoka, Nunito). Ohne Grafikkarte, damit Tests ihn prüfen können.

const FINE := 0.009              ## so groß muss ein Buchstabe vom Spiegel aus sein (Höhe durch Abstand)
const RIM := 0.02                ## … und so groß, damit er auch seinen Rand bekommt
const CURVE := 3                 ## Stücke je Bogen eines Umrisses
const FLAT := 0.012              ## Höhen, die näher beieinander liegen, zählen als eine (gemessen an der Schriftgröße)
const STROKE := 0.25             ## Rand in Bildpunkten je Einheit von outline_size (so rechnet der FreeType-Stift)
const UNSEEN := TextServer.GRAPHEME_IS_SPACE | TextServer.GRAPHEME_IS_BREAK_HARD      ## der Umbruch hätte sonst ein leeres Kästchen
const FRONT := 0.0008            ## Schrift vor ihrem Rand (m)
const KEEP := 400                ## so viele fertige Texte bleiben höchstens liegen

var _ready := {}                 ## Schlüssel → ArrayMesh
static var _paint := {}          ## Farbe → Material
static var _cuts := {}           ## [Schrift, Größe, Zeichen] → Dreiecke in Bildpunkten, y nach oben


## Lohnt sich diese Schrift aus dieser Entfernung? 0 nein, 1 ohne Rand, 2 ganz.
static func detail(l: Label3D, far: float) -> int:
	if l.billboard != BaseMaterial3D.BILLBOARD_DISABLED or l.text.strip_edges() == "" or l.modulate.a < RayMaterials.CLEAR:
		return 0                                # dreht sich zum Betrachter: Namensschilder, Sprechblasen
	var tall := l.font_size * l.pixel_size * l.global_basis.get_scale().y / maxf(far, 0.01) if l.is_inside_tree() else 1.0
	if tall < FINE:
		return 0
	return 2 if tall >= RIM and l.outline_size > 0 and l.outline_modulate.a >= RayMaterials.CLEAR else 1


## Alles, wovon die Form abhängt. Ändert es sich, braucht die Schrift ein neues Netz.
static func key(l: Label3D, level: int) -> Array:
	return [l.text, l.font, l.font_size, l.pixel_size, l.outline_size if level > 1 else 0, l.horizontal_alignment, l.vertical_alignment,
			l.uppercase, l.line_spacing, l.width, l.autowrap_mode, l.offset, l.language]


## Farben je Fläche des Netzes: Rand (nur bei level 2), Schrift.
static func colors(l: Label3D, level: int) -> Array[Material]:
	var out: Array[Material] = []
	if level > 1:
		out.append(_ink(l.outline_modulate, l.shaded))
	out.append(_ink(l.modulate, l.shaded))
	return out


static func _ink(c: Color, shaded: bool) -> Material:
	var id := [c, shaded]
	if not _paint.has(id):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(c, 1.0)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if shaded else BaseMaterial3D.SHADING_MODE_UNSHADED
		_paint[id] = m
	return _paint[id]


## Netz dieser Schrift; gleiche Schilder teilen es sich. null, wenn nichts zu sehen ist.
func mesh(l: Label3D, level: int) -> ArrayMesh:
	var k := key(l, level)
	if not _ready.has(k):
		if _ready.size() >= KEEP:
			_ready.clear()
		_ready[k] = build(l, level)
	return _ready[k]


func clear() -> void:
	_ready.clear()


static func build(l: Label3D, level: int) -> ArrayMesh:
	var at := PackedVector3Array()
	for p in outline(l):
		at.append(Vector3(p.x, p.y, 0.0) * l.pixel_size)
	if at.is_empty():
		return null
	var out := ArrayMesh.new()
	if level > 1:
		var r := l.outline_size * STROKE * l.pixel_size * 0.85
		var rim := PackedVector3Array()
		for side: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			rim.append_array(Transform3D(Basis(), Vector3(side.x * r, side.y * r, 0.0)) * at)
		_add(out, rim)
	_add(out, Transform3D(Basis(), Vector3(0, 0, FRONT)) * at)
	return out


static func _add(to: ArrayMesh, at: PackedVector3Array) -> void:
	var normals := PackedVector3Array()
	normals.resize(at.size())
	normals.fill(Vector3.BACK)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = at
	arrays[Mesh.ARRAY_NORMAL] = normals
	to.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


## Dreiecke des ganzen Texts in Bildpunkten, gesetzt wie in Label3D.
static func outline(l: Label3D) -> PackedVector2Array:
	var font := l.font if l.font else ThemeDB.fallback_font
	var ts := TextServerManager.get_primary_interface()
	var text := TextParagraph.new()
	text.width = l.width if l.autowrap_mode != TextServer.AUTOWRAP_OFF or l.horizontal_alignment == HORIZONTAL_ALIGNMENT_FILL else -1.0
	text.break_flags = TextServer.BREAK_MANDATORY | _breaks(l.autowrap_mode) | l.autowrap_trim_flags
	text.add_string(l.text.to_upper() if l.uppercase else l.text, font, l.font_size, l.language)
	var lines := text.get_line_count()
	var tall := -l.line_spacing
	for i in lines:
		tall += text.get_line_size(i).y + l.line_spacing
	var pen := Vector2(0.0, l.offset.y)
	if l.vertical_alignment == VERTICAL_ALIGNMENT_CENTER:
		pen.y += tall * 0.5
	elif l.vertical_alignment == VERTICAL_ALIGNMENT_BOTTOM:
		pen.y += tall
	var out := PackedVector2Array()
	for i in lines:
		var wide := text.get_line_width(i)
		pen.x = l.offset.x
		if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
			pen.x -= wide * 0.5
		elif l.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
			pen.x -= wide
		pen.y -= text.get_line_ascent(i)
		for g: Dictionary in ts.shaped_text_get_glyphs(text.get_line_rid(i)):
			for again: int in g.repeat:
				if (g.font_rid as RID).is_valid() and not int(g.flags) & UNSEEN:
					var shift: Vector2 = pen + Vector2(g.offset.x, -g.offset.y)
					out.append_array(Transform2D(0.0, shift) * _glyph(ts, g.font_rid, g.font_size, g.index))
				pen.x += g.advance
		pen.y -= text.get_line_descent(i) + l.line_spacing
	return out


static func _breaks(mode: TextServer.AutowrapMode) -> int:
	match mode:
		TextServer.AUTOWRAP_WORD: return TextServer.BREAK_WORD_BOUND
		TextServer.AUTOWRAP_WORD_SMART: return TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		TextServer.AUTOWRAP_ARBITRARY: return TextServer.BREAK_GRAPHEME_BOUND
	return 0


static func _glyph(ts: TextServer, font: RID, size: int, index: int) -> PackedVector2Array:
	var id := [font, size, index]
	if not _cuts.has(id):
		var shape := ts.font_get_glyph_contours(font, size, index)
		var loops: Array[PackedVector2Array] = []
		var from := 0
		for end: int in shape.get("contours", PackedInt32Array()):
			loops.append(_loop((shape.points as PackedVector3Array).slice(from, end + 1)))
			from = end + 1
		_cuts[id] = cut(loops, size * FLAT)
	return _cuts[id]


## Umriss aus Punkten der Schrift: z = 1 liegt auf der Linie, 0 zieht einen Bogen (TrueType), 2 ist einer
## von zwei Griffen (OpenType). In der Schrift zeigt y nach unten.
static func _loop(p: PackedVector3Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := p.size()
	var first := 0
	while first < n and int(p[first].z) != 1:
		first += 1
	if first == n:
		return out
	var i := 0
	var from := Vector2(p[first].x, -p[first].y)
	out.append(from)
	while i < n:
		var a := p[(first + i + 1) % n]
		var one := Vector2(a.x, -a.y)
		if int(a.z) == 1:
			out.append(one)
			from = one
			i += 1
		elif int(a.z) == 0:
			var b := p[(first + i + 2) % n]
			var to := Vector2(b.x, -b.y)
			if int(b.z) == 0:
				to = (one + to) * 0.5          # zwischen zwei Griffen liegt der Punkt in der Mitte
			for k in range(1, CURVE + 1):
				var t := float(k) / CURVE
				out.append(from.lerp(one, t).lerp(one.lerp(to, t), t))
			from = to
			i += 1 if int(b.z) == 0 else 2
		else:
			var b := p[(first + i + 2) % n]
			var c := p[(first + i + 3) % n]
			var to := Vector2(c.x, -c.y)
			for k in range(1, CURVE + 1):
				out.append(from.bezier_interpolate(one, Vector2(b.x, -b.y), to, float(k) / CURVE))
			from = to
			i += 3
	return out


## Fläche in den Umrissen als Dreiecke: waagerechte Streifen von Ecke zu Ecke, darin je ein Trapez, wo
## die Umlaufzahl nicht null ist. Verträgt Löcher und Umrisse, die sich überschneiden.
static func cut(loops: Array[PackedVector2Array], flat: float) -> PackedVector2Array:
	var sides: Array[Array] = []                # unten, oben, Richtung
	var heights: Array[float] = []
	for loop in loops:
		for i in loop.size():
			var a := loop[i]
			var b := loop[(i + 1) % loop.size()]
			heights.append(a.y)
			if a.y < b.y:
				sides.append([a, b, 1])
			elif a.y > b.y:
				sides.append([b, a, -1])
	heights.sort()
	var steps: Array[float] = []
	for y in heights:
		if steps.is_empty() or y - steps.back() > flat:
			steps.append(y)
	var out := PackedVector2Array()
	for s in steps.size() - 1:
		var low := steps[s]
		var high := steps[s + 1]
		var mid := (low + high) * 0.5
		var row: Array[Vector3] = []            # x unten, x oben, Richtung
		for e in sides:
			if e[0].y <= mid and mid < e[1].y:
				row.append(Vector3(_x(e, low), _x(e, high), e[2]))
		row.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x + a.y < b.x + b.y)
		var turns := 0
		var start := Vector3.ZERO
		for r in row:
			if turns == 0:
				start = r
			turns += int(r.z)
			if turns == 0:
				var a := Vector2(start.x, low)
				var b := Vector2(r.x, low)
				var c := Vector2(r.y, high)
				var d := Vector2(start.y, high)
				out.append_array([a, b, c, a, c, d])
	return out


static func _x(side: Array, y: float) -> float:
	var a: Vector2 = side[0]
	var b: Vector2 = side[1]
	return lerpf(a.x, b.x, clampf((y - a.y) / (b.y - a.y), 0.0, 1.0))
