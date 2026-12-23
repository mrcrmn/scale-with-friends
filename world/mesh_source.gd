class_name MeshSource
extends Mesh
## Ein Netz als Vorlage zum Verschmelzen, dessen Felder im Speicher bleiben. SurfaceTool.append_from() liest
## ein ArrayMesh sonst bei jedem Aufruf neu von der Grafikkarte zurück; beim Aufbau der Welt sind das
## tausende Male dieselben paar hundert Netze.

static var _all := {}                ## Mesh → MeshSource

var from: Mesh
var _arrays: Array[Array] = []


static func of(mesh: Mesh) -> MeshSource:
	if not _all.has(mesh):
		var s := MeshSource.new()
		s.from = mesh
		s._arrays.resize(mesh.get_surface_count())
		_all[mesh] = s
	return _all[mesh]


## Die Welt steht: Die Kopien im Speicher braucht niemand mehr.
static func forget() -> void:
	_all.clear()


## Felder einer Fläche (Mesh.ARRAY_*).
func arrays(surface: int) -> Array:
	if _arrays[surface].is_empty():
		_arrays[surface] = from.surface_get_arrays(surface)
	return _arrays[surface]


func _get_surface_count() -> int:
	return _arrays.size()


func _surface_get_arrays(index: int) -> Array:
	return arrays(index)


func _surface_get_primitive_type(_index: int) -> int:
	return Mesh.PRIMITIVE_TRIANGLES
