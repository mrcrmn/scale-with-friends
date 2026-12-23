class_name HallGroup
extends DecorSet
## Ein Schub der Halleneinrichtung. Verschmilzt alle Möbel zu zwei Netzen (mit und ohne Schatten),
## die Farben stecken in den Eckpunkten: rund zehn Zeichenaufrufe statt mehrerer Hundert. Eigene
## Flächen bleiben nur Glas, Leuchtendes und Messing. Dazu kommen Bildschirme und Beschriftung.

const SCREENS := preload("res://world/decor/hall_screens.gdshader")
const TEXT_SIGHT := 22.0

## Bildschirme je Modell, gesehen von vorn (x nach rechts, z zum Betrachter): Lage und Maße
static var _faces := {
	&"Monitor": [Transform3D(Basis(), Vector3(0, 0.366, 0.0162)), Vector2(0.598, 0.338)],
	&"Laptop": [Transform3D(Basis(Vector3.RIGHT, -0.32), Vector3(0, 0.016, -0.115)) * Transform3D(Basis(), Vector3(0, 0.114, 0.0068)), Vector2(0.318, 0.198)],
	&"WallScreen": [Transform3D(Basis(), Vector3(0, 0.005, 0.0755)), Vector2(0.965, 0.54)],
	&"CoffeeMachine": [Transform3D(Basis(), Vector3(-0.035, 0.31, 0.1982)), Vector2(0.172, 0.077)],
}
static var _screen_mat: ShaderMaterial


## Einträge aus HallPlan aufstellen.
func fill(entries: Array[Dictionary]) -> void:
	file = "hall_decor.glb"
	sight = 60.0
	var big := entries.filter(func(e: Dictionary) -> bool: return not e.small)
	var small := entries.filter(func(e: Dictionary) -> bool: return e.small)
	var clear := {}
	_show(_merge(big, clear), true)
	_show(_merge(small, clear), false)
	_show(_mesh_of(clear), false)
	_show(_screens(entries), false)
	for e: Dictionary in entries:
		if e.solid != Vector3.ZERO:
			block(e.xf * Transform3D(Basis(), e.solid_at + Vector3.UP * e.solid.y * 0.5), e.solid)
		for t: Dictionary in HallTexts.of(e.model):
			_text(front(e.xf) * t.at, t)


## Lage aus Sicht dessen, der vor dem Modell steht.
static func front(xf: Transform3D) -> Transform3D:
	return xf * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)


## Netze der Einträge sammeln: Mattes in eine Fläche mit Eckpunktfarben, Messing daneben.
## Glas und Leuchtendes wirft keinen Schatten und wandert nach clear.
func _merge(entries: Array, clear: Dictionary) -> ArrayMesh:
	var bins := {}
	var matte := Kit.material("tint")
	for e: Dictionary in entries:
		var tint := Palette.natural(e.tint)
		for part: Dictionary in _model_parts(file, e.model):
			var xf: Transform3D = e.xf * part.xf
			var mesh: Mesh = part.mesh
			for s in mesh.get_surface_count():
				var m := mesh.surface_get_material(s) as StandardMaterial3D
				if m == matte:
					_append(bins, matte, MeshSource.read(mesh, s), xf, tint)
				elif m.emission_enabled or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					_append(clear, m, MeshSource.read(mesh, s), xf, Color.WHITE)
				elif m.metallic > 0.0:
					_append(bins, m, MeshSource.read(mesh, s), xf, Color.WHITE)
				else:
					_append(bins, matte, MeshSource.read(mesh, s), xf, m.albedo_color)
	return _mesh_of(bins)


static func _append(bins: Dictionary, mat: Material, src: Array, xf: Transform3D, color: Color) -> void:
	if not bins.has(mat):
		bins[mat] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	var b: Dictionary = bins[mat]
	var first: int = b.v.size()
	var points: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	b.v.append_array(xf * points)
	b.n.append_array(Transform3D(xf.basis.orthonormalized(), Vector3.ZERO) * (src[Mesh.ARRAY_NORMAL] as PackedVector3Array))
	var colors := PackedColorArray()
	colors.resize(points.size())
	colors.fill(color)
	b.c.append_array(colors)
	var index := (src[Mesh.ARRAY_INDEX] as PackedInt32Array).duplicate()
	for i in index.size():
		index[i] += first
	b.i.append_array(index)


static func _mesh_of(bins: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for mat: Material in bins:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = bins[mat].v
		arrays[Mesh.ARRAY_NORMAL] = bins[mat].n
		arrays[Mesh.ARRAY_COLOR] = bins[mat].c
		arrays[Mesh.ARRAY_INDEX] = bins[mat].i
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	return mesh


## Alle Bildschirme als ein Netz: UV je Schirm, UV2 = (Bild + Zufall, Seitenverhältnis).
func _screens(entries: Array[Dictionary]) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	for e: Dictionary in entries:
		if e.screen < 0:
			continue
		var face: Array = _faces[e.model]
		var xf: Transform3D = front(e.xf) * face[0]
		var size: Vector2 = face[1]
		var seed := fposmod(e.xf.origin.x * 0.37 + e.xf.origin.y * 0.61 + e.xf.origin.z * 0.83, 0.9)
		var first := v.size()
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			v.append(xf * Vector3((c.x - 0.5) * size.x, (0.5 - c.y) * size.y, 0))
			n.append(xf.basis.z.normalized())
			uv.append(c)
			uv2.append(Vector2(e.screen + seed, size.x / size.y))
		idx.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
	var mesh := ArrayMesh.new()
	if v.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if _screen_mat == null:
		_screen_mat = ShaderMaterial.new()
		_screen_mat.shader = SCREENS
	mesh.surface_set_material(0, _screen_mat)
	return mesh


func _show(mesh: ArrayMesh, casts: bool) -> void:
	if mesh.get_surface_count() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.visibility_range_end = sight
	if not casts:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _text(at: Transform3D, t: Dictionary) -> Label3D:
	var l := label(tr(t.text), t.em, t.color)
	l.transform = at
	l.horizontal_alignment = t.align
	l.shaded = t.shaded
	add_child(l)
	return l


## Aufgedruckte Schrift: em = Schriftgrad in Metern.
static func label(text: String, em: float, color: Color) -> Label3D:
	var l := Shapes.label(text, 48, color)
	l.pixel_size = em / 48.0
	l.outline_size = 0
	l.double_sided = false
	l.line_spacing = -6.0
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	l.visibility_range_end = clampf(em * 260.0, 7.0, TEXT_SIGHT)
	return l
