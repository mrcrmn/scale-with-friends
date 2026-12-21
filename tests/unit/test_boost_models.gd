extends GutTest
## Lachgas (tools/blender/build_boost.py): Die Modelle sind da und bleiben im Maß und im Budget,
## die Anschlüsse für den Schlauch stehen im Modell, und die Maske sitzt am Blob.

const FILE := "boost.glb"
const BUDGET := {
	&"lachgas": 4000, &"lachgas_flasche": 4000, &"lachgas_maske": 2000, &"lachgas_maske_hand": 2000, &"karton_lachgas": 1500,
}
const SIZES := {
	&"lachgas": Vector3(0.2, 0.36, 0.2), &"lachgas_flasche": Vector3(0.2, 0.36, 0.2), &"karton_lachgas": Vector3(0.3, 0.24, 0.3),
}


func test_modelle_im_budget() -> void:
	assert_has(ItemVisual.FILES, FILE, "Gegenstände finden ihre Datei")
	for id: StringName in BUDGET:
		assert_true(ModelShelf.has(FILE, id), "Modell %s" % id)
		assert_between(_triangles(_take(id)), 100, BUDGET[id], "Dreiecke %s" % id)


func test_gegenstaende_bleiben_in_ihrer_box() -> void:
	for id: StringName in SIZES:
		var size: Vector3 = SIZES[id]
		var box := _take(id).get_aabb()
		for axis in 3:
			assert_lte(box.end[axis], size[axis] * 0.5 + 0.001, "%s ragt nicht heraus" % id)
			assert_gte(box.position[axis], size[axis] * -0.5 - 0.001, "%s ragt nicht heraus" % id)
			assert_gt(box.size[axis], size[axis] * 0.75, "%s füllt sein Maß aus" % id)


func test_zeiger_und_schlauchanschluesse() -> void:
	for id: StringName in [&"lachgas", &"lachgas_flasche"]:
		var needles := _take(id).find_children("Needle*", "MeshInstance3D", false)
		assert_eq(needles.size(), 1, "ein Zeiger an %s" % id)
	var flask := _extra(&"lachgas_flasche", "hose")
	assert_true(_take(&"lachgas_flasche").get_aabb().grow(0.001).has_point(flask), "Schlauch beginnt am Ventil")
	assert_gt(flask.y, 0.08, "oben am Ventil")
	assert_eq(_extra(&"lachgas_maske_hand", "hose"), Vector3.ZERO, "Ursprung der Handmaske am Anschluss")
	for id: StringName in [&"lachgas_flasche", &"lachgas_maske", &"lachgas_maske_hand"]:
		assert_almost_eq(_extra(id, "hose_dir").length(), 1.0, 0.001, "Richtung an %s" % id)
	assert_gt((_take(&"karton_lachgas").get_meta("extras") as Dictionary).labels.size(), 0, "Platz für den Namen")


## Der Dichtrand und das Band liegen auf der Haut, alles andere davor; die Augen bleiben frei.
func test_maske_sitzt_am_blob() -> void:
	var model: BlobModel = autofree(BlobModel.new(Color.CORAL))
	var skin := (model.pivot.get_node("Body") as MeshInstance3D).mesh.generate_triangle_mesh()
	var mask := _take(&"lachgas_maske")
	var eye: Node3D = model.pivot.get_node("EyeR")
	var eye_r := (eye as MeshInstance3D).get_aabb().size.x * 0.5
	var around := {}
	for i in mask.mesh.get_surface_count():
		var key := mask.mesh.surface_get_material(i).resource_name.trim_prefix("swf_")
		var points: PackedVector3Array = mask.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		var deepest := INF
		for p in points:
			var axis := Vector3(0, p.y, 0)
			var out := (p - axis).normalized()
			var hit := skin.intersect_ray(axis + out * 2.0, -out)
			assert_false(hit.is_empty(), "Haut unter der Maske")
			var lift := p.distance_to(axis) - (hit.position as Vector3).distance_to(axis)
			deepest = minf(deepest, lift)
			if key == "gas_teal" and absf(lift) < 0.02:
				around[roundi(rad_to_deg(atan2(p.x, -p.z)) / 30.0)] = true
			var q := (Vector3(absf(p.x), p.y, p.z) - eye.position) / eye.scale
			if q.length() < eye_r + 0.008:
				fail_test("Maske stößt ans Auge: %s" % p)
		if key == "white":
			assert_between(deepest, -0.02, 0.0, "Dichtrand liegt auf der Haut auf")
		elif key == "glass":
			assert_gt(deepest, 0.0, "Schale steht vor der Haut")
	for step: int in [-5, -3, 3, 5]:
		assert_true(around.has(step), "Band bei %d°" % (step * 30))
	var mouth := (model.pivot.get_node("MouthOpen") as MeshInstance3D)
	var box := mask.get_aabb()
	var lips := mouth.transform * mouth.get_aabb()
	assert_lt(lips.position.z, 0.0)
	assert_lt(box.position.z, lips.position.z - 0.02, "Schale steht vor dem offenen Mund")
	assert_lt(box.position.y, lips.position.y, "Mund bedeckt")
	assert_gt(box.end.y, lips.end.y + 0.05, "Nase bedeckt")


func _take(id: StringName) -> MeshInstance3D:
	return autofree(ModelShelf.take(FILE, id))


func _extra(id: StringName, key: String) -> Vector3:
	var v: Array = (_take(id).get_meta("extras") as Dictionary)[key]
	return Vector3(v[0], v[1], v[2])


func _triangles(root: Node) -> int:
	var sum := 0
	for mi in ModelLib.meshes(root):
		@warning_ignore("integer_division")
		sum += mi.mesh.get_faces().size() / 3
	return sum
