extends GutTest
## Parzellen der Kulisse: eben, frei von Straßen, ohne Überlappung, jede Zone belebt.

var layout: ValleyLayout
var plan: TownPlan


func before_all() -> void:
	layout = ValleyLayout.new()
	plan = TownPlan.new(layout)


func test_jede_zone_hat_ihre_kulisse() -> void:
	assert_gt(plan.in_zone(&"wohngebiet").size(), 20, "Nachbarhäuser")
	assert_gt(plan.of_kind(&"warehouse").size(), 8, "leere Hallen")
	assert_eq(plan.of_kind(&"cafe").size(), 1, "Café")
	assert_eq(plan.of_kind(&"substation").size(), 1, "Umspannwerk")
	assert_eq(plan.of_kind(&"crane").size(), 3, "Kräne am Hafen")
	assert_gt(plan.of_kind(&"containers").size(), 4, "Container")
	assert_eq(plan.of_kind(&"diner").size(), 1, "Diner in der Wüste")
	assert_gt(plan.of_kind(&"factory").size(), 1, "Fabriken")
	assert_gt(plan.of_kind(&"pylon").size(), 5, "Strommasten")


func test_gebaeude_stehen_eben() -> void:
	for lot in plan.lots:
		if lot.kind in TownPlan.LOOSE:
			continue
		var r := TownPlan.footprint(lot)
		for p: Vector2 in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y), r.get_center()]:
			assert_almost_eq(layout.height(p.x, p.y), float(lot.height), 0.01, "%s bei %s" % [lot.id, p])


func test_keine_parzelle_auf_der_strasse() -> void:
	for lot in plan.lots:
		var r := TownPlan.footprint(lot)
		for p in TownPlan._samples(r):
			assert_false(layout.roads.on_road(p.x, p.y, 1.0), "%s bei %s" % [lot.id, p])


func test_parzellen_ueberlappen_nicht() -> void:
	for i in plan.lots.size():
		var a := TownPlan.footprint(plan.lots[i])
		for r in TownPlan.RESERVED:
			assert_false(a.intersects(r), "%s auf reservierter Fläche" % plan.lots[i].id)
		for j in range(i + 1, plan.lots.size()):
			assert_false(a.intersects(TownPlan.footprint(plan.lots[j])), "%s / %s" % [plan.lots[i].id, plan.lots[j].id])


func test_haeuser_schauen_zur_strasse() -> void:
	for lot in plan.of_kind(&"house"):
		var r := TownPlan.footprint(lot)
		var face: Vector2 = r.get_center() + TownPlan.front(lot) * (minf(r.size.x, r.size.y) * 0.5 + TownPlan.SETBACK + 2.0)
		assert_true(layout.roads.on_road(face.x, face.y, 1.5), "%s schaut nicht zur Straße" % lot.id)


func test_haendler_und_halle_im_gewerbegebiet() -> void:
	assert_eq(layout.flat_at(TownPlan.SHOP.x, TownPlan.SHOP.z), &"gewerbegebiet")
	assert_eq(layout.flat_at(TownPlan.HALL.x, TownPlan.HALL.z), &"gewerbegebiet")
	# beide liegen an der Main Street, Hof und Parkplatz grenzen an die Fahrbahn
	assert_true(layout.roads.on_road(TownPlan.HALL.x, Street.Z - Street.WIDTH * 0.5 + 0.1))
	assert_true(layout.roads.on_road(TownPlan.SHOP.x, TownPlan.SHOP.z - 0.5))
	assert_false(layout.roads.on_road(TownPlan.SHOP.x, TownPlan.SHOP.z + 2.0))


func test_gleicher_seed_gleiche_stadt() -> void:
	var again := TownPlan.new(layout)
	assert_eq(again.lots.size(), plan.lots.size())
	for i in plan.lots.size():
		assert_eq(again.lots[i].pos, plan.lots[i].pos)
		assert_eq(again.lots[i].kind, plan.lots[i].kind)


func test_alter_spielstand_zieht_mit_um() -> void:
	var in_hall := Transform3D(Basis(), TownPlan.OLD_HALL + Vector3(2, 0.5, -3))
	assert_eq(TownPlan.moved(in_hall, 1).origin, TownPlan.HALL + Vector3(2, 0.5, -3))
	var at_shop := Transform3D(Basis(), TownPlan.OLD_SHOP + Vector3(1, 0.4, 2))
	assert_eq(TownPlan.moved(at_shop, 1).origin, TownPlan.SHOP + Vector3(1, 0.4, 2))
	var in_garage := Transform3D(Basis(), Vector3(0.6, 0.2, 6.2))
	assert_eq(TownPlan.moved(in_garage, 1).origin, in_garage.origin, "Garage bleibt")
	assert_eq(TownPlan.moved(in_hall, TownPlan.LAYOUT_VERSION).origin, in_hall.origin, "neue Stände bleiben")


func test_abholplaetze_liegen_vor_dem_laden() -> void:
	var seen := {}
	for i in Shop.SLOTS:
		var s := Shop.slot(i)
		assert_false(seen.has(s), "Platz %d doppelt" % i)
		seen[s] = true
		assert_lt(absf(s.x), Shop.ZONE_SIZE.x * 0.5, "in der Zone")
		assert_lt(absf(s.z), Shop.ZONE_SIZE.z * 0.5)
	assert_eq(Shop.slot(Shop.SLOTS), Shop.slot(0), "danach wieder vorn")
	assert_lt(absf(Shop.slot(0).x), 1.0, "erste Ware mitten in der Zone")
