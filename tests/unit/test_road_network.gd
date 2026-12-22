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
				if ValleyLayout._rect_distance(p, f.center, f.half) < 22.0:      # der Uferplatz liegt neben der Straße
					reached = true
		assert_true(reached, "Straße in %s" % f.id)


func test_kreuzungen() -> void:
	var four_way := 0
	for j: Dictionary in net.junctions:
		if j.roads.size() == 3:
			four_way += 1
		for ri: int in j.roads:
			var s: float = net.nearest_on(ri, j.pos).s
			assert_almost_eq(net.height_on(ri, s), j.height, 0.02, "Höhe an der Kreuzung %s" % j.pos)
	assert_eq(four_way, 2, "Easy Street kreuzt die beiden mittleren Terrassen")
	assert_gt(net.junctions.size(), 25)
	assert_eq(net.junctions[0].host, net.road_index(&"main"))


func test_rundkurse_statt_sackgassen() -> void:
	# Jedes Straßenende mündet in eine andere Straße; nur die Mole endet am Leuchtturm
	for ri in net.roads.size():
		for s: float in [0.0, float(net.roads[ri].length)]:
			var p := net.point_at(ri, s)
			var joined := false
			for j: Dictionary in net.junctions:
				if ri in j.roads and p.distance_to(j.pos) < 3.0:
					joined = true
			if not joined:
				assert_eq(net.roads[ri].id, &"pier", "%s endet offen bei %s" % [net.roads[ri].id, p])


func test_ortsstrassen_liegen_auf_ihrer_flaeche() -> void:
	# Vor Garage, Händler und Halle exakt auf 0 (Intro, Kurier und Einfahrten rechnen damit)
	var main := net.road_index(&"main")
	for x in range(-460, 170, 5):
		if x < -225 or x > -105:
			assert_eq(net.height_on(main, net.nearest_on(main, Vector2(x, 19.5)).s), 0.0, "Main Street bei x %d" % x)
	# Hauptwege durch Ortsflächen bleiben auf deren Höhe; nur die Winding Way klettert dort los
	for ri in net.roads.size():
		var r: Dictionary = net.roads[ri]
		if not r.main or r.id == &"winding":
			continue
		var s := 0.0
		while s <= r.length:
			var p := net.point_at(ri, s)
			for f: Dictionary in ValleyLayout.FLATS:
				if ValleyLayout._rect_distance(p, f.center, f.half * 0.8) <= 0.0:
					assert_almost_eq(net.height_on(ri, s), f.height, 0.35, "%s bei %s" % [r.id, p])
			s += 10.0


func test_nicht_zu_steil() -> void:
	# Hauptwege sanft (für den beladenen Van), Abkürzungen dürfen beißen
	var steepest := 0.0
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
			s += 2.0
		assert_lt(worst, 0.085 if r.main and r.id != &"viaduct" else 0.17, "%s steilste Stelle bei %.0f m" % [r.id, at])
		steepest = maxf(steepest, worst)
	assert_gt(steepest, 0.14, "es gibt eine richtig steile Abkürzung")


func test_keine_stufen_in_der_fahrbahn() -> void:
	# Neigungswechsel je Profilschritt: 0,08 wäre bei 50 km/h schon eine Schanze
	for ri in net.roads.size():
		var prof: PackedFloat32Array = net.roads[ri].profile
		for k in range(1, prof.size() - 1):
			var bend := absf(prof[k + 1] - 2.0 * prof[k] + prof[k - 1]) / RoadNetwork.STEP
			assert_lt(bend, 0.065, "%s Knick bei %.0f m" % [net.roads[ri].id, k * RoadNetwork.STEP])


func test_kurven_sind_mit_dem_van_fahrbar() -> void:
	# Wendekreis des Vans: Radius etwa 6 m
	for ri in net.roads.size():
		var r: Dictionary = net.roads[ri]
		var s := 6.0
		while s < r.length - 6.0:
			var turn := absf(net.direction_at(ri, s - 5.0).angle_to(net.direction_at(ri, s + 5.0)))
			var radius := 10.0 / maxf(turn, 0.001)
			assert_gt(radius, 7.0, "%s zu eng bei %s" % [r.id, net.point_at(ri, s).round()])
			s += 3.0


func test_gelaende_liegt_eben_unter_der_fahrbahn() -> void:
	for ri in net.roads.size():
		var r: Dictionary = net.roads[ri]
		var s := 20.0
		while s < r.length - 20.0:
			if net.span_at(ri, s) == &"" and net.span_at(ri, s - 6.0) == &"" and net.span_at(ri, s + 6.0) == &"":
				var p := net.point_at(ri, s)
				var d := net.direction_at(ri, s)
				var side: Vector2 = Vector2(-d.y, d.x) * (float(r.half) - 0.2)
				var rh := net.height_on(ri, s)
				for q: Vector2 in [p, p + side, p - side]:
					assert_almost_eq(layout.height(q.x, q.y), rh, 0.08, "%s bei %s" % [r.id, q])
			s += 23.0


func test_strassen_fuehren_nicht_durchs_wasser() -> void:
	for ri in net.roads.size():
		var s := 0.0
		while s <= net.roads[ri].length:
			var p := net.point_at(ri, s)
			var over := net.span_at(ri, s)
			if over == &"":
				assert_false(layout.is_wet(p.x, p.y), "%s bei %.0f m steht im Wasser" % [net.roads[ri].id, s])
			elif over == RoadNetwork.BRIDGE and layout.is_wet(p.x, p.y):
				assert_gt(net.height_on(ri, s), layout.water_level(p.x, p.y) + 1.5, "%s bei %.0f m: Wasser reicht an die Brücke" % [net.roads[ri].id, s])
			s += 4.0


## Stellen, an denen zwei Straßen übereinander liegen: [obere, s, untere, s].
func _crossings() -> Array:
	var out := []
	for a in net.roads.size():
		for b in net.roads.size():
			if a == b:
				continue
			var s := 0.0
			while s <= net.roads[a].length:
				var hit := net.nearest_on(b, net.point_at(a, s))
				if hit.dist < 2.0 and net.height_on(a, s) - net.height_on(b, hit.s) > 1.0:
					out.append([a, s, b, float(hit.s)])
				s += 2.0
	return out


func test_ebenen_uebereinander() -> void:
	var over := {}
	for c: Array in _crossings():
		over["%s/%s" % [net.roads[c[0]].id, net.roads[c[2]].id]] = true
		assert_gt(net.height_on(c[0], c[1]) - net.height_on(c[2], c[3]), 6.0, "Platz für den Van unter %s" % net.roads[c[0]].id)
		# Die Höhe des Fragenden entscheidet, auf welcher Straße er ist
		var p := net.point_at(c[0], c[1])
		var low := net.height_on(c[2], c[3])
		assert_eq(net.nearest(p.x, p.y, low).road, c[2])
		assert_almost_eq(net.road_height(p.x, p.y, low), low, 0.3)
		assert_eq(net.nearest(p.x, p.y, net.height_on(c[0], c[1])).road, c[0])
	assert_true(over.has("viaduct/towpath"), "Viadukt über den Fluss und den Towpath")
	assert_true(over.has("winding/lakeshore"), "Winding Way über dem Tunnel")


func test_brueckenpfeiler_stehen_neben_den_strassen() -> void:
	for ri in net.roads.size():
		var r: Dictionary = net.roads[ri]
		for sp: Dictionary in r.spans:
			if sp.kind != RoadNetwork.BRIDGE:
				continue
			for s in RoadStructures.supports(r.id, sp):
				var p := net.point_at(ri, s)
				var d := net.direction_at(ri, s)
				for side: float in [-1.0, 0.0, 1.0]:
					var q: Vector2 = p + Vector2(-d.y, d.x) * side * (float(r.half) + 1.0)
					for other in net.roads.size():
						if other != ri:
							assert_gt(float(net.nearest_on(other, q).dist), float(net.roads[other].half) + 1.5, "Pfeiler von %s auf %s" % [r.id, net.roads[other].id])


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


func test_fahrbahn_liegt_auf_der_dammkrone() -> void:
	var ri := net.road_index(&"dam")
	for x in range(int(ValleyLayout.DAM.from.x), int(ValleyLayout.DAM.to.x) + 1, 2):
		var hit := net.nearest_on(ri, Vector2(x, ValleyLayout.DAM.from.y))
		assert_almost_eq(net.height_on(ri, hit.s), float(ValleyLayout.DAM.crest), 0.02, "bei x %d" % x)
		assert_lt(float(hit.dist), 0.3, "Straße mitten auf der Krone bei x %d" % x)


func test_mole_fuehrt_ueber_die_kaimauer() -> void:
	# Die Kaimauer (world/scenery.gd) ist samt Kante 1,44 m hoch und quert die Zufahrt
	var b: Dictionary = ValleyLayout.BASIN
	var south: float = b.center.y + b.half.y
	for z: float in [south - 1.0, south, south + float(b.edge) * 0.5, south + float(b.edge)]:
		assert_gt(net.road_height(648.0, z), 1.46, "Kaimauer steht im Weg bei z %.1f" % z)
	assert_lt(layout.height(648.0, 545.0), -4.0, "Hinter dem Leuchtturm ist Wasser, keine Böschung")


func test_art_des_abschnitts() -> void:
	var lake := net.road_index(&"lakeshore")
	var mid := net.nearest_on(lake, Vector2(184, 170))
	assert_eq(net.span_at(lake, mid.s), RoadNetwork.TUNNEL)
	assert_eq(net.span_at(lake, 5.0), &"")
	var dam := net.road_index(&"dam")
	assert_eq(net.span_at(dam, net.nearest_on(dam, Vector2(-240, -414)).s), RoadNetwork.DAM)
