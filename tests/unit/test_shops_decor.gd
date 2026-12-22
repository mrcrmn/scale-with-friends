extends GutTest
## Läden und Stände: Modelle vorhanden und im Dreiecks-Rahmen, Plätze frei, auf jedem Rechner gleich.

const BUDGET := 8000
const OWN_PLACE: Array[StringName] = [&"truck", &"vending", &"market_1", &"market_2", &"flea", &"ice"]

var town: TownPlan
var nature: NaturePlan
var plan: ShopsPlan


func before_all() -> void:
	var layout := ValleyLayout.new()
	town = TownPlan.new(layout)
	nature = NaturePlan.new(layout, town)
	plan = ShopsPlan.new(DecorSpots.new(town, nature))


func test_alle_modelle_sind_in_der_datei() -> void:
	var names := {&"tumbleweed": true}
	for it in plan.items + plan.cloths:
		names[it.model] = true
	for ad in ShopsPlan.ADS:
		names[ad] = true
	for model: StringName in names:
		var tris := _triangles(model)
		assert_between(tris, 12, BUDGET, "%s: %d Dreiecke" % [model, tris])


func test_jeder_ort_hat_sein_wichtigstes_stueck() -> void:
	for model: StringName in [&"display_boxes", &"display_pc", &"mascot", &"tube_fan", &"queue_sign", &"vending_cables", &"cart_bay",
			&"coffee_bar", &"chalk_board", &"light_string", &"cargo_bike", &"diner_sign", &"roof_burger", &"jukebox", &"gas_pump",
			&"food_truck", &"step_crate", &"vending_drinks", &"vending_snacks", &"market_stall", &"flea_table", &"ice_cart", &"news_box", &"billboard"]:
		assert_true(plan.items.any(func(it: Dictionary) -> bool: return it.model == model), String(model))
	assert_gt(plan.boards.size(), 3, "Plakatwände")
	assert_gt(plan.people.size(), 8, "Blobs an den Ständen")


func test_nichts_steht_auf_der_strasse_oder_in_der_abholzone() -> void:
	var slot := Rect2(TownPlan.SHOP.x - 6.5, TownPlan.SHOP.z + 0.7, 13.0, 2.8)
	for it in plan.items:
		if it.solid == Vector3.ZERO:
			continue
		var o: Vector3 = it.xf.origin
		assert_false(town.layout.roads.on_road(o.x, o.z, 0.1), "%s auf der Straße" % it.model)
		assert_false(slot.has_point(Vector2(o.x, o.z)), "%s in der Abholzone" % it.model)
	for who in plan.people:
		var o: Vector3 = who.xf.origin
		assert_false(town.layout.roads.on_road(o.x, o.z, 0.4), "Blob auf der Straße")


## Vor der Tür von Café und Diner bleibt ein Weg zur Straße frei.
func test_tueren_bleiben_frei() -> void:
	for door: Array in [[&"cafe", 1.5], [&"diner", 0.0], [&"store", 0.0]]:
		var f: Transform3D = plan.sites[door[0]]
		var way := f.affine_inverse()
		for it in plan.items:
			var at: Vector3 = way * (it.xf as Transform3D).origin
			if it.solid == Vector3.ZERO or at.z < -0.1 or at.z > 6.0 or absf(at.x) > 14.0:
				continue
			assert_gt(absf(at.x - float(door[1])), 0.9, "%s vor der Tür (%s)" % [it.model, door[0]])


func test_staende_stehen_eben_und_frei() -> void:
	var fresh := DecorSpots.new(town, nature)
	for site in OWN_PLACE:
		assert_true(plan.sites.has(site), String(site))
		if plan.sites.has(site):
			var o: Vector3 = plan.sites[site].origin
			assert_true(fresh.is_free(Vector2(o.x, o.z), 1.2, 0.3), "%s ist frei" % site)
			assert_almost_eq(o.y, town.layout.height(o.x, o.z), 0.05)


func test_plakatwaende_halten_abstand() -> void:
	for a in plan.boards:
		for b in plan.boards:
			if a != b:
				assert_gt((a.xf as Transform3D).origin.distance_to(b.xf.origin), 150.0)


## Host und Gast bauen dieselbe Welt.
func test_plan_ist_immer_gleich() -> void:
	var again := ShopsPlan.new(DecorSpots.new(town, nature))
	assert_eq(again.items.size(), plan.items.size())
	assert_eq(str(again.sites), str(plan.sites))


func test_licht_geht_abends_an() -> void:
	assert_eq(ShopsLife.darkness(12.0), 0.0)
	assert_eq(ShopsLife.darkness(23.0), 1.0)
	assert_eq(ShopsLife.darkness(2.0), 1.0)
	assert_between(ShopsLife.darkness(20.0), 0.1, 0.9)


func test_kreidetafel_wechselt() -> void:
	var seen := {}
	for i in ShopsLife.JOKES.size():
		seen[ShopsLife.joke_index(i * ShopsLife.JOKE_HOURS + 0.1)] = true
	assert_eq(seen.size(), ShopsLife.JOKES.size(), "jeder Witz kommt dran")


func test_deko_baut_sich_auf() -> void:
	var decor := ShopsDecor.new(DecorSpots.new(town, nature))
	add_child_autofree(decor)
	assert_eq(decor.find_children("*", "Label3D", true, false).size(), plan.labels.size())
	for site: StringName in plan.sites:
		var at: Vector3 = plan.sites[site].origin
		assert_true(decor.find_children("*", "MeshInstance3D", false, false).any(func(mi: MeshInstance3D) -> bool: return mi.position.is_equal_approx(at)), "Netz für %s" % site)
	for mi: MeshInstance3D in decor.find_children("*", "MeshInstance3D", false, false):
		assert_lt(mi.mesh.get_surface_count(), 22, "wenige Zeichenaufrufe je Ort")
	assert_eq(decor.find_children("*", "BlobModel", true, false).size(), 0, "Blobs erst in der Nähe")


func _triangles(model: StringName) -> int:
	var mi: MeshInstance3D = autofree(ModelShelf.take(ShopsDecor.FILE, model))
	if mi == null:
		return 0
	var n := 0
	for i in mi.mesh.get_surface_count():
		n += (mi.mesh as ArrayMesh).surface_get_array_index_len(i) / 3
	return n
