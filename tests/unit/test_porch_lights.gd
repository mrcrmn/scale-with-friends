extends GutTest
## Außenlampen: Schaltzeiten wie im Shader, Lichter sitzen dort, wo im Modell das Glas ist.

const FILES := {"garage.glb": [PorchLights.GARAGE, ["Outside", "House"]], "hall.glb": [PorchLights.HALL, ["Shell"]],
	"shop.glb": [PorchLights.SHOP, ["Shell"]]}


func test_glow_over_midnight() -> void:
	assert_eq(PorchLights.glow(12.0, 20.0, 6.0), 0.0)
	assert_eq(PorchLights.glow(23.0, 20.0, 6.0), 1.0)
	assert_eq(PorchLights.glow(3.0, 20.0, 6.0), 1.0)
	assert_between(PorchLights.glow(20.02, 20.0, 6.0), 0.01, 0.99)
	assert_eq(PorchLights.glow(3.0, 5.0, 5.0), 0.0, "nie")
	assert_eq(PorchLights.glow(12.0, 0.0, 24.0), 1.0, "immer")


func test_tables_match_the_models() -> void:
	for file: String in FILES:
		var model: Node3D = add_child_autofree(ModelLib.scene(file))
		var points := PackedVector3Array()
		for part: String in FILES[file][1]:
			for m: MeshInstance3D in model.find_children(part, "MeshInstance3D", true, false):
				for i in m.mesh.get_surface_count():
					if m.get_active_material(i) == ModelLib.material("light"):
						points.append_array(m.global_transform * (m.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		var glass := PorchLights.cluster(points)
		for row: Array in FILES[file][0]:
			var near := Array(glass).any(func(p: Vector3) -> bool: return p.distance_to(row[0]) < 0.08)
			assert_true(near, "%s: Glas bei %s" % [file, row[0]])


func test_kit_doors_have_a_lamp() -> void:
	for piece: StringName in [&"wall_door", &"wall_door_porch"]:
		assert_eq(PorchLights.bulbs(piece).size(), 1, piece)
	assert_eq(PorchLights.bulbs(&"hall_door").size(), 2)
	assert_eq(PorchLights.bulbs(&"wall").size(), 0)


func test_lights_follow_the_clock() -> void:
	var p: PorchLights = add_child_autofree(PorchLights.new())
	p.add(Vector3(0, 2, 0), Vector3.BACK, 0.2, 20.0, 1.0)
	p.add(Vector3(5, 2, 0), Vector3.BACK, 0.2, 5.0, 5.0)
	assert_eq(p.count(), 1, "ohne Schaltzeit kein Licht")
	var l: OmniLight3D = p.get_child(0)
	p.update(22.0)
	assert_true(l.visible)
	assert_almost_eq(l.light_energy, PorchLights.ENERGY, 0.01)
	assert_almost_eq(l.position.z, 0.3, 0.001, "ein Stück vor der Wand")
	p.update(3.0)
	assert_false(l.visible, "Bewohner schlafen")
