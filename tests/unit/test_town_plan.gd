extends GutTest
## Parzellen der Kulisse: eben, frei von Straßen, ohne Überlappung, jede Zone belebt.

var layout: ValleyLayout
var plan: TownPlan


func before_all() -> void:
	layout = ValleyLayout.new()
	plan = TownPlan.new(layout)


func test_jede_zone_hat_ihre_kulisse() -> void:
	assert_gt(plan.in_zone(&"wohngebiet").size(), 20, "Nachbarhäuser")
	assert_gt(plan.of_kind(&"warehouse").size(), 6, "leere Hallen")
	assert_eq(plan.of_kind(&"store").size(), 3, "begehbare Läden neben Blitzbyte")
	assert_eq(plan.of_kind(&"cafe").size(), 1, "Café")
	assert_eq(plan.of_kind(&"substation").size(), 1, "Umspannwerk")
	assert_eq(plan.of_kind(&"crane").size(), 3, "Kräne am Hafen")
	assert_gt(plan.of_kind(&"containers").size(), 4, "Container")
	assert_eq(plan.of_kind(&"diner").size(), 1, "Diner in der Wüste")
	assert_gt(plan.of_kind(&"factory").size(), 1, "Fabriken")
	assert_gt(plan.of_kind(&"pylon").size(), 5, "Strommasten")
	for kind: StringName in [&"townhall", &"lighthouse", &"arch", &"gas_station", &"solar_field", &"park_fly"]:
		assert_eq(plan.of_kind(kind).size(), 1, "Wahrzeichen %s" % kind)
	assert_eq(plan.of_kind(&"turbine").size(), 5, "Windräder auf dem Kamm")
	assert_eq(plan.of_kind(&"cooling_tower").size(), 2)
	for zone: StringName in [&"hang_1", &"hang_2", &"altstadt"]:
		assert_gt(plan.in_zone(zone).size(), 7, "Häuserzeilen auf %s" % zone)


func test_gebaeude_stehen_eben() -> void:
	for lot in plan.lots:
		if lot.kind in TownPlan.LOOSE or lot.kind == &"lighthouse":      # steht am Kopf der Mole
			continue
		var r := TownPlan.footprint(lot)
		for p: Vector2 in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y), r.get_center()]:
			assert_almost_eq(layout.height(p.x, p.y), float(lot.height), 0.01, "%s bei %s" % [lot.id, p])


func test_keine_parzelle_auf_der_strasse() -> void:
	for lot in plan.lots:
		if lot.kind in [&"arch", &"lighthouse"]:      # Bogen über der Straße, Turm am Ende der Mole
			continue
		var r := TownPlan.footprint(lot)
		for p in TownPlan._samples(r):
			assert_false(layout.roads.on_road(p.x, p.y, 1.0), "%s bei %s" % [lot.id, p])


func test_parzellen_ueberlappen_nicht() -> void:
	for i in plan.lots.size():
		var a := TownPlan.footprint(plan.lots[i])
		for r in TownPlan.RESERVED:
			assert_false(a.intersects(r), "%s auf reservierter Fläche" % plan.lots[i].id)
		for p in TownPlan.PLOTS:
			assert_false(a.intersects(TownPlan.plot_rect(p)), "%s auf Bauplatz %s" % [plan.lots[i].id, p.id])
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


func test_bauplaetze_sind_eben_und_anfahrbar() -> void:
	assert_eq(TownPlan.PLOTS.size(), 4, "auf zweien stehen inzwischen Bar und Bogenplatz")
	for p in TownPlan.PLOTS:
		var r := TownPlan.plot_rect(p)
		var f := layout.flat(p.zone)
		assert_eq(TownPlan.plot(p.id), p)
		for q in TownPlan._samples(r):
			assert_almost_eq(layout.height(q.x, q.y), float(f.height), 0.001, "%s bei %s" % [p.id, q])
			assert_false(layout.roads.on_road(q.x, q.y), "%s liegt auf einer Straße" % p.id)
		# Zufahrt: an der Straße, von dort ohne Stufe auf den Platz
		var from: Vector2 = p.access
		assert_true(layout.roads.on_road(from.x, from.y, 3.0), "%s Zufahrt" % p.id)
		var to := from.clamp(r.position, r.end)
		var before := layout.height(from.x, from.y)
		for i in range(1, 21):
			var q := from.lerp(to, i / 20.0)
			var h := layout.height(q.x, q.y)
			assert_lt(absf(h - before), 0.12 * from.distance_to(to) / 20.0 + 0.01, "%s Zufahrt zu steil bei %s" % [p.id, q])
			assert_false(layout.is_wet(q.x, q.y))
			before = h


func test_bauplaetze_gross_genug_fuer_ihren_zweck() -> void:
	assert_gte(TownPlan.plot(&"datacenter").size.x, 80.0)
	assert_gte(TownPlan.plot(&"campus").size.x, 150.0)
	assert_gte(TownPlan.plot(&"logistics").size.x, 70.0)
	for p in TownPlan.PLOTS:
		assert_gte(minf(p.size.x, p.size.y), 13.0, "%s: Wenden mit dem Van" % p.id)


func test_schilder_und_tafeln_stehen_neben_der_strasse() -> void:
	for b: Dictionary in Landmarks.BILLBOARDS:
		var across := Vector2(cos(deg_to_rad(b.yaw)), -sin(deg_to_rad(b.yaw))) * 4.2
		for q: Vector2 in [b.pos, b.pos + across, b.pos - across]:
			assert_false(layout.roads.on_road(q.x, q.y, 1.0), "Tafel %s" % b.text)
			assert_false(layout.is_wet(q.x, q.y), "Tafel %s" % b.text)
	for b: Dictionary in Landmarks.SIGNS:
		assert_false(layout.roads.on_road(b.pos.x, b.pos.y, 0.8), "Schild %s" % b.text)
	for b: Vector3 in Landmarks.BENCHES:
		assert_false(layout.roads.on_road(b.x, b.y, 1.0), "Bank bei %s" % b)
