extends GutTest
## Karte von Valley County ohne Terrain3D: Ebenen, Ränder, Wasser, Befahrbarkeit.

var layout: ValleyLayout


func before_all() -> void:
	layout = ValleyLayout.new()


func test_heutige_orte_liegen_exakt_auf_null() -> void:
	# Garage, Straße (±90 m) und Einfahrt (dahinter beginnt der Hang); Händler und Halle stehen im Gewerbegebiet (test_town_plan)
	var worst := 0.0
	for xi in range(-90, 91, 6):
		for zi in range(-20, 28, 4):
			worst = maxf(worst, absf(layout.height(xi, zi)))
	assert_almost_eq(worst, 0.0, 0.005, "Wohngebiet bleibt eben")


func test_jede_ebene_flaeche_hat_ihre_hoehe() -> void:
	for f: Dictionary in ValleyLayout.FLATS:
		var c: Vector2 = f.center
		var half: Vector2 = f.half
		for p: Vector2 in [c, c + half * 0.9, c - half * 0.9, c + Vector2(half.x, -half.y) * 0.9]:
			if layout.roads.on_road(p.x, p.y, 12.0):
				continue      # hier formt die Straße das Gelände
			assert_almost_eq(layout.height(p.x, p.y), f.height, 0.0001, "%s bei %s" % [f.id, p])
		assert_eq(layout.flat_at(c.x, c.y), f.id)


func test_raender_steigen_an() -> void:
	var e := ValleyLayout.HALF - 15.0
	for p: Vector2 in [Vector2(e, 0), Vector2(-e, 0), Vector2(0, e), Vector2(0, -e), Vector2(-e, -e), Vector2(e, -300)]:
		assert_gt(layout.height(p.x, p.y), 35.0, "Rand bei %s" % p)


func test_see_und_fluss_liegen_unter_dem_wasserspiegel() -> void:
	var lake: Vector2 = ValleyLayout.LAKE.center
	assert_lt(layout.height(lake.x, lake.y), ValleyLayout.WATER_LEVEL - 5.0, "See ist tief")
	var r := ValleyLayout.RIVER
	for i in r.size() - 1:
		var mid := (r[i] + r[i + 1]) * 0.5
		if absf(mid.x) < ValleyLayout.HALF and absf(mid.y) < ValleyLayout.HALF:
			assert_lt(layout.height(mid.x, mid.y), ValleyLayout.WATER_LEVEL, "Fluss bei %s" % mid)


func test_hafen_bleibt_trocken() -> void:
	var f := layout.flat(&"hafen")
	assert_gt(layout.height(f.center.x, f.center.y), ValleyLayout.WATER_LEVEL + 1.0)


func test_bodenarten() -> void:
	var desert: Vector2 = layout.flat(&"wueste").center
	var lake: Vector2 = ValleyLayout.LAKE.center
	assert_eq(layout.ground(0, 0), ValleyLayout.Ground.GRASS)
	assert_eq(layout.ground(0, 215), ValleyLayout.Ground.PAVED, "Marktplatz")
	assert_eq(layout.ground(desert.x, desert.y), ValleyLayout.Ground.SAND)
	assert_eq(layout.ground(lake.x, lake.y), ValleyLayout.Ground.LAKEBED)
	assert_eq(layout.ground(ValleyLayout.HALF - 10.0, -300.0), ValleyLayout.Ground.ROCK)


func test_innen_fast_ueberall_befahrbar() -> void:
	# Abseits von Randgebirge, Mauern und Felswänden ist kaum etwas steiler als etwa 30 Grad
	var limit := ValleyLayout.HALF - ValleyLayout.BORDER
	var step := ValleyLayout.SPACING
	var steep := 0
	var all := 0
	for xi in range(-int(limit), int(limit), 16):
		for zi in range(-int(limit), int(limit), 16):
			var h := layout.height(xi, zi)
			all += 1
			if maxf(absf(layout.height(xi + step, zi) - h), absf(layout.height(xi, zi + step) - h)) / step > 0.58:
				steep += 1
	assert_lt(float(steep) / all, 0.05, "%d von %d Stellen sind steil" % [steep, all])


func test_neben_der_strasse_kein_abgrund() -> void:
	# Wer mit einem Rad von der Straße kommt, stürzt nicht ab (Brücken haben Brüstungen)
	var net := layout.roads
	for ri in net.roads.size():
		var s := 12.0
		while s < net.roads[ri].length - 12.0:
			if net.span_at(ri, s - 8.0) == &"" and net.span_at(ri, s + 8.0) == &"" and net.span_at(ri, s) == &"":
				var p := net.point_at(ri, s)
				var d := net.direction_at(ri, s)
				for side: float in [-1.0, 1.0]:
					var q: Vector2 = p + Vector2(-d.y, d.x) * side * (float(net.roads[ri].half) + 1.5)
					assert_almost_eq(layout.height(q.x, q.y), net.height_on(ri, s), 0.9, "%s bei %s" % [net.roads[ri].id, q.round()])
			s += 9.0


func test_gleicher_seed_gleiche_karte() -> void:
	var other := ValleyLayout.new()
	for p: Vector2 in [Vector2(300, 200), Vector2(-700, 650), Vector2(10, -800)]:
		assert_eq(other.height(p.x, p.y), layout.height(p.x, p.y))
		assert_eq(other.color(p.x, p.y), layout.color(p.x, p.y))


func test_hafenbecken_reicht_vom_see_bis_zur_kaimauer() -> void:
	var b: Dictionary = ValleyLayout.BASIN
	var c: Vector2 = b.center
	var half: Vector2 = b.half
	# Wasser durchgehend vom See bis kurz vor die Kante
	for z in range(int(c.y - half.y), int(c.y + half.y), 6):
		assert_lt(layout.height(c.x, z), ValleyLayout.WATER_LEVEL - 2.0, "Becken bei z %d" % z)
	# Hinter der Kante beginnt die ebene Hafenfläche
	var quay: float = c.y + half.y + float(b.edge) + 0.5
	assert_almost_eq(layout.height(c.x, quay), 1.0, 0.001)
	assert_eq(layout.ground(c.x, c.y), ValleyLayout.Ground.LAKEBED)


func test_stadt_am_hang() -> void:
	# Drei Terrassen übereinander, dazwischen genau eine Zelle für die Stützmauer
	assert_almost_eq(layout.height(2, 215) - layout.height(0, 0), 21.0, 0.001, "Marktplatz über der Garage")
	for w: Dictionary in RoadStructures.WALLS.slice(0, 3):
		assert_gt(layout.height(60, w.high) - layout.height(60, w.low), 2.0, "Mauer bei z %.0f" % w.low)


func test_bauwerke_liegen_auf_dem_raster() -> void:
	# Mauern verstecken genau eine Zelle; Tunnelmünder liegen so, dass auch grobe Stufen ein Loch haben
	for w: Dictionary in RoadStructures.WALLS:
		for v: float in [w.low, w.high]:
			assert_almost_eq(fposmod(v, ValleyLayout.SPACING), 0.0, 0.001)
	var mouths := layout.portals()
	assert_eq(mouths.size(), 2)
	for m: Dictionary in mouths:
		assert_eq(m.pos, (m.pos as Vector2).snapped(Vector2.ONE * 8.0))
		assert_true(layout.is_hole(m.pos.x, m.pos.y))
		var out: Vector2 = m.pos - m.into * 6.0
		assert_false(layout.is_hole(out.x, out.y))
		assert_almost_eq(layout.height(out.x, out.y), layout.roads.road_height(out.x, out.y), 0.1, "vor dem Mund liegt das Gelände an der Fahrbahn")
	# Über dem Tunnel liegt genug Berg
	assert_gt(layout.height(184, 170), 8.0)


func test_stausee_liegt_ueber_dem_fluss() -> void:
	assert_true(layout.is_wet(-218, -520))
	assert_almost_eq(layout.water_level(-218, -520), 18.6, 0.001)
	assert_almost_eq(layout.water_level(-230, -300), ValleyLayout.WATER_LEVEL, 0.001)
	assert_gt(float(ValleyLayout.DAM.crest), 18.6 + 1.5, "Krone über dem Spiegel")
	assert_false(layout.is_wet(0, 0))


func test_ufer_halten_das_wasser() -> void:
	# Rund um jedes stehende Gewässer liegt der Boden über dem Spiegel (vor der Staumauer der Beton)
	for p: Dictionary in ValleyLayout.POOLS:
		for deg in range(0, 360, 5):
			var q: Vector2 = Vector2(p.center) + Vector2.from_angle(deg_to_rad(deg)) * Vector2(p.radius) * 1.08
			if p.has("wall") and (p.wall as Rect2).grow(16.0).has_point(q):
				continue
			assert_gt(layout.height(q.x, q.y), float(p.level), "%s läuft aus bei %s" % [p.id, q.round()])
