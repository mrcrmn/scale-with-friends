class_name ShopsBatch
extends RefCounted
## Fasst alles, was an einem Ort steht, zu wenigen Netzen zusammen. An den Läden stehen viele
## verschiedene Modelle je ein- bis zweimal, da hilft MultiMesh nicht: Jede Farbe jedes Modells wäre ein
## eigener Zeichenaufruf, im Schatten noch einmal je Kaskade.
##
## Alle matten Farben kommen als Vertexfarbe in eine Fläche, nur Chrom, Glas und Leuchten bleiben
## getrennt. Den Schatten wirft ein zweites, einfarbiges Netz.

static var _arrays := {}                   ## "Netz/Fläche" → Array aus surface_get_arrays

var home := Transform3D()                  ## Lage der fertigen Netze in der Welt
var _marks := []                           ## [Stück, Material (null = Schatten), erste Ecke, Felder, Lage, Farbe]
var _groups := {}                          ## Material → {"v", "n", "c", "i"}
var _shadow_v := PackedVector3Array()
var _shadow_i := PackedInt32Array()


## Ein Modell dazunehmen: parts aus DecorSet._model_parts(), color für die Flächen „tint“.
func add(parts: Array, xf: Transform3D, color: Color, casts := true, mark: BreakPiece = null) -> void:
	for part: Dictionary in parts:
		var mesh: Mesh = part.mesh
		var at: Transform3D = xf * part.xf
		for s in mesh.get_surface_count():
			var mat := mesh.surface_get_material(s)
			var tint := mat == Kit.material("tint")
			var plain := tint or _is_plain(mat)
			_append(_surface(mesh, s), at, Kit.material("tint") if plain else mat, color if tint else (mat as StandardMaterial3D).albedo_color,
					casts and (plain or (mat as StandardMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED), mark)


## Sichtbares Netz mit einer Fläche je Material.
func mesh() -> ArrayMesh:
	var out := ArrayMesh.new()
	for mat: Material in _groups:
		var g: Dictionary = _groups[mat]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = g.v
		a[Mesh.ARRAY_NORMAL] = g.n
		if mat == Kit.material("tint"):
			a[Mesh.ARRAY_COLOR] = g.c
		a[Mesh.ARRAY_INDEX] = g.i
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(out.get_surface_count() - 1, mat)
		_seal(out, mat)
	return out


## Netz, das nur Schatten wirft; null, wenn nichts Schatten wirft.
func shadow_mesh() -> ArrayMesh:
	if _shadow_i.is_empty():
		return null
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _shadow_v
	a[Mesh.ARRAY_INDEX] = _shadow_i
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_seal(out, null)
	return out


## Ecken der zerbrechlichen Stücke eintragen (Umfahren).
func _seal(out: ArrayMesh, mat: Material) -> void:
	for m: Array in _marks:
		if m[1] == mat:
			BreakMark.vertices(m[0], out, out.get_surface_count() - 1, m[2], m[3], m[4], home, mat)
			m[0].bits[-1].tint = m[5]


func _append(src: Array, at: Transform3D, mat: Material, color: Color, casts: bool, mark: BreakPiece = null) -> void:
	if not _groups.has(mat):
		_groups[mat] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	var g: Dictionary = _groups[mat]
	var verts: PackedVector3Array = at * (src[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var normals: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	if at.basis.is_equal_approx(at.basis.orthonormalized()):
		normals = Transform3D(at.basis, Vector3.ZERO) * normals
	else:
		normals = Transform3D(at.basis.inverse().transposed(), Vector3.ZERO) * normals
		for i in normals.size():
			normals[i] = normals[i].normalized()
	var colors := PackedColorArray()
	colors.resize(verts.size())
	colors.fill(color)
	var index: PackedInt32Array = src[Mesh.ARRAY_INDEX]
	var base: int = g.v.size()
	if mark:
		var bare := src.duplicate()
		bare[Mesh.ARRAY_COLOR] = null
		_marks.append([mark, mat, base, bare, at, color if mat == Kit.material("tint") else Color.WHITE])
		if casts:
			_marks.append([mark, null, _shadow_v.size(), bare, at, Color.WHITE])
	g.v.append_array(verts)
	g.n.append_array(normals)
	g.c.append_array(colors)
	g.i.append_array(_shifted(index, base))
	if casts:
		_shadow_i.append_array(_shifted(index, _shadow_v.size()))
		_shadow_v.append_array(verts)


static func _shifted(index: PackedInt32Array, by: int) -> PackedInt32Array:
	var out := index.duplicate()
	for i in out.size():
		out[i] += by
	return out


static func _surface(mesh: Mesh, s: int) -> Array:
	var key := "%d/%d" % [mesh.get_instance_id(), s]
	if not _arrays.has(key):
		_arrays[key] = mesh.surface_get_arrays(s)
	return _arrays[key]


## Matte Farbe aus Palette.mat(), die sich nur im Farbton von den anderen unterscheidet?
static func _is_plain(mat: Material) -> bool:
	var m := mat as StandardMaterial3D
	return m != null and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and not m.emission_enabled and m.metallic == 0.0 \
			and is_equal_approx(m.roughness, 0.8) and m.albedo_texture == null and m.cull_mode == BaseMaterial3D.CULL_BACK
