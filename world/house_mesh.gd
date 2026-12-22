class_name HouseMesh
extends RefCounted
## Fasst die Farbflächen eines Modells je Oberfläche zusammen: alles Holz ein Aufruf, aller Stoff einer
## und so weiter, die Farben wandern in die Ecken. BakedMesh kann das nur ohne gemalte Struktur; ein
## Zimmer der WG hat rund 30 Farben und braucht so höchstens sechs Zeichenaufrufe.

static var _dressed := {}      ## Bild der Struktur → Material mit Eckenfarben
static var _cache := {}        ## Netz → fertiges Netz


## Netz der Instanz ersetzen. keep: Materialnamen, die eine eigene Fläche behalten (Lampenschirme …);
## liefert zu jedem davon die Nummer der Fläche.
static func bake(mi: MeshInstance3D, keep: Array[StringName] = []) -> Dictionary:
	var key := mi.mesh.get_instance_id()
	if not _cache.has(key):
		_cache[key] = _merge(mi, keep)
	var done: Dictionary = _cache[key]
	mi.mesh = done.mesh
	for s in mi.mesh.get_surface_count():
		mi.set_surface_override_material(s, null)
	return done.kept


static func _merge(mi: MeshInstance3D, keep: Array[StringName]) -> Dictionary:
	var own := {}
	for id in keep:
		own[ModelLib.material(id)] = id
	var groups := {}
	var kept := {}
	var plain := ArrayMesh.new()
	for s in mi.mesh.get_surface_count():
		var m := mi.get_active_material(s) as StandardMaterial3D
		if own.has(m):
			kept[own[m]] = s
		elif m.uv1_triplanar and m.albedo_texture and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
			if not groups.has(m.albedo_texture):
				groups[m.albedo_texture] = []
			groups[m.albedo_texture].append(s)
		else:
			plain.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mi.mesh.surface_get_arrays(s))
			plain.surface_set_material(plain.get_surface_count() - 1, m)
	var out := ArrayMesh.new()
	for texture: Texture2D in groups:
		_add_group(out, mi, groups[texture])
	if plain.get_surface_count() > 0:
		var rest := MeshInstance3D.new()
		rest.mesh = plain
		BakedMesh.bake(rest)
		for s in rest.mesh.get_surface_count():
			_copy(out, rest.mesh.surface_get_arrays(s), rest.mesh.surface_get_material(s))
		rest.free()
	var numbers := {}
	for id: StringName in kept:
		_copy(out, mi.mesh.surface_get_arrays(kept[id]), ModelLib.material(id))
		numbers[id] = out.get_surface_count() - 1
	return {"mesh": out, "kept": numbers}


static func _copy(out: ArrayMesh, arrays: Array, m: Material) -> void:
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out.surface_set_material(out.get_surface_count() - 1, m)


static func _add_group(out: ArrayMesh, mi: MeshInstance3D, surfaces: Array) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var index := PackedInt32Array()
	var first: StandardMaterial3D = mi.get_active_material(surfaces[0])
	for s: int in surfaces:
		var a := mi.mesh.surface_get_arrays(s)
		var from := points.size()
		for i: int in a[Mesh.ARRAY_INDEX]:
			index.append(from + i)
		points.append_array(a[Mesh.ARRAY_VERTEX])
		normals.append_array(a[Mesh.ARRAY_NORMAL])
		var c := PackedColorArray()
		c.resize(points.size() - from)
		c.fill((mi.get_active_material(s) as StandardMaterial3D).albedo_color)
		colors.append_array(c)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = index
	_copy(out, arrays, _dress(first))


static func _dress(m: StandardMaterial3D) -> StandardMaterial3D:
	if not _dressed.has(m.albedo_texture):
		var d := m.duplicate() as StandardMaterial3D
		d.albedo_color = Color.WHITE
		d.vertex_color_use_as_albedo = true
		d.vertex_color_is_srgb = true
		_dressed[m.albedo_texture] = d
	return _dressed[m.albedo_texture]
