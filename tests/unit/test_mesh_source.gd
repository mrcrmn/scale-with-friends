extends GutTest
## Vorlagen zum Verschmelzen: dasselbe Ergebnis wie direkt vom Netz, die Felder aber nur einmal gelesen.


func after_each() -> void:
	MeshSource.forget()


func _merged(from: Mesh, xf: Transform3D) -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(from, 0, xf)
	st.append_from(from, 0, Transform3D())
	return st.commit().surface_get_arrays(0)


func test_verschmilzt_wie_das_netz_selbst() -> void:
	var mesh := CityBake.model("nature", &"bush")
	if mesh.get_surface_count() == 0:
		mesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, BoxMesh.new().get_mesh_arrays())
	var xf := Transform3D(Basis(Vector3.UP, 0.7).scaled(Vector3.ONE * 1.5), Vector3(3, 1, -2))
	var a := _merged(mesh, xf)
	var b := _merged(MeshSource.of(mesh), xf)
	for slot: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_INDEX]:
		assert_eq(b[slot], a[slot], "Feld %d" % slot)


func test_liest_jedes_netz_nur_einmal() -> void:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, BoxMesh.new().get_mesh_arrays())
	var source := MeshSource.of(mesh)
	assert_same(MeshSource.of(mesh), source)
	assert_eq(source.get_surface_count(), 1)
	assert_true(is_same(source.arrays(0), source.arrays(0)))
	MeshSource.forget()
	assert_not_same(MeshSource.of(mesh), source)
