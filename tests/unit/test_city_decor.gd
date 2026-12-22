extends GutTest
## Modelle der Stadt-Deko: alle vorhanden, im Budget und auf dem Boden; Tauben fliegen auf und landen wieder.

const FILE := "city_decor.glb"
## Modell → höchstens so viele Dreiecke (Kleines, Möbel, große Einzelstücke)
const BUDGET := {
	&"haltestelle": 2500, &"haltestellenschild": 900, &"radbuegel": 1600, &"rad": 3400, &"lastenrad": 3800, &"rad_rest": 800,
	&"scooter": 1800, &"ladesaeule": 1800, &"kabelkette": 2300, &"verteiler": 500, &"verteiler_offen": 2300, &"parkuhr": 800,
	&"ampel": 1800, &"ampel_licht": 300, &"wahlplakat_a": 400, &"wahlplakat_b": 400, &"wahlplakat_c": 400,
	&"brunnen": 4500, &"brunnen_wasser": 300, &"pflaster": 1000, &"denkmal": 8000, &"taube": 1000, &"taube_flug": 800, &"taube_fluegel": 150,
	&"buecherzelle": 3000, &"litfass": 5200, &"pflanzring": 4200, &"fahnenmast": 500, &"fahne": 200, &"aushang": 800,
	&"schachtisch": 2800, &"schachcomputer": 1300, &"gitarre": 700, &"koffer": 1100, &"verstaerker": 700,
	&"schaukel": 1300, &"schaukel_sitz": 600, &"rutsche": 2900, &"wippe": 1000, &"wippe_balken": 1000, &"federtier": 4900, &"sandkasten": 1500,
	&"baugrube": 2100, &"erdhaufen": 1700, &"absperrung": 1100, &"kegel": 350, &"minibagger": 6300, &"kabeltrommel": 5000, &"bauschild": 350,
}


func test_alle_modelle_sind_da_und_im_budget() -> void:
	for model: StringName in BUDGET:
		assert_true(ModelShelf.has(FILE, model), "%s fehlt" % model)
		if not ModelShelf.has(FILE, model):
			continue
		var node := ModelShelf.take(FILE, model)
		var tris := 0
		for mi in ModelLib.meshes(node):
			for i in mi.mesh.get_surface_count():
				tris += (mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		assert_between(tris, 12, BUDGET[model], "%s: Dreiecke" % model)
		node.free()


func test_der_plan_nutzt_nur_vorhandene_modelle() -> void:
	var town := TownPlan.new(ValleyLayout.new())
	var plan := CityPlan.new(DecorSpots.new(town))
	for it in plan.items:
		if it.model not in [&"brunnen_regen", &"grube"]:      # baut CityDecor selbst
			assert_true(BUDGET.has(it.model), "%s ohne Budget" % it.model)


func test_tauben_fliegen_auf_und_kommen_wieder() -> void:
	var flock := Flock.new(Vector3(10, 2, 5), 1.5, 8, 7)
	var none: Array[Dictionary] = []
	flock.step(0.1, none)
	assert_false(flock.any_in_air(), "ohne Besuch bleiben sie sitzen")
	var visitor: Array[Dictionary] = [{"pos": Vector3(12, 2, 5), "loud": false}]
	for i in 40:
		flock.step(0.1, visitor)
	assert_true(flock.any_in_air())
	for b in flock.birds:
		assert_gt(float((b.pos as Vector3).y), 4.0, "nach vier Sekunden sind alle oben")
	for i in 150:
		flock.step(0.1, none)
	assert_false(flock.any_in_air(), "wieder gelandet")
	assert_almost_eq(flock.pose(flock.birds[0]).origin, flock.birds[0].home as Vector3, Vector3.ONE * 0.001)


func test_der_van_scheucht_frueher_auf() -> void:
	var at := Vector3(0, 0, 6.5)
	for loud: bool in [false, true]:
		var flock := Flock.new(Vector3.ZERO, 0.5, 3, 1)
		var threat: Array[Dictionary] = [{"pos": at, "loud": loud}]
		flock.step(0.1, threat)
		assert_eq(flock.up, loud)


func test_backen_ergibt_dieselben_dreiecke_in_wenigen_flaechen() -> void:
	var bake := CityBake.new()
	var want := 0
	for model: StringName in [&"haltestelle", &"minibagger", &"denkmal"]:
		bake.add(FILE, model, Transform3D(Basis(Vector3.UP, 0.7), Vector3(5, 0, 2)))
		for part: Dictionary in DecorSet._model_parts(FILE, model):
			for i in (part.mesh as Mesh).get_surface_count():
				want += ((part.mesh as Mesh).surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
	var got := 0
	for mesh: ArrayMesh in [bake.matte(), bake.bright()]:
		for i in mesh.get_surface_count():
			got += (mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
	assert_eq(got, want, "kein Dreieck verloren")
	assert_eq(bake.matte().get_surface_count(), 1, "alles Matte in einem Zeichenaufruf")
	assert_lt(bake.bright().get_surface_count(), 6)
	assert_null(CityBake.new().matte(), "nichts dabei, kein Netz")


func test_lampen_leuchten_mit_den_laternen() -> void:
	for hours: float in [21.0, 23.9, 0.0, 5.0]:
		assert_true(CityDecor.lamps_on(hours), "um %.1f Uhr an" % hours)
	for hours: float in [6.5, 12.0, 20.0]:
		assert_false(CityDecor.lamps_on(hours), "um %.1f Uhr aus" % hours)
