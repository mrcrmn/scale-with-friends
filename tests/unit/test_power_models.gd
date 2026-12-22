extends GutTest
## Modelle der Stromversorgung (assets/models/power.glb): Nirgends liegen zwei Farben in einer Ebene.

const FILE := "power.glb"
const LIFT := 0.0002                 ## m; Aufdrucke liegen 0,6 mm auf und sind so gewollt
const SPECK := 0.000001              ## m²: kleinere Stellen sieht niemand


func test_kein_teil_hat_deckungsgleiche_flaechen() -> void:
	var names := ModelShelf.names(FILE)
	assert_gt(names.size(), 5, "Modelle geladen")
	for id: StringName in names:
		var model := ModelShelf.take(FILE, id)
		_check(String(id), model)
		model.free()


## Zusammengebaut stehen die Teile dichter: Hebel im Automaten, Felder aneinander, Rahmen darum.
func test_sicherungskasten_flimmert_nicht() -> void:
	var box := BreakerBox.new()
	box.circuits = 3
	add_child_autofree(box)
	_check("Sicherungskasten", box)


## Die Suche selbst: Zwei Platten auf gleicher Höhe fallen auf, 1 mm Abstand nicht.
func test_suche_erkennt_gleiche_ebene() -> void:
	for gap: float in [0.0, 0.001]:
		var root := Node3D.new()
		root.add_child(_plate("a", 0.0))
		root.add_child(_plate("b", gap))
		var hits := FaceOverlap.find(root, LIFT)
		assert_eq(hits.is_empty(), gap > LIFT, "Abstand %.1f mm" % (gap * 1000.0))
		root.free()


func _check(label: String, root: Node3D) -> void:
	var hits := FaceOverlap.find(root, LIFT)
	for pair: String in hits:
		assert_lt(float(hits[pair].area), SPECK, "%s: %s bei %s" % [label, pair, hits[pair].at])
	assert_true(true, label)


func _plate(color: String, y: float) -> MeshInstance3D:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(0.1, 0.1)
	var arrays := ArrayMesh.new()
	arrays.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.get_mesh_arrays())
	var mat := StandardMaterial3D.new()
	mat.resource_name = color
	arrays.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = arrays
	mi.position.y = y
	return mi
