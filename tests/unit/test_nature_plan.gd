extends GutTest
## Natur: Wälder, Gebirge und Wüste belebt, Straßen, Wasser und Gebäude bleiben frei.

var layout: ValleyLayout
var town: TownPlan
var nature: NaturePlan


func before_all() -> void:
	layout = ValleyLayout.new()
	town = TownPlan.new(layout)
	var t := Time.get_ticks_msec()
	nature = NaturePlan.new(layout, town)
	gut.p("NaturePlan: %d Einträge in %d ms" % [nature.items.size(), Time.get_ticks_msec() - t])


func test_jede_art_kommt_vor() -> void:
	assert_gt(nature.of_kind(&"tree_round").size(), 1500, "Laubbäume")
	assert_gt(nature.of_kind(&"tree_pine").size(), 800, "Nadelbäume")
	assert_gt(nature.of_kind(&"bush").size(), 1000, "Büsche")
	assert_gt(nature.of_kind(&"rock").size(), 500, "Steine")
	assert_gt(nature.of_kind(&"cactus").size(), 80, "Kakteen")
	assert_gt(nature.of_kind(&"reed").size(), 150, "Schilf")
	assert_gt(nature.of_kind(&"stump").size(), 40, "Baumstümpfe")
	assert_lt(nature.items.size(), 30000, "nicht zu viel für die MultiMeshes")


func test_strassen_bleiben_frei() -> void:
	for it in nature.items:
		var p: Vector3 = it.pos
		assert_false(layout.roads.on_road(p.x, p.z, 2.5), "%s bei %s auf der Straße" % [it.kind, p])


func test_jede_form_gibt_es_im_bausatz() -> void:
	var used := {}
	for it in nature.items:
		used[it.piece] = int(used.get(it.piece, 0)) + 1
	for piece: StringName in used:
		assert_not_null(Kit.mesh(piece), "%s fehlt" % piece)
	for id: StringName in NaturePlan.KINDS + [NaturePlan.BIRCH]:
		for form in Variants.family(id).forms:
			assert_gt(int(used.get(form.piece, 0)), 5, "%s kommt vor" % form.piece)
	assert_gt(int(used.get(&"tree_round_c", 0)), 100, "Birkenhaine")


func test_schilf_steht_am_ufer() -> void:
	for it in nature.of_kind(&"reed"):
		var p: Vector3 = it.pos
		assert_between(p.y, ValleyLayout.WATER_LEVEL - 0.75, ValleyLayout.WATER_LEVEL + 0.6, "Schilf bei %s" % p)
		assert_gt(layout.water_weight(p.x, p.z), 0.0, "Schilf bei %s steht am Wasser" % p)


func test_kein_baum_im_wasser() -> void:
	for it in nature.items:
		if it.kind == &"reed":
			continue
		var p: Vector3 = it.pos
		assert_eq(layout.water_weight(p.x, p.z), 0.0, "%s bei %s im Wasser" % [it.kind, p])
		assert_gt(p.y, ValleyLayout.WATER_LEVEL, "%s bei %s unter dem Wasserspiegel" % [it.kind, p])


func test_gebaeude_bleiben_frei() -> void:
	for it in nature.items:
		var p := Vector2(it.pos.x, it.pos.z)
		for lot in town.lots:
			assert_false(TownPlan.footprint(lot).grow(1.0).has_point(p), "%s in %s" % [it.kind, lot.id])
		for r in TownPlan.RESERVED + TownPlan.OPEN:
			assert_false(r.has_point(p), "%s auf reservierter Fläche" % it.kind)
		for plot in TownPlan.PLOTS:
			assert_false(TownPlan.plot_rect(plot).has_point(p), "%s auf Bauplatz %s" % [it.kind, plot.id])


func test_kakteen_nur_in_der_wueste() -> void:
	for it in nature.of_kind(&"cactus"):
		assert_gt(layout.desert_weight(it.pos.x, it.pos.z), 0.5)


func test_bebaute_flaechen_ohne_wald() -> void:
	# In Gewerbe-, Industrie- und Hafenfläche nur ein paar gepflanzte Bäume, im Wohngebiet mehr;
	# das Wüstenplateau ist eben, aber unbebaut und bekommt Kakteen
	var in_flat := {}
	for it in nature.items:
		var zone := layout.flat_at(it.pos.x, it.pos.z)
		if zone != &"":
			in_flat[zone] = int(in_flat.get(zone, 0)) + 1
	for zone: StringName in [&"gewerbegebiet", &"industrie", &"hafen"]:
		assert_lt(int(in_flat.get(zone, 0)), 45, "%s bleibt fast frei" % zone)
	assert_lt(int(in_flat.get(&"wohngebiet", 0)), 120, "nur ein paar Gartenbäume")


func test_gleicher_seed_gleiche_natur() -> void:
	var again := NaturePlan.new(layout, town)
	assert_eq(again.items.size(), nature.items.size())
	assert_eq(again.items[100].pos, nature.items[100].pos)
