class_name CityBake
extends RefCounted
## Backt Modelle zu wenigen Netzen: Alle matten Flächen teilen sich ein Material, ihre Farbe steckt
## in den Ecken (Palette.mat() unterscheidet sich nur in der Farbe, das Bild bleibt also gleich).
## Nur Glas und Leuchtendes behalten eine eigene Fläche. Eine Szene aus zwanzig Modellen braucht so
## zwei bis fünf Zeichenaufrufe statt gut hundert und je Schattenstufe einen einzigen.

static var _models := {}         ## "Datei/Modell/Farbe" → MeshSource

var home := Transform3D()        ## Lage der fertigen Netze in der Welt
var _solid: SurfaceTool
var _windy := false              ## etwas darin geht mit dem Wind
var _other := {}                 ## Material → SurfaceTool


## Ein Modell dazulegen. color färbt Flächen mit dem Material „tint“.
func add(file: String, name: StringName, xf: Transform3D, color := Color.WHITE) -> void:
	var mesh := PlantWind.along_wall(source(file, name, color), xf.basis, name, file)
	_windy = _windy or PlantWind.moves(name, file)
	var mark := BreakMark.piece(file, name, home * xf)
	for i in mesh.get_surface_count():
		var mat := mesh.surface_get_material(i)
		if mat == Kit.material("tint"):
			if _solid == null:
				_solid = _tool()
			BreakMark.append(_solid, mesh, i, xf, mark)
		else:
			if not _other.has(mat):
				_other[mat] = _tool()
			BreakMark.append(_other[mat], mesh, i, xf, mark)


## Alles Matte als ein Netz mit einer Fläche; null, wenn nichts dabei ist.
func matte() -> ArrayMesh:
	if _solid == null:
		return null
	var out := _solid.commit()
	var mat: Material = PlantWind.material() if _windy else Kit.material("tint")
	out.surface_set_material(0, mat)
	BreakMark.seal(_solid, out, home, mat)
	return out


## Glas und Leuchtendes, je Material eine Fläche; null, wenn nichts dabei ist. Braucht keinen Schatten.
func bright() -> ArrayMesh:
	if _other.is_empty():
		return null
	var out := ArrayMesh.new()
	for mat: Material in _other:
		(_other[mat] as SurfaceTool).commit(out)
		out.surface_set_material(out.get_surface_count() - 1, mat)
		BreakMark.seal(_other[mat], out, home, mat)
	return out


## Ein einzelnes Modell mit eingebackenen Farben. Als Netz einer MultiMesh färbt die Instanzfarbe
## das ganze Modell.
static func model(file: String, name: StringName, color := Color.WHITE) -> ArrayMesh:
	return source(file, name, color).real()


## Die Stadt steht: Was nur verschmolzen wurde, braucht niemand mehr.
static func forget() -> void:
	for key: String in _models.keys():
		if not (_models[key] as MeshSource).is_drawn():
			_models.erase(key)


## Dasselbe als Vorlage zum Verschmelzen.
static func source(file: String, name: StringName, color := Color.WHITE) -> MeshSource:
	var key := "%s/%s/%s" % [file, name, color.to_html()]
	if _models.has(key):
		return _models[key]
	var tint := Palette.natural(color) if color != Color.WHITE else color
	var matte: Array = []                    ## [Netz, Fläche, Lage, Farbe, Materialname, UV2]
	var rest := {}                           ## Material → Array[[Netz, Fläche, Lage, Farbe]]
	for part: Dictionary in DecorSet._model_parts(file, name):
		var mesh: Mesh = part.mesh
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i) as StandardMaterial3D
			if mat == Kit.material("tint"):
				matte.append([mesh, i, part.xf, tint, "tint"])
			elif mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and not mat.emission_enabled:
				matte.append([mesh, i, part.xf, mat.albedo_color, part.names[i]])
			else:
				if not rest.has(mat):
					rest[mat] = []
				rest[mat].append([mesh, i, part.xf, Color.WHITE])
	var surfaces: Array[Array] = []
	var materials: Array[Material] = []
	if not matte.is_empty():
		for p: Array in matte:
			p.append(PlantWind.weights(name, file, p[4], MeshSource.read(p[0], p[1])[Mesh.ARRAY_VERTEX], p[2]))
		surfaces.append(_surface(matte))
		materials.append(Kit.material("tint"))
	for mat: Material in rest:
		surfaces.append(_surface(rest[mat]))
		materials.append(mat)
	_models[key] = MeshSource.made(surfaces, materials)
	return _models[key]


static func _surface(pieces: Array) -> Array:
	var st := _tool()
	for p: Array in pieces:
		var src := MeshSource.read(p[0], p[1])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = src[Mesh.ARRAY_VERTEX]
		arrays[Mesh.ARRAY_NORMAL] = src[Mesh.ARRAY_NORMAL]
		arrays[Mesh.ARRAY_INDEX] = src[Mesh.ARRAY_INDEX]
		var colors := PackedColorArray()
		colors.resize((src[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		colors.fill(p[3])
		arrays[Mesh.ARRAY_COLOR] = colors
		if p.size() > 5 and not (p[5] as PackedVector2Array).is_empty():
			arrays[Mesh.ARRAY_TEX_UV2] = p[5]
		st.append_from(MeshSource.made([arrays]), 0, p[2])
	return st.commit_to_arrays()


static func _tool() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st
