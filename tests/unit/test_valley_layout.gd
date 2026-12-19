extends GutTest
## Karte von Valley County ohne Terrain3D: Ebenen, Ränder, Wasser, Befahrbarkeit.

var layout: ValleyLayout


func before_all() -> void:
	layout = ValleyLayout.new()


func test_heutige_orte_liegen_exakt_auf_null() -> void:
	# Garage, Straße (±90 m) und Einfahrt; Händler und Halle stehen im Gewerbegebiet (test_town_plan)
	var worst := 0.0
	for xi in range(-90, 91, 6):
		for zi in range(-20, 36, 4):
			worst = maxf(worst, absf(layout.height(xi, zi)))
	assert_almost_eq(worst, 0.0, 0.0001, "Wohngebiet bleibt eben")


func test_jede_ebene_flaeche_hat_ihre_hoehe() -> void:
	for f: Dictionary in ValleyLayout.FLATS:
		var c: Vector2 = f.center
		var half: Vector2 = f.half
		for p: Vector2 in [c, c + half * 0.9, c - half * 0.9, c + Vector2(half.x, -half.y) * 0.9]:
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
	assert_eq(layout.ground(desert.x, desert.y), ValleyLayout.Ground.SAND)
	assert_eq(layout.ground(lake.x, lake.y), ValleyLayout.Ground.LAKEBED)
	assert_eq(layout.ground(ValleyLayout.HALF - 10.0, -300.0), ValleyLayout.Ground.ROCK)


func test_innen_ueberall_befahrbar() -> void:
	# Abseits des Randgebirges ist nichts steiler als etwa 30 Grad
	var limit := ValleyLayout.HALF - ValleyLayout.BORDER
	var step := ValleyLayout.SPACING
	var worst := 0.0
	var worst_at := Vector2.ZERO
	for xi in range(-int(limit), int(limit), 16):
		for zi in range(-int(limit), int(limit), 16):
			# Die Kante des Hafenbeckens ist steil gewollt: Dort steht die Kaimauer
			if layout.basin_weight(xi, zi) > 0.0 or layout.basin_weight(xi + step, zi) > 0.0 or layout.basin_weight(xi, zi + step) > 0.0:
				continue
			var h := layout.height(xi, zi)
			var gx := absf(layout.height(xi + step, zi) - h) / step
			var gz := absf(layout.height(xi, zi + step) - h) / step
			if maxf(gx, gz) > worst:
				worst = maxf(gx, gz)
				worst_at = Vector2(xi, zi)
	assert_lt(worst, 0.58, "steilste Stelle bei %s" % worst_at)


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
