extends GutTest
## Schattennetz: ein unsichtbares Netz statt vieler Farbflächen, bewegliche Teile bleiben für sich.

var _root: Node3D


func before_each() -> void:
	_root = Node3D.new()
	add_child_autofree(_root)


func _box(at: Vector3, color := Color.RED) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	mi.mesh.surface_set_material(0, _paint(color))
	mi.position = at
	_root.add_child(mi)
	return mi


static func _paint(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m


func test_one_net_covers_all_fixed_parts() -> void:
	var a := _box(Vector3(-2, 0, 0))
	var b := _box(Vector3(3, 1, 0), Color.BLUE)
	_root.position = Vector3(50, 0, 0)
	var net := ShadeNet.fuse(_root)
	assert_eq(net.mesh.get_surface_count(), 1, "Farben sind für Schatten egal")
	assert_eq(net.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	assert_eq(a.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_eq(b.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	var box := net.get_aabb()
	assert_almost_eq(box.position, Vector3(-2.5, -0.5, -0.5), Vector3.ONE * 0.001)
	assert_almost_eq(box.end, Vector3(3.5, 1.5, 0.5), Vector3.ONE * 0.001)


func test_moving_hidden_and_clear_parts_stay_out() -> void:
	_box(Vector3.ZERO)
	var lever := _box(Vector3(5, 0, 0))
	var hidden := _box(Vector3(0, 5, 0))
	hidden.visible = false
	var glass := _box(Vector3(0, 0, 5))
	(glass.mesh.surface_get_material(0) as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var plant := _box(Vector3(0, 0, -5))
	var shader := ShaderMaterial.new()
	shader.shader = Shader.new()
	shader.shader.code = "shader_type spatial;"
	plant.mesh.surface_set_material(0, shader)
	var net := ShadeNet.fuse(_root, [lever])
	assert_almost_eq(net.get_aabb().size, Vector3.ONE, Vector3.ONE * 0.001, "nur der erste Kasten")
	for mi: MeshInstance3D in [lever, hidden, glass, plant]:
		assert_eq(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)


func test_mirrored_parts_keep_facing_outwards() -> void:
	var mi := _box(Vector3.ZERO)
	mi.scale = Vector3(-1, 1, 1)
	var arrays := ShadeNet.fuse(_root).mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, index.size(), 3):
		var a := points[index[i]]
		var out := (points[index[i + 2]] - a).cross(points[index[i + 1]] - a)
		assert_gt(out.dot(a + points[index[i + 1]] + points[index[i + 2]]), 0.0)


func test_nothing_to_fuse() -> void:
	assert_null(ShadeNet.fuse(_root))


func test_lamps_of_an_empty_room_see_only_the_nets() -> void:
	_box(Vector3.ZERO)
	var net := ShadeNet.fuse(_root)
	var lamp := OmniLight3D.new()
	_root.add_child(lamp)
	ShadeNet.only_nets([lamp], true)
	assert_ne(lamp.shadow_caster_mask & net.layers, 0, "Wände halten das Licht weiter drinnen")
	assert_eq(lamp.shadow_caster_mask & 1, 0, "alles andere wirft gerade keinen")
	ShadeNet.only_nets([lamp], false)
	assert_ne(lamp.shadow_caster_mask & 1, 0)


func test_garage_fits_into_few_surfaces() -> void:
	var garage := Garage.new()
	add_child_autofree(garage)
	await wait_process_frames(2)
	var nets := garage.find_children(ShadeNet.NAME, "MeshInstance3D", true, false)
	assert_gt(nets.size(), 5, "Haus, Einrichtung, Sicherungskasten, Tor und Whiteboard")
	for net: MeshInstance3D in nets:
		assert_lt(net.mesh.get_surface_count(), 3, String(garage.get_path_to(net)))
