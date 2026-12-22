class_name OutdoorMesh
extends RefCounted
## Spart Zeichenaufrufe: Ein Modell hat je Material eine eigene Fläche, und jede kostet einen Aufruf im
## Bild und einen je Schattenstufe. Hier werden alle schlichten Farbflächen eines Netzes zu einer
## einzigen, die ihre Farbe an den Ecken trägt; dazu gibt es ein Netz aus einem Stück für den Schatten.

static var _cache := {}


## Schlicht heißt: das übliche matte Material aus Palette.mat(), nur in einer anderen Farbe.
static func plain(material: Material) -> bool:
	var m := material as StandardMaterial3D
	return m != null and m.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL and not m.vertex_color_use_as_albedo \
			and not m.emission_enabled and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED \
			and m.metallic == 0.0 and is_equal_approx(m.roughness, 0.8) and m.cull_mode == BaseMaterial3D.CULL_BACK


## {"plain", "rest", "shade"}: Netz der schlichten Flächen, Netz aller übrigen (Farbwahl, Glas, Licht)
## und Schattennetz. plain und rest sind null, wenn es keine solchen Flächen gibt.
static func split(mesh: ArrayMesh) -> Dictionary:
	if _cache.has(mesh):
		return _cache[mesh]
	var mats := range(mesh.get_surface_count()).map(func(i: int) -> Material: return mesh.surface_get_material(i))
	var easy := range(mats.size()).filter(func(i: int) -> bool: return plain(mats[i]))
	var other := range(mats.size()).filter(func(i: int) -> bool: return not plain(mats[i]))
	var out := {"plain": null, "rest": null, "shade": ArrayMesh.new()}
	if not easy.is_empty():
		out.plain = ArrayMesh.new()
		_add_fused(out.plain, mesh, easy, mats)
	if not other.is_empty():
		out.rest = ArrayMesh.new()
		_add_rest(out.rest, mesh, other, mats)
	_add_fused(out.shade, mesh, range(mats.size()))
	_cache[mesh] = out
	return out


## Dasselbe für ein einzelnes Exemplar, dessen Farben schon am Knoten hängen. Gibt das Schattennetz zurück.
static func melt(part: MeshInstance3D, key: String) -> Mesh:
	var id := "%d|%s" % [part.mesh.get_instance_id(), key]
	if not _cache.has(id):
		var mats := range(part.mesh.get_surface_count()).map(func(i: int) -> Material: return part.get_active_material(i))
		var easy := range(mats.size()).filter(func(i: int) -> bool: return plain(mats[i]))
		var all := ArrayMesh.new()
		if not easy.is_empty():
			_add_fused(all, part.mesh, easy, mats)
		_add_rest(all, part.mesh, range(mats.size()).filter(func(i: int) -> bool: return i not in easy), mats)
		var shade := ArrayMesh.new()
		_add_fused(shade, part.mesh, range(mats.size()))
		_cache[id] = [all, shade]
	for i in part.mesh.get_surface_count():
		part.set_surface_override_material(i, null)
	part.mesh = _cache[id][0]
	return _cache[id][1]


## Flächen which zu einer verschmelzen; mit mats bekommt jede Ecke die Farbe ihres Materials.
static func _add_fused(to: ArrayMesh, mesh: ArrayMesh, which: Array, mats := []) -> void:
	var tool := SurfaceTool.new()
	var colors := PackedColorArray()
	for i: int in which:
		tool.append_from(mesh, i, Transform3D())
		if not mats.is_empty():
			var c := PackedColorArray()
			c.resize(mesh.surface_get_array_len(i))
			c.fill((mats[i] as StandardMaterial3D).albedo_color)
			colors.append_array(c)
	var from := tool.commit_to_arrays()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_INDEX]:
		arrays[k] = from[k]
	if not mats.is_empty():
		arrays[Mesh.ARRAY_COLOR] = colors
	to.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if not mats.is_empty():
		to.surface_set_material(to.get_surface_count() - 1, Kit.material("tint"))   # Weiß mal Eckenfarbe


static func _add_rest(to: ArrayMesh, mesh: ArrayMesh, which: Array, mats: Array) -> void:
	for i: int in which:
		to.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(i))
		to.surface_set_material(to.get_surface_count() - 1, mats[i])
