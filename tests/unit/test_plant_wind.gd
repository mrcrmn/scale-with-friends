extends GutTest
## Wind in Pflanzen: Zuordnung je Art, ruhige Höhe, und dass an verschmolzenen Netzen nichts aufreißt.

const TOP := 1.0e-4


## UV2 eines Teils aus nature.glb, street.glb oder variants.glb, wie es in ein verschmolzenes Netz geht.
func _piece(piece: StringName) -> Array:
	return Instances._painted(piece, Color.WHITE).surface_get_arrays(0)


func _uv2(arrays: Array) -> PackedVector2Array:
	return arrays[Mesh.ARRAY_TEX_UV2] if arrays[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()


func test_laengster_name_gewinnt() -> void:
	assert_eq(PlantWind.rule(&"bush_wide"), PlantWind.RULES.bush)
	assert_eq(PlantWind.rule(&"bush_fern"), PlantWind.RULES.bush_fern)
	assert_eq(PlantWind.rule(&"planter", "walls.glb"), PlantWind.RULES["walls.glb/planter"])
	assert_eq(PlantWind.rule(&"planter"), PlantWind.RULES.planter)


func test_was_still_steht() -> void:
	for id: StringName in [&"mushroom", &"mushroom_fly", &"cactus", &"rock_moss", &"stump_moss", &"fence", &"lamp", &"bench", &"hydrant",
			&"heat_house", &"greenhouse", &"plant_happy", &"PlantBig", &"litfass", &"gnome", &"snowman", &"veg_bed_new"]:
		assert_false(PlantWind.moves(id), id)
		assert_eq(PlantWind.material_args(id), [0.0, 0.0, 0.0], id)


func test_was_waechst_bewegt_sich() -> void:
	for id: StringName in [&"tree_round_b", &"tree_pine", &"bush", &"hedge_cut", &"reed_low", &"grass_tuft", &"flower_daisy", &"planter_wood",
			&"flower_bed", &"flower_box_tulips", &"sunflowers", &"ivy_window", &"topiary_swan", &"vine_row", &"climber", &"pflanzring"]:
		assert_true(PlantWind.moves(id), id)


## Jede Regel gilt mindestens einem Modell, sonst steht ein Tippfehler darin.
func test_jede_regel_trifft_ein_modell() -> void:
	var names := {}
	for f: String in ["nature", "street", "variants", "homes_decor", "variants_props", "stories", "walls", "yard", "city_decor", "country_decor"]:
		var root := (load("res://assets/models/%s.glb" % f) as PackedScene).instantiate()
		for mi in ModelLib.meshes(root):
			names["%s.glb/%s" % [f, mi.name]] = true
		root.free()
	for key: String in PlantWind.RULES:
		assert_true(names.keys().any(func(n: String) -> bool:
			return n.begins_with(key) if "/" in key else n.get_slice("/", 1).begins_with(key)), key)


func test_ausschlag_waechst_nach_oben() -> void:
	assert_eq(PlantWind.lift(-1.0), 0.0)
	var last := 0.0
	for h: float in [0.1, 0.4, 1.0, 3.0, 6.0]:
		assert_gt(PlantWind.lift(h), last)
		last = PlantWind.lift(h)


## Topf, Zaun und Pfahl stehen, das Grün darüber geht mit.
func test_toepfe_und_pfaehle_ruhen() -> void:
	for piece: StringName in [&"planter", &"planter_round", &"planter_wood", &"tree_staked", &"fence_ivy", &"lamp_basket", &"guardrail_grown"]:
		var a := _piece(piece)
		var uv2 := _uv2(a)
		assert_eq(uv2.size(), (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), piece)
		var moved := 0
		for i in uv2.size():
			var y: float = a[Mesh.ARRAY_VERTEX][i].y
			var code: String = Instances.FIXED[int(a[Mesh.ARRAY_TEX_UV][i].x * 16.0)]
			var firm := code in ["concrete", "pole", "steel", "dark", "light"] or (piece == &"tree_staked" and code in ["wood", "ink"]) \
				or (piece == &"planter_wood" and code == "wood") or (piece == &"fence_ivy" and code == "tint")
			if firm:
				assert_lt(uv2[i].length(), TOP, "%s: %s bei y = %.2f" % [piece, code, y])
			moved += 1 if uv2[i].length() > 0.002 else 0
		assert_gt(moved, 10, piece)


## Ecken am selben Ort haben dasselbe UV2, sonst klafft im Wind ein Spalt.
func test_keine_kante_reisst() -> void:
	for piece: StringName in [&"hedge", &"hedge_bloom", &"planter", &"planter_wood", &"bush_berry", &"bush_wide"]:
		_check_seams(_piece(piece), piece)
	for model: Array in [[&"sunflowers", GardenPlan.FILE], [&"flower_bed", GardenPlan.FILE], [&"topiary_balls", FacadePlan.FILE], [&"ivy", FacadePlan.FILE]]:
		_check_seams((HomesDecor.baked(model[0], Color.WHITE, model[1]).solid as ArrayMesh).surface_get_arrays(0), model[0])


func _check_seams(arrays: Array, label: StringName) -> void:
	var at := {}
	var gaps := 0
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv2 := _uv2(arrays)
	assert_false(uv2.is_empty(), label)
	for i in uv2.size():
		var key := Vector3i((points[i] * 5000.0).round())
		if at.has(key) and (at[key] as Vector2).distance_to(uv2[i]) > 0.002:
			gaps += 1
		at[key] = uv2[i]
	assert_eq(gaps, 0, "%s: Ecken am selben Ort gehen verschieden weit" % label)


## Efeu zittert entlang seiner Wand, auch wenn das Haus oder die Mauer gedreht steht.
func test_kletterpflanzen_kennen_ihre_wand() -> void:
	assert_almost_eq(PlantWind.climb(0.0), -1.0, 0.001)
	assert_almost_eq(PlantWind.climb(PI + 0.5), -1.5, 0.001, "eine Wand hat keine Vorderseite")
	for turn: float in [0.0, PI * 0.5, PI, 1.0]:
		var basis := Basis(Vector3.UP, turn)
		var mesh := MergedMesh.build([{"file": "walls.glb", "model": &"ivy_a", "xf": Transform3D(basis, Vector3(3, 1, 2)), "tint": Color.WHITE}], Vector3.ZERO)
		var uv2 := _uv2(mesh.surface_get_arrays(0))
		var seen := 0
		for v in uv2:
			assert_lt(v.x, TOP)
			if v.y > 0.0:
				var yaw := -v.x - 1.0
				var along := Vector3(cos(yaw), 0, sin(yaw))
				if absf(along.dot(basis.x)) < 0.99:
					fail_test("Wand %.2f: zittert in Richtung %s" % [turn, along])
					return
				seen += 1
		assert_gt(seen, 100)
	MergedMesh.forget()


## Netze mit Pflanzen bekommen das Windmaterial, alle anderen behalten „tint“.
func test_material_der_netze() -> void:
	var plant := {"file": "yard.glb", "model": &"chassis_bed", "xf": Transform3D(), "tint": Color.WHITE}
	var stone := {"file": "walls.glb", "model": &"stones_a", "xf": Transform3D(), "tint": Color.WHITE}
	var mats := func(items: Array) -> Array:
		var mesh := MergedMesh.build(items, Vector3.ZERO)
		return range(mesh.get_surface_count()).map(func(i: int) -> Material: return mesh.surface_get_material(i))
	assert_does_not_have(mats.call([stone]), PlantWind.material())
	assert_has(mats.call([stone, plant]), PlantWind.material())
	assert_does_not_have(mats.call([stone, plant]), Kit.material("tint"), "ein Netz, ein Zeichenaufruf")
	var bake := CityBake.new()
	bake.add("city_decor.glb", &"pflanzring", Transform3D())
	assert_eq(bake.matte().surface_get_material(0), PlantWind.material())
	assert_eq((bake.matte().surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2] as PackedVector2Array).size(),
		(bake.matte().surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	MergedMesh.forget()
