class_name BakedMesh
extends RefCounted
## Fasst alle deckenden Flächen eines gefärbten Netzes zu einer einzigen zusammen (Farben in den Ecken,
## casino/baked.gdshader). Ein Automat hat rund 40 Farbflächen; einzeln wären das in Tiefenbild,
## Schatten und Farbbild Hunderte Zeichenaufrufe. Durchsichtiges bleibt eine eigene Fläche.

static var _material: ShaderMaterial
static var _cache := {}


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load("res://casino/baked.gdshader")
	return _material


## Netz der Instanz ersetzen (Kinder bleiben unberührt). Gleiches Netz mit gleichen Farben wird geteilt.
static func bake(mi: MeshInstance3D) -> void:
	var key := str(mi.mesh.get_instance_id())
	for s in mi.mesh.get_surface_count():
		key += "|%d" % mi.get_active_material(s).get_instance_id()
	if not _cache.has(key):
		_cache[key] = _merge(mi)
	mi.mesh = _cache[key]
	for s in mi.mesh.get_surface_count():   # Übermalungen gehören zu den alten Flächen
		mi.set_surface_override_material(s, null)


static func can_bake(m: Material) -> bool:
	var s := m as StandardMaterial3D
	return s != null and s.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED \
			and (not s.emission_enabled or s.emission.is_equal_approx(s.albedo_color))


static func _merge(mi: MeshInstance3D) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var glow := PackedVector2Array()
	var rough := PackedVector2Array()
	var index := PackedInt32Array()
	var rest: Array[int] = []
	for s in mi.mesh.get_surface_count():
		var m := mi.get_active_material(s)
		if not can_bake(m):
			rest.append(s)
			continue
		var std := m as StandardMaterial3D
		var a := mi.mesh.surface_get_arrays(s)
		var count := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var first := points.size()
		for i: int in a[Mesh.ARRAY_INDEX]:
			index.append(first + i)
		points.append_array(a[Mesh.ARRAY_VERTEX])
		normals.append_array(a[Mesh.ARRAY_NORMAL])
		colors.append_array(_filled_colors(count, std.albedo_color))
		glow.append_array(_filled(count, Vector2(std.emission_energy_multiplier if std.emission_enabled else 0.0, std.metallic)))
		rough.append_array(_filled(count, Vector2(std.roughness, 0.0)))
	var out := ArrayMesh.new()
	if not points.is_empty():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = glow
		arrays[Mesh.ARRAY_TEX_UV2] = rough
		arrays[Mesh.ARRAY_INDEX] = index
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(0, material())
	for s in rest:
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mi.mesh.surface_get_arrays(s))
		out.surface_set_material(out.get_surface_count() - 1, mi.get_active_material(s))
	return out


static func _filled(count: int, value: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(count)
	out.fill(value)
	return out


static func _filled_colors(count: int, value: Color) -> PackedColorArray:
	var out := PackedColorArray()
	out.resize(count)
	out.fill(value)
	return out
