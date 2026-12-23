class_name MeshSource
extends Mesh
## Ein Netz als Vorlage zum Verschmelzen, dessen Felder im Speicher bleiben. surface_get_arrays() und
## SurfaceTool.append_from() lesen ein ArrayMesh sonst jedes Mal von der Grafikkarte zurück und warten dabei
## auf sie; beim Aufbau der Welt sind das tausende Male dieselben paar hundert Netze.
##
##     MeshSource.read(netz, 0)                 # statt netz.surface_get_arrays(0); Felder nicht verändern!
##     st.append_from(MeshSource.of(netz), 0, xf)
##     MeshSource.made([felder], [material])    # Zwischenstück, das nie auf die Grafikkarte kommt
##
## Zeichnen lässt sich eine Vorlage nicht, dafür gibt es real().

static var _all := {}                ## Mesh → MeshSource

var from: Mesh                       ## daraus kommen die Felder; null = made()
var _arrays: Array[Array] = []       ## je Fläche; teilen sich alle Fassungen aus painted()
var _materials: Array[Material] = []
var _real: ArrayMesh


static func of(mesh: Mesh) -> MeshSource:
	if mesh is MeshSource:
		return mesh
	if not _all.has(mesh):
		var s := MeshSource.new()
		s.from = mesh
		s._arrays.resize(mesh.get_surface_count())
		for i in mesh.get_surface_count():
			s._materials.append(mesh.surface_get_material(i))
		_all[mesh] = s
	return _all[mesh]


## Felder einer Fläche (Mesh.ARRAY_*). Alle Leser teilen sie sich: Wer etwas ändert, braucht eine Kopie.
static func read(mesh: Mesh, surface: int) -> Array:
	BuildPulse.beat()
	return of(mesh).arrays(surface)


## Vorlage aus fertigen Feldern, eine Fläche je Eintrag.
static func made(surfaces: Array[Array], materials: Array[Material] = []) -> MeshSource:
	var s := MeshSource.new()
	s._arrays = surfaces
	s._materials = materials
	s._materials.resize(surfaces.size())
	return s


## Die Welt steht: Die Kopien im Speicher braucht niemand mehr. Wer noch eine Vorlage hält, liest neu.
static func forget() -> void:
	for s: MeshSource in _all.values():
		if s.from:
			for i in s._arrays.size():
				s._arrays[i] = []
	_all.clear()


## Dieselben Felder mit anderen Materialien, eines je Fläche.
func painted(materials: Array[Material]) -> MeshSource:
	var s := MeshSource.new()
	s.from = from
	s._arrays = _arrays
	s._materials = materials
	return s


func arrays(surface: int) -> Array:
	if _arrays[surface].is_empty() and from:
		_arrays[surface] = from.surface_get_arrays(surface)
	return _arrays[surface]


## Anzahl der Ecken einer Fläche
func length(surface: int) -> int:
	return (arrays(surface)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()


## Fläche an ein Netz hängen, dessen Felder damit schon als Vorlage bekannt sind.
static func add_to(mesh: ArrayMesh, surface: Array, material: Material = null) -> void:
	var s := of(mesh)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	s._arrays.append(surface)
	s._materials.append(material)


## Was sich zeichnen lässt: das Netz selbst oder das der Vorlage.
static func drawable(mesh: Mesh) -> Mesh:
	return (mesh as MeshSource).real() if mesh is MeshSource else mesh


## Zeichnet das jemand oder wurde es nur verschmolzen?
func is_drawn() -> bool:
	return _real != null


## Netz zum Zeichnen mit diesen Materialien, je Vorlage eines.
func real() -> ArrayMesh:
	if _real == null:
		if from:
			_real = from.duplicate()     # mit den Stufen für die Ferne, die in den Feldern fehlen
		else:
			_real = ArrayMesh.new()
			for a in _arrays:
				_real.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		for i in _materials.size():
			_real.surface_set_material(i, _materials[i])
	_all[_real] = self
	return _real


func _get_surface_count() -> int:
	return _arrays.size()


func _surface_get_arrays(index: int) -> Array:
	return arrays(index)


func _surface_get_primitive_type(_index: int) -> int:
	return Mesh.PRIMITIVE_TRIANGLES


func _surface_get_material(index: int) -> Material:
	return _materials[index]


func _get_aabb() -> AABB:
	if from:
		return from.get_aabb()
	var box := AABB()
	for i in _arrays.size():
		box = BreakPiece._bounds(arrays(i)) if i == 0 else box.merge(BreakPiece._bounds(arrays(i)))
	return box


func _surface_get_array_len(index: int) -> int:
	return length(index)


func _surface_get_array_index_len(index: int) -> int:
	var order: Variant = arrays(index)[Mesh.ARRAY_INDEX]
	return order.size() if order != null else 0


func _surface_get_format(index: int) -> int:
	var format := 0
	for slot in Mesh.ARRAY_MAX:
		if arrays(index)[slot] != null:
			format |= 1 << slot
	return format


func _surface_set_material(index: int, material: Material) -> void:
	_materials[index] = material


func _surface_get_lods(_index: int) -> Dictionary:
	return {}


func _surface_get_blend_shape_arrays(_index: int) -> Array[Array]:
	return []


func _get_blend_shape_count() -> int:
	return 0
