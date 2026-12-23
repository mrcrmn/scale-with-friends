class_name RayWords
extends RefCounted
## Schrift (Label3D) für das Raytracing. Die Engine malt sie als Bild mit durchsichtigem Grund, und davon
## gibt es zu viele verschiedene für den Bilderstapel. Ein Strahl trifft aber gern Dreiecke: TextMesh
## schneidet dieselben Buchstaben als Netz aus. Der helle Rand sind vier versetzte Kopien dahinter.
## Ohne Grafikkarte, damit Tests ihn prüfen können.

const FINE := 0.016              ## so groß muss ein Buchstabe vom Spiegel aus sein (Höhe durch Abstand)
const RIM := 0.024               ## … und so groß, damit er auch seinen Rand bekommt
const CURVE := 0.1               ## Länge der Stücke, aus denen Rundungen bestehen, gemessen an der Schriftgröße
const STROKE := 0.25             ## Rand in Bildpunkten je Einheit von outline_size (so rechnet der FreeType-Stift)
const FRONT := 0.0008            ## Schrift vor ihrem Rand (m)
const KEEP := 400                ## so viele fertige Texte bleiben höchstens liegen

var _ready := {}                 ## Schlüssel → ArrayMesh
static var _paint := {}          ## Farbe → Material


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
	var t := TextMesh.new()
	t.text = l.text
	t.font = l.font
	t.font_size = l.font_size
	t.pixel_size = l.pixel_size
	t.horizontal_alignment = l.horizontal_alignment
	t.vertical_alignment = l.vertical_alignment
	t.uppercase = l.uppercase
	t.line_spacing = l.line_spacing
	t.width = l.width
	t.autowrap_mode = l.autowrap_mode
	t.offset = l.offset
	t.language = l.language
	t.curve_step = clampf(l.font_size * CURVE, 0.1, 10.0)
	t.depth = 0.0
	var arrays := t.get_mesh_arrays()
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] if arrays.size() > Mesh.ARRAY_VERTEX and arrays[Mesh.ARRAY_VERTEX] else PackedVector3Array()
	if at.is_empty():
		return null
	var order: Variant = arrays[Mesh.ARRAY_INDEX]
	if order is PackedInt32Array and not (order as PackedInt32Array).is_empty():
		var loose := PackedVector3Array()
		for i: int in order:
			loose.append(at[i])
		at = loose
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
