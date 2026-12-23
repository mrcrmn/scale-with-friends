class_name BreakMark
extends RefCounted
## Merkt sich beim Verschmelzen der Welt, welche Ecken zu welchem zerbrechlichen Stück gehören.
## Verzeichnet wird nur, solange eine Welt aufgebaut wird (index); in Tests und Werkzeugen kostet es nichts.
##
##     var mark := BreakMark.piece(datei, modell, lage)     # null, wenn das Modell hält
##     BreakMark.append(st, netz, 0, lage_im_netz, mark)    # statt st.append_from()
##     st.commit(mesh)
##     BreakMark.seal(st, mesh, Transform3D(Basis(), mitte), material)

static var index: BreakIndex


static func piece(file: String, model: StringName, xf: Transform3D) -> BreakPiece:
	return _open(BreakTable.find(file, model), file, model, xf) if index else null


## Dasselbe für ein Teil aus dem Bausatz (Kit).
static func kit(model: StringName, xf: Transform3D) -> BreakPiece:
	return _open(BreakTable.of_piece(model), "kit", model, xf) if index else null


## Stück eines Eintrags: Mehrteiliges trägt es unter „mark“ schon bei sich (null = hält).
static func of(it: Dictionary, file: String, model: StringName, xf: Transform3D) -> BreakPiece:
	return it.mark if it.has("mark") else piece(file, model, xf)


static func _open(kind: BreakKind, file: String, model: StringName, xf: Transform3D) -> BreakPiece:
	if kind == null:
		index.unknown["%s/%s" % [file, model]] = true
	return index.open(model, kind, xf) if kind and kind.mode != BreakKind.Mode.HOLDS else null


## Ein Ding mit eigenem Knoten, das schon an seinem Platz steht und aus Instances.single() gebaut ist. foot: sein
## Fuß am Boden. Es biegt sich nie, es bricht oder hält.
static func prop(node: Node3D, file: String, model: StringName, foot: Transform3D) -> BreakPiece:
	var mark := piece(file, model, foot)
	if mark:
		mark.prop = node
		index.props.append(mark)
		for mmi: MultiMeshInstance3D in node.find_children("*", "MultiMeshInstance3D", true, false):
			instance(mark, mmi.multimesh, 0, Transform3D(), mmi.global_transform)
	return mark


## Wie SurfaceTool.append_from(), zählt aber die Ecken mit.
static func append(st: SurfaceTool, mesh: Mesh, surface: int, xf: Transform3D, mark: BreakPiece) -> void:
	st.append_from(MeshSource.of(mesh), surface, xf)
	if index == null:
		return
	var at: int = st.get_meta(&"ecken", 0)
	var n := MeshSource.of(mesh).length(surface)
	st.set_meta(&"ecken", at + n)
	if mark:
		var list: Array = st.get_meta(&"stuecke", [])
		list.append([mark, at, n, mesh, surface, xf])
		st.set_meta(&"stuecke", list)


## Nach commit(): Die letzte Fläche von mesh gehört zu st. home = Lage des Netzes in der Welt.
static func seal(st: SurfaceTool, mesh: ArrayMesh, home: Transform3D, mat: Material) -> void:
	if index:
		index.baked[mesh] = true
	for e: Array in st.get_meta(&"stuecke", []):
		var from := index.source(e[3], e[4])
		vertices(e[0], mesh, mesh.get_surface_count() - 1, e[1], from[0], e[5], home, mat, from[1])


## Ecken ab first im Netz mesh gehören zum Stück. source: Felder des Vorbilds, xf seine Lage im Netz.
static func vertices(mark: BreakPiece, mesh: ArrayMesh, surface: int, first: int, source: Array, xf: Transform3D, home: Transform3D,
		mat: Material, bounds := AABB()) -> void:
	var b := BreakPiece.Bit.new()
	b.mesh = mesh
	b.surface = surface
	b.first = first
	b.source = source
	b.count = (source[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	b.xf = xf
	b.home = home
	b.mat = mat
	mark.add(b, bounds if bounds.has_surface() else BreakPiece._bounds(source))


## Ecken, die nur mitgehen, wenn sich das Stück biegt (Lampen und Lichtscheine).
static func points(mark: BreakPiece, mesh: ArrayMesh, first: int, corners: PackedVector3Array, xf: Transform3D, home: Transform3D) -> void:
	var source := []
	source.resize(Mesh.ARRAY_MAX)
	source[Mesh.ARRAY_VERTEX] = corners
	vertices(mark, mesh, 0, first, source, xf, home, null)


## Eine Instanz einer MultiMesh gehört zum Stück; mat ersetzt die Materialien ihres Netzes.
static func instance(mark: BreakPiece, mm: MultiMesh, i: int, xf: Transform3D, home: Transform3D, mat: Material = null, shadow := false) -> void:
	if mark == null or index == null:
		return
	for s in mm.mesh.get_surface_count():
		var from := index.source(mm.mesh, s)
		var b := BreakPiece.Bit.new()
		b.multi = mm
		b.index = i
		b.source = from[0]
		b.xf = xf
		b.home = home
		b.mat = null if shadow else mat if mat else mm.mesh.surface_get_material(s)
		b.tint = mm.get_instance_color(i) if mm.use_colors else Color.WHITE
		mark.add(b, from[1])
