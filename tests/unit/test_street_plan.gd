extends GutTest
## Straßenmöbel: Der Ort ist belebt, aber Fahrbahnen, Einfahrten und Eingänge bleiben frei.

var layout: ValleyLayout
var town: TownPlan
var plan: StreetPlan


func before_all() -> void:
	layout = ValleyLayout.new()
	town = TownPlan.new(layout)
	var t := Time.get_ticks_msec()
	plan = StreetPlan.new(town)
	gut.p("StreetPlan: %d Teile, %d Kollisionen in %d ms" % [plan.items.size(), plan.solids.size(), Time.get_ticks_msec() - t])


func _at(it: Dictionary) -> Vector2:
	var p := Instances.place(it).origin
	return Vector2(p.x, p.z)


func test_alles_kommt_vor_und_ist_im_bausatz() -> void:
	for piece: StringName in [&"lamp", &"mailbox", &"bin", &"hydrant", &"bench", &"litter", &"fence", &"hedge",
			&"manhole", &"planter", &"delineator", &"guardrail", &"tree_round"]:
		assert_gt(plan.of_piece(piece).size(), 1, "%s kommt vor" % piece)
	for it in plan.items:
		assert_not_null(Kit.mesh(it.piece), "%s im Bausatz" % it.piece)
	assert_lt(plan.items.size(), 3500, "nicht zu viel")
	assert_eq(plan.lamps.size(), plan.of_piece(&"lamp").size(), "jede Laterne leuchtet")


func test_fahrbahnen_bleiben_frei() -> void:
	for it in plan.items:
		if it.kind == &"manhole":
			continue
		var p := _at(it)
		assert_false(layout.roads.on_road(p.x, p.y, 0.15), "%s bei %s auf der Straße" % [it.piece, p])


func test_kollisionen_ragen_nicht_auf_die_strasse() -> void:
	for s in plan.solids:
		var xf: Transform3D = s.xf
		var half: float = float(s.size.x) * 0.5 if s.has("size") else 0.0
		for k: float in [-1.0, 0.0, 1.0]:
			var p := xf * Vector3(k * half, 0, 0)
			assert_false(layout.roads.on_road(p.x, p.z, 0.1), "Kollision bei %s auf der Straße" % p)


func test_garage_halle_und_haendler_bleiben_frei() -> void:
	# Einfahrt samt Schwenkbereich des Vans, Hof der Halle, Parkplatz und Abholzone
	var keep: Array[Rect2] = [Rect2(-6.0, 4.5, 11.0, 23.0),
		Rect2(TownPlan.HALL.x - 9.0, TownPlan.HALL.z + 6.0, 18.0, 12.0),
		Rect2(TownPlan.SHOP.x - 9.0, TownPlan.SHOP.z - 0.3, 18.0, 8.0)]
	for s in plan.solids:
		var p := Vector2(s.xf.origin.x, s.xf.origin.z)
		for r in keep:
			assert_false(r.has_point(p), "Kollision bei %s versperrt %s" % [p, r])


func test_sprungschneise_bleibt_frei() -> void:
	for it in plan.items:
		var o := Instances.place(it).origin
		assert_false(TownPlan.JUMP.has_point(Vector2(o.x, o.z)), "%s steht bei %s in der Schneise" % [it.kind, o])
	for s in plan.solids:
		var p := Vector2(s.xf.origin.x, s.xf.origin.z)
		assert_false(TownPlan.JUMP.has_point(p), "Kollision bei %s in der Schneise" % p)


func test_weg_zu_den_haustueren_bleibt_frei() -> void:
	for lot in town.of_kind(&"house"):
		var door := StreetPlan.door_x(lot)
		for out: float in [0.8, 2.0, 2.9, 4.0, 5.2]:
			var p := StreetPlan._before(lot, door, out)
			for s in plan.solids:
				var q: Vector3 = Transform3D(s.xf).affine_inverse() * Vector3(p.x, Transform3D(s.xf).origin.y, p.y)
				var size: Vector3 = s.size if s.has("size") else Vector3.ONE * float(s.radius) * 2.0
				assert_false(absf(q.x) < size.x * 0.5 + 0.35 and absf(q.z) < size.z * 0.5 + 0.35,
					"Weg zu %s versperrt bei %s" % [lot.id, p])


func test_auffahrten_und_wege_bleiben_frei() -> void:
	for s in plan.solids:
		var half: float = float(s.size.x) * 0.5 if s.has("size") else 0.0
		for k: float in [-1.0, 0.0, 1.0]:
			var p := Transform3D(s.xf) * Vector3(k * half, 0, 0)
			assert_true(plan.ground.ways.at(Vector2(p.x, p.z)).is_empty(), "Kollision bei %s steht auf einem Weg" % p)


func test_nichts_steht_in_gebaeuden() -> void:
	for it in plan.items:
		for lot in town.lots:
			assert_false(TownPlan.footprint(lot).grow(-0.05).has_point(_at(it)), "%s in %s" % [it.piece, lot.id])


func test_leitplanken_nur_wo_es_abwaerts_geht() -> void:
	for it in plan.of_piece(&"guardrail"):
		var p := _at(it)
		var road := layout.roads.nearest(p.x, p.y)
		var mid := layout.roads.point_at(road.road, road.s)
		var beyond := p + (p - mid).normalized() * 6.2
		assert_lt(layout.height(beyond.x, beyond.y), layout.roads.height_on(road.road, road.s) - 0.4, "Leitplanke bei %s" % p)


func test_gleicher_seed_gleiche_strasse() -> void:
	var again := StreetPlan.new(town)
	assert_eq(again.items, plan.items, "Host und Gast sehen dieselbe Straße")


func test_laternen_brennen_nachts() -> void:
	assert_true(Street.lamps_on(21.5))
	assert_true(Street.lamps_on(3.0))
	assert_false(Street.lamps_on(12.0))
