extends GutTest
## Straßennetz von Valley County: verbunden, eben, nicht zu steil, trocken, erreicht alle Zonen.

var layout: ValleyLayout
var net: RoadNetwork


func before_all() -> void:
	layout = ValleyLayout.new()
	net = layout.roads


func test_alle_strassen_sind_verbunden() -> void:
	assert_true(net.connected(), "jede Straße hängt über Kreuzungen an der Main Street")


func test_jede_zone_hat_eine_strasse() -> void:
	for f: Dictionary in ValleyLayout.FLATS:
		var reached := false
		for ri in net.roads.size():
			for p: Vector2 in net.roads[ri].line:
				if layout.flat_at(p.x, p.y) == f.id:
					reached = true
		assert_true(reached, "Straße in %s" % f.id)


func test_kreuzungen() -> void:
	var main := net.road_index(&"main")
	var four_way := 0
	var links := 0
	for j: Dictionary in net.junctions:
		if j.link:
			links += 1
		elif j.roads.size() == 3:
			four_way += 1
		for ri: int in j.roads:
			var s: float = net.nearest_on(ri, j.pos).s
			assert_almost_eq(net.height_on(ri, s), j.height, 0.02, "Höhe an der Kreuzung %s" % j.pos)
	assert_eq(four_way, 1, "Birch Road kreuzt die Main Street")
	assert_eq(links, 1, "Main Street geht in die Lakeshore Road über")
	assert_eq(net.junctions.size(), 4)
	assert_eq(net.junctions[0].host, main)


func test_in_ebenen_flaechen_exakt_auf_deren_hoehe() -> void:
	for ri in net.roads.size():
		var r: Dictionary = net.roads[ri]
		var s := 0.0
		while s <= r.length:
			var p := net.point_at(ri, s)
			for f: Dictionary in ValleyLayout.FLATS:
				# einen Profilschritt Abstand zum Rand der Fläche
				var inside := true
				for o: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
					var q := p + o * RoadNetwork.STEP
					if layout.flat_at(q.x, q.y) != f.id:
						inside = false
				if inside:
					assert_almost_eq(net.height_on(ri, s), f.height, 0.0001, "%s bei %s" % [r.id, p])
			s += 10.0


func test_nicht_zu_steil() -> void:
	for ri in net.roads.size():
		var r: Dictionary = net.roads[ri]
		var worst := 0.0
		var at := 0.0
		var s := 0.0
		while s + 10.0 <= r.length:
			var g := absf(net.height_on(ri, s + 10.0) - net.height_on(ri, s)) / 10.0
			if g > worst:
				worst = g
				at = s
			s += 5.0
		assert_lt(worst, 0.12, "%s steilste Stelle bei %.0f m" % [r.id, at])


func test_gelaende_liegt_eben_unter_der_fahrbahn() -> void:
	for ri in net.roads.size():
		var r: Dictionary = net.roads[ri]
		var s := 20.0
		while s < r.length - 20.0:
			var p := net.point_at(ri, s)
			var d := net.direction_at(ri, s)
			var side: Vector2 = Vector2(-d.y, d.x) * (float(r.half) - 0.2)
			var rh := net.height_on(ri, s)
			for q: Vector2 in [p, p + side, p - side]:
				assert_almost_eq(layout.height(q.x, q.y), rh, 0.06, "%s bei %s" % [r.id, q])
			s += 37.0


func test_strassen_fuehren_nicht_durchs_wasser() -> void:
	for ri in net.roads.size():
		var r: Dictionary = net.roads[ri]
		var s := 0.0
		while s <= r.length:
			var p := net.point_at(ri, s)
			var wet := maxf(layout.lake_weight(p.x, p.y), layout.river_weight(p.x, p.y))
			assert_eq(wet, 0.0, "%s bei %.0f m liegt in See oder Fluss" % [r.id, s])
			s += 8.0


func test_heutige_strasse_bleibt_wo_sie_ist() -> void:
	assert_true(net.on_road(0.0, Street.Z))
	assert_true(net.on_road(TownPlan.HALL.x, Street.Z + Street.WIDTH * 0.5 - 0.1))
	assert_false(net.on_road(0.0, 5.0), "Garage")
	assert_false(net.on_road(TownPlan.SHOP.x, Street.Z + 10.0), "Händler")
	assert_almost_eq(net.roads[net.road_index(&"main")].half, Street.WIDTH * 0.5, 0.001)


func test_chaikin_behaelt_enden_und_rundet_ecken() -> void:
	var pts := PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(10, 10)])
	var out := RoadNetwork.chaikin(pts, 2)
	assert_eq(out[0], Vector2(0, 0))
	assert_eq(out[out.size() - 1], Vector2(10, 10))
	assert_gt(out.size(), pts.size())
	for p: Vector2 in out:
		assert_ne(p, Vector2(10, 0), "Ecke ist weg")


func test_einfluss_faellt_zur_seite_ab() -> void:
	var main := net.road_index(&"main")
	var p := net.point_at(main, 20.0)
	assert_eq(net.influence(p.x, p.y, 0.0).x, 1.0)
	assert_eq(net.influence(p.x, p.y + 200.0, 0.0).x, 0.0)
