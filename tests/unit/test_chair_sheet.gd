extends GutTest
## Bahn „Rolling Release“: Weite, Zug, Wischen, Stöße, Banden, Punkte.


func _slide(power: float, pull := 0.0, sweep := 0.0, angle := 0.0) -> ChairSheet:
	var s := ChairSheet.new()
	s.push(0, 0.0, angle, power, pull)
	assert_true(s.settle(sweep), "kommt zur Ruhe")
	return s


func test_staerke_trifft_die_weite() -> void:
	for far: float in [8.0, 11.0, 13.0, 14.5]:
		var s := _slide(ChairSheet.power_for(far))
		assert_almost_eq(s.chairs[0].p.y, far, 0.08)
		assert_almost_eq(s.chairs[0].p.x, 0.0, 0.001)
	assert_between(ChairSheet.power_for(13.0), 0.45, 0.75, "die Ringe liegen in der Mitte der Anzeige")


func test_stuhl_zieht_zur_seite_und_wischen_hilft() -> void:
	var p := ChairSheet.power_for(12.0)
	var right := _slide(p, 1.0)
	var left := _slide(p, -1.0)
	assert_gt(right.chairs[0].p.x, 0.5)
	assert_almost_eq(left.chairs[0].p.x, -right.chairs[0].p.x, 0.001)
	var swept := _slide(p, 1.0, 1.0)
	assert_gt(swept.chairs[0].p.y, right.chairs[0].p.y + 2.0, "gewischt rollt er weiter")
	assert_lt(swept.chairs[0].p.x, right.chairs[0].p.x * 0.8, "und gerader")


func test_richtung_positiv_ist_rechts() -> void:
	assert_gt(_slide(0.5, 0.0, 0.0, 0.05).chairs[0].p.x, 0.3)


func test_zu_kurz_und_zu_weit() -> void:
	assert_eq(_slide(0.05).chairs[0].out, ChairSheet.SHORT)
	assert_eq(_slide(1.0).chairs[0].out, ChairSheet.PAST)
	assert_true(_slide(ChairSheet.power_for(13.0)).chairs[0].on())


func test_stoss_wirft_hinaus() -> void:
	var s := ChairSheet.new()
	var other := s.put(1, ChairSheet.HOUSE)
	s.push(0, 0.0, 0.0, 0.95, 0.0)
	s.settle()
	assert_false(other.on(), "der andere rollt in den Container")
	assert_true(s.chairs[1].on(), "der eigene bleibt fast stehen")
	assert_true(s.hits.any(func(h: Dictionary) -> bool: return h.kind == &"chair"))


func test_stoesse_erhalten_den_schwung() -> void:
	var s := ChairSheet.new()
	var b := s.put(1, Vector2(0.2, 8.0), 0.0, 1.7)
	var a := s.push(0, 0.0, 0.0, 0.6, 0.0)
	while s.hits.is_empty() and s.moving():
		var before := a.v * a.mass
		s.step()
		if not s.hits.is_empty():
			var after := a.v * a.mass + b.v * b.mass
			assert_almost_eq(after, before, Vector2.ONE * 0.02)
	assert_gt(b.v.length(), 0.1)


func test_stuehle_stecken_nie_ineinander_und_bleiben_auf_der_bahn() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for game in 12:
		var s := ChairSheet.new()
		for k in 8:
			s.push(k % 2, rng.randf_range(-0.9, 0.9), rng.randf_range(-0.12, 0.12), rng.randf_range(0.4, 0.9), rng.randf_range(-1, 1), k > 5)
			assert_true(s.settle(rng.randf()))
			for i in s.chairs.size():
				var c := s.chairs[i]
				if not c.on():
					continue
				assert_lt(absf(c.p.x), ChairSheet.HALF - ChairSheet.R + 0.02)
				for j in range(i + 1, s.chairs.size()):
					if s.chairs[j].on():
						assert_gt(c.p.distance_to(s.chairs[j].p), ChairSheet.R * 2.0 - 0.03)


func test_punkte_je_ring() -> void:
	assert_eq(ChairSheet.points_at(ChairSheet.HOUSE), 5)
	assert_eq(ChairSheet.points_at(ChairSheet.HOUSE + Vector2(0.6, 0)), 3)
	assert_eq(ChairSheet.points_at(ChairSheet.HOUSE + Vector2(0, -1.2)), 1)
	assert_eq(ChairSheet.points_at(ChairSheet.HOUSE + Vector2(1.4, 0)), 0)
	var s := ChairSheet.new()
	s.put(0, ChairSheet.HOUSE)
	s.put(0, ChairSheet.HOUSE + Vector2(0.7, 0))
	s.put(1, ChairSheet.HOUSE + Vector2(-0.7, 0.8))
	s.put(ChairSheet.LEGACY, ChairSheet.HOUSE + Vector2(-0.7, 0))
	assert_eq([s.points(0), s.points(1)], [8, 1])


func test_gleiche_zahlen_gleiches_ende() -> void:
	var a := ChairSheet.new()
	a.put(1, Vector2(0.1, 12.6))
	a.put(0, Vector2(-0.4, 13.2))
	var b := a.copy()
	for s: ChairSheet in [a, b]:
		s.push(0, 0.2, -0.01, 0.8, -0.7, true)
	a.settle(0.7)
	# in krummen Häppchen, wie Bilder kommen
	var rest := [0.013, 0.021, 0.0071]
	var n := 0
	while b.moving() and n < 5000:
		b.advance(rest[n % 3], func(_i: int) -> float: return 0.7)
		n += 1
	assert_eq(a.distance_to(b.to_dict()), 0.0)
	assert_eq(a.steps, b.steps)


func test_kaputter_stand_wird_abgelehnt() -> void:
	var s := ChairSheet.new()
	for bad: Variant in [null, {}, {"chairs": 3}, {"chairs": [[1, 2]]}]:
		assert_false(s.apply_dict(bad))
