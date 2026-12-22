extends GutTest
## Licht am Van: geht bei Dunkelheit und im Tunnel an, sobald jemand fährt; Bremse leuchtet heller.


func test_licht_nur_mit_fahrer_und_wenn_es_dunkel_ist() -> void:
	assert_true(VanLights.wanted(true, 22.0, 0.0), "nachts")
	assert_true(VanLights.wanted(true, 5.0, 0.0), "vor Sonnenaufgang")
	assert_false(VanLights.wanted(true, 12.0, 0.0), "mittags")
	assert_true(VanLights.wanted(true, 12.0, 0.5), "mittags im Tunnel")
	assert_false(VanLights.wanted(false, 22.0, 1.0), "abgestellt")


func test_bremslicht_bei_pedal_oder_verzoegerung() -> void:
	assert_true(VanLights.braking(1.0, 0.0, 0.0), "Pedal im Stand")
	assert_true(VanLights.braking(0.0, 12.0, 5.0), "Mitspieler sieht ihn langsamer werden")
	assert_false(VanLights.braking(0.0, 12.0, 0.8), "nur ausrollen")
	assert_false(VanLights.braking(0.0, -4.0, 5.0), "rückwärts anfahren")


## Die Strahler sitzen am Glas im Modell und schauen nach vorn unten, die Gläser gehören nur diesem Van.
func test_strahler_sitzen_an_den_lampen() -> void:
	var van := Van.new()
	add_child_autofree(van)
	van.freeze = true
	var lights: VanLights = van.get_node("VanLights")
	assert_eq(lights.beams.size(), 2)
	var glass := _glass(van, lights)
	assert_true(glass.has_volume(), "Glas vorn gefunden")
	for l in lights.beams:
		assert_true(glass.grow(0.06).has_point(l.position), "Strahler %s am Glas %s" % [l.position, glass])
		assert_lt(-l.basis.z.z, -0.9, "nach vorn")
		assert_lt(-l.basis.z.y, 0.0, "etwas nach unten")
		assert_false(l.visible, "ohne Fahrer aus")
	assert_ne(lights._front, ModelLib.material("light"), "eigenes Material")


func _glass(van: Van, lights: VanLights) -> AABB:
	var out := AABB()
	for part: StringName in van.model.parts:
		var mi: MeshInstance3D = van.model.parts[part]
		for i in mi.mesh.get_surface_count():
			if mi.get_active_material(i) == lights._front:
				for v: Vector3 in mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
					var p := mi.transform * v
					out = out.expand(p) if out.has_surface() or out.position != Vector3.ZERO else AABB(p, Vector3.ZERO)
	return out
