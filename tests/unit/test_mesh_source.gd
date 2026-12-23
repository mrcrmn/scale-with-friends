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
	var shape := ModelShelf.take("city_decor.glb", &"gitarre")
	var mesh := shape.mesh
	shape.free()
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


func test_andere_materialien_teilen_sich_die_felder() -> void:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, BoxMesh.new().get_mesh_arrays())
	var red := StandardMaterial3D.new()
	var source := MeshSource.of(mesh).painted([red])
	assert_true(is_same(source.arrays(0), MeshSource.read(mesh, 0)))
	var shown := source.real()
	assert_same(shown.surface_get_material(0), red)
	assert_null(mesh.surface_get_material(0), "das Vorbild behält sein Material")
	assert_same(MeshSource.of(shown), source, "das gezeichnete Netz wird nicht zurückgelesen")
	assert_same(source.real(), shown)


func test_vorlage_ohne_grafikkarte() -> void:
	var box := BoxMesh.new()
	var source := MeshSource.made([box.get_mesh_arrays()])
	assert_eq(source.length(0), 24)
	assert_eq(source.get_aabb(), box.get_aabb())
	assert_eq(source.get_faces().size(), 36)
	assert_eq(source.real().get_faces(), box.get_faces())
	MeshSource.forget()
	assert_eq(source.length(0), 24, "eigene Felder überstehen das Vergessen")


func test_nach_dem_vergessen_wird_neu_gelesen() -> void:
	var mesh := ArrayMesh.new()
	MeshSource.add_to(mesh, BoxMesh.new().get_mesh_arrays())
	var source := MeshSource.of(mesh)
	assert_eq(source.length(0), 24)
	MeshSource.forget()
	assert_eq(source.length(0), 24)
