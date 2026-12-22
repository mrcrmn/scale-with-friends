extends GutTest
## Solarfeld und Windkamm auf der Karte: Tische, Hof, Zufahrten

static var town: TownPlan
static var ways: WayPlan
static var plan: RenewablesPlan


func before_all() -> void:
	town = TownPlan.new(ValleyLayout.new())
	ways = WayPlan.new(town)
	plan = RenewablesPlan.new(town)


func test_every_table_stands_on_the_field() -> void:
	var seen := {}
	for row in RenewablesPlan.ROW_ORDER.size():
		for i in RenewablesPlan.tables():
			var p := plan.table(row, i)
			assert_true(plan.rect.grow(-1.0).encloses(Rect2(p.x - 3.0, p.z - 1.4, 6.0, 2.8)), "Reihe %d, Tisch %d" % [row, i])
			assert_eq(plan.table_at(p.x), i)
			seen[Vector2(p.x, p.z)] = true
	assert_eq(seen.size(), RenewablesData.current().rows * RenewablesData.current().tables, "Kein Tisch doppelt")
	assert_eq(RenewablesPlan.ROW_ORDER.size(), RenewablesData.current().rows)


func test_rows_grow_outwards_from_the_gate() -> void:
	var last := 0.0
	for row in RenewablesPlan.ROW_ORDER.size():
		var off := absf(plan.row_z(row) - plan.gate().z)
		assert_gte(off, last - 0.01)
		last = off


func test_things_in_the_yard_do_not_touch() -> void:
	var boxes: Array[Rect2] = []
	for i in RenewablesData.current().units:
		var p := plan.pad(i)
		boxes.append(Rect2(p.x - 1.6, p.z - 3.35, 3.2, 6.7))
	var b := plan.big_battery()
	boxes.append(Rect2(b.x - 1.5, b.z - 1.5, 3.0, 3.0))
	var s := plan.shed().origin
	boxes.append(Rect2(s.x - 1.9, s.z - 1.3, 3.8, 2.6))
	var g := plan.gate()
	boxes.append(Rect2(g.x, g.z - 3.0, RenewablesPlan.HOF, 6.0))      # hier fährt man herein
	for e: Array in plan.supplies():
		boxes.append(Rect2(e[1].x - 0.9, e[1].z - 1.3, 1.8, 2.6) if e[0] == &"rn_pallet" else Rect2(e[1].x - 0.4, e[1].z - 0.4, 0.8, 0.8))
	for i in boxes.size():
		assert_true(plan.rect.encloses(boxes[i]), "Kasten %d liegt im Feld" % i)
		assert_lt(boxes[i].end.x, plan.inverter(0).x - 0.5 if i < boxes.size() - plan.supplies().size() - 1 else INF)
		for k in i:
			assert_false(boxes[i].intersects(boxes[k]), "Kasten %d und %d" % [i, k])


func test_driveways_reach_a_road() -> void:
	var drive := ways.of_id(&"solar_drive")
	assert_false(drive.is_empty(), "Zufahrt zum Solarfeld")
	assert_eq(town.layout.roads.roads[drive.road].kind, RoadNetwork.COUNTRY)
	assert_almost_eq(drive.line[-1], Vector2(plan.gate().x, plan.gate().z), Vector2(0.01, 0.01))
	for i in plan.turbines.size():
		var w := ways.of_id(StringName("ridge_%d" % i))
		assert_false(w.is_empty(), "Weg zum Windrad %d" % i)
		if w.is_empty():
			continue
		assert_lt((w.line[0] as Vector2).distance_to(plan.mouths[i]), 1.0)
		assert_lt(float(w.length), 60.0)


func test_ways_stay_clear_of_other_ways_and_houses() -> void:
	for w in ways.ways:
		if not String(w.id).begins_with("ridge_") and w.id != &"solar_drive":
			continue
		var steep := 0.0
		for k in range(1, int(w.length)):
			var a := ways.point(w, k, 0.0)
			var b := ways.point(w, k - 1.0, 0.0)
			steep = maxf(steep, absf(town.layout.height(a.x, a.y) - town.layout.height(b.x, b.y)))
			for lot in town.lots:
				if StringName(lot.id) != w.lot:
					assert_false(TownPlan.footprint(lot).has_point(a), "%s läuft durch %s" % [w.id, lot.id])
		assert_lt(steep, 0.4, "%s ist befahrbar (steil ist nur die Böschung der Straße)" % w.id)


func test_no_trees_on_the_driveways() -> void:
	var trees := NaturePlan.new(town.layout, town).items
	assert_gt(trees.size(), 500)
	for it in trees:
		var w := ways.at(Vector2(it.pos.x, it.pos.z))
		if not w.is_empty():
			assert_false(String(w.id).begins_with("ridge_") or String(w.id).begins_with("solar_"), "%s steht auf %s" % [it.kind, w.id])


func test_both_sites_are_on_the_map() -> void:
	var places := Places.new(town.layout, town)
	var gate := plan.gate()
	assert_almost_eq((places.get_place(&"solar").pos as Vector2).distance_to(Vector2(gate.x, gate.z)), 0.0, 0.1)
	assert_eq(places.get_place(&"wind").pos, plan.sign_at)


func test_brakes_and_sign_have_room() -> void:
	assert_false(town.layout.roads.on_road(plan.sign_at.x, plan.sign_at.y, 2.0), "Tafel steht neben der Straße")
	assert_true(ways.at(plan.sign_at, 2.0).is_empty(), "und neben dem Weg")
	for i in plan.turbines.size():
		var b := plan.brake(i, town.layout).origin
		assert_gt(Vector2(b.x, b.z).distance_to(plan.turbines[i].pos), 3.0, "Schrank steht vor dem Turm")


func test_empty_maps_do_not_break() -> void:
	var empty := TownPlan.new(ValleyLayout.new())
	empty.lots.clear()
	assert_false(RenewablesPlan.fits(empty))
	assert_eq(RenewablesPlan.taken(empty).size(), 0)
