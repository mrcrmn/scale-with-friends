extends GutTest
## Flackern und Viertel in der Welt (GridGlow).

func test_every_district_has_an_area() -> void:
	var grid := GameSim.new(SimConfig.from_site(SimConfig.load_site(), 1)).valley
	for d: Dictionary in grid.districts:
		assert_true(GridGlow.AREAS.has(d.id), "Rechteck für %s" % d.id)
	assert_eq(GridGlow.AREAS.size(), grid.districts.size())


func test_areas_do_not_overlap() -> void:
	var ids := GridGlow.AREAS.keys()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			assert_false((GridGlow.AREAS[ids[i]] as Rect2).intersects(GridGlow.AREAS[ids[j]]), "%s und %s" % [ids[i], ids[j]])


func test_player_buildings_and_casino_stay_lit() -> void:
	for at: Vector3 in [Vector3.ZERO, Hall.ORIGIN, TownPlan.CASINO]:
		assert_true(GridGlow.is_own(Vector2(at.x, at.z)), str(at))
	assert_false(GridGlow.is_own(Vector2(0, -16)))


func test_no_flicker_without_strain() -> void:
	for i in 200:
		assert_eq(GridGlow.flicker(0.0, i * 0.013), 1.0)


func test_flicker_dips_but_never_goes_black_and_repeats() -> void:
	var low := 1.0
	for i in 4000:
		var v := GridGlow.flicker(1.0, i * 0.0011)
		low = minf(low, v)
		assert_between(v, 0.0, 1.0)
		if i % 100 == 0:
			assert_eq(v, GridGlow.flicker(1.0, i * 0.0011), "gleiche Uhr, gleiches Bild")
	assert_lt(low, 0.5)
	assert_gt(low, 0.05)


func test_at_most_two_dips_a_second() -> void:
	# Schnelle Blitze wären unangenehm und für manche gefährlich
	var dips := 0
	var under := false
	for i in 6000:
		var v := GridGlow.flicker(1.0, i * 0.01 / GridGlow.SECONDS_PER_HOUR)
		if v < 0.6 and not under:
			dips += 1
			under = true
		elif v > 0.7:
			under = false
	assert_lt(dips, 120)
	assert_gt(dips, 5)
