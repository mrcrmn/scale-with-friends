class_name MergedMesh
extends RefCounted
## Backt mehrere Modelle aus den .glb-Dateien zu einem Netz zusammen. Die matten Farben der Palette
## unterscheiden sich nur in der Farbe, nicht im Material: Sie wandern in die Eckpunkte, und eine ganze
## Gruppe Deko (Stapler, Palette, Fässer …) kostet einen einzigen Zeichenaufruf statt eines je Farbe
## und Modell. Leuchtendes und Durchsichtiges behält sein eigenes Material.

static var _baked := {}          ## "Datei/Modell/Farbe" → Array[{"mesh", "material", "xf"}]


## items: {"file", "model", "xf", "tint"}, dazu "look" und "look_file", wenn das Stück anders aussieht als
## sein Vorbild (Variants); origin = Ursprung des neuen Netzes.
static func build(items: Array, origin: Vector3) -> ArrayMesh:
	var tools := {}              ## Material → SurfaceTool
	var home := Transform3D(Basis(), -origin)
	var windy := false
	for it: Dictionary in items:
		var look: StringName = it.get("look", it.model)
		var look_file: String = it.get("look_file", it.file)
		var mark := BreakMark.of(it, look_file, look, it.xf)
		windy = windy or PlantWind.moves(look, look_file)
		for part: Dictionary in _parts(it.get("look_file", it.file), it.get("look", it.model), it.tint):
			if not tools.has(part.material):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				tools[part.material] = st
			BreakMark.append(tools[part.material], PlantWind.along_wall(part.mesh, it.xf.basis, look, look_file), 0, home * it.xf * part.xf, mark)
	var mesh := ArrayMesh.new()
	for mat: Material in tools:
		var skin: Material = PlantWind.material() if windy and mat == Kit.material("tint") else mat
		(tools[mat] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, skin)
		BreakMark.seal(tools[mat], mesh, home.affine_inverse(), skin)
	return mesh


## Zwischenspeicher leeren, wenn alles gebaut ist: Die fertigen Netze brauchen ihn nicht mehr.
static func forget() -> void:
	_baked.clear()
	PlantWind.forget()


static func _parts(file: String, model: StringName, tint: Color) -> Array:
	var key := "%s/%s/%s" % [file, model, tint.to_html()]
	if _baked.has(key):
		return _baked[key]
	var out := []
	var root := ModelShelf.take(file, model)
	if root == null:
		push_error("Deko fehlt: %s" % key)
		_baked[key] = out
		return out
	for mi in ModelLib.meshes(root):
		var xf := Transform3D()
		var n: Node3D = mi
		while n != root:
			xf = n.transform * xf
			n = n.get_parent()
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			var mat_name := src.resource_name.trim_prefix("swf_") if src else ""
			var mat := ModelLib.material(mat_name)
			var color := Palette.natural(tint) if mat_name == "tint" else mat.albedo_color
			var plain := mat_name == "tint" or (not mat.emission_enabled and mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED)
			var arrays := mi.mesh.surface_get_arrays(i)
			var wind := PlantWind.weights(model, file, mat_name, arrays[Mesh.ARRAY_VERTEX], xf) if plain else PackedVector2Array()
			out.append({"mesh": _colored(arrays, color if plain else Color.WHITE, wind),
				"material": Kit.material("tint") if plain else mat, "xf": xf})
	root.free()
	_baked[key] = out
	return out


static func _colored(from: Array, color: Color, wind: PackedVector2Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	for slot: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_INDEX]:
		arrays[slot] = from[slot]
	var colors := PackedColorArray()
	colors.resize((from[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	colors.fill(color)
	arrays[Mesh.ARRAY_COLOR] = colors
	if not wind.is_empty():
		arrays[Mesh.ARRAY_TEX_UV2] = wind
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
