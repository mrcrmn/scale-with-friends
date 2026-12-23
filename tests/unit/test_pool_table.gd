extends GutTest
## Rechnung des Billardtischs: überall gleich, nichts steckt ineinander, nichts springt durch Banden.

func _shot(angle: float, power: float) -> PoolTable:
	var t := PoolTable.new()
	t.strike(angle, power)
	return t


func test_aufbau() -> void:
	var t := PoolTable.new()
	assert_true(t.at_rest())
	assert_eq(t.pos[PoolTable.WHITE], PoolTable.START)
	assert_eq(t.pos[t.last()], PoolTable.RACK)
	for kind in PoolTable.GAMES:
		t.rack(kind)
		assert_eq(t.pos.size(), PoolTable.BALLS[kind])
		assert_eq(t.pos[PoolTable.WHITE], PoolTable.START)
		assert_true(t.at_rest())
		for i in t.count:
			assert_lt(t.pos[i].x, PoolTable.HALF.x - PoolTable.R)
			assert_lt(absf(t.pos[i].y), PoolTable.HALF.y - PoolTable.R)
			for j in i:
				assert_gt(t.pos[i].distance_to(t.pos[j]), PoolTable.R * 2.0, "%s: %d und %d liegen frei" % [kind, i, j])


func test_dreieck_und_raute() -> void:
	var t := PoolTable.new()
	t.rack(PoolTable.EIGHT)
	assert_lt(t.pos[1].distance_to(PoolTable.RACK), 0.0011, "Spitze auf dem Fußpunkt")
	assert_almost_eq(t.pos[8].y, 0.0, 0.0011, "die 8 liegt in der Mitte")
	var corners := range(1, 16).filter(func(i: int) -> bool: return absf(t.pos[i].y) > PoolTable.R * 3.9)
	assert_eq(corners.size(), 2)
	assert_true((corners[0] < 8) != (corners[1] < 8), "hinten außen eine Volle und eine Halbe: %s" % [corners])
	t.rack(PoolTable.NINE)
	assert_lt(t.pos[1].distance_to(PoolTable.RACK), 0.0011, "die 1 liegt vorn")
	var mid := Vector2.ZERO
	for i in range(1, 10):
		mid += t.pos[i] / 9.0
	assert_lt(t.pos[9].distance_to(mid), 0.002, "die 9 liegt in der Mitte")


func test_anstoss_verteilt_die_kugeln() -> void:
	for kind: StringName in [PoolTable.EIGHT, PoolTable.NINE]:
		var t := PoolTable.new()
		t.rack(kind)
		var racked := t.pos.duplicate()
		var share := 0.0
		for k in 11:
			t.rack()
			t.strike((k - 5) * 0.01, 0.95, true)
			assert_true(t.settle())
			for i in range(1, t.count):
				if t.down[i] == 1 or t.pos[i].distance_to(racked[i]) > PoolTable.R * 2.0:
					share += 1.0 / (t.count - 1) / 11.0
		assert_gt(share, 0.65, "%s: so viele Kugeln verteilen sich" % kind)


func test_zurueck_auf_den_fusspunkt() -> void:
	var t := PoolTable.new()
	t.rack(PoolTable.NINE)
	t.down[9] = 1
	t.respot(9)
	assert_eq(t.down[9], 0)
	assert_true(t.is_free(t.pos[9], 9), "neben den anderen: %s" % t.pos[9])
	for i in range(1, 9):
		t.down[i] = 1
	t.down[9] = 1
	t.respot(9)
	assert_eq(t.pos[9], PoolTable.RACK)


func test_stand_traegt_die_spielart() -> void:
	var a := PoolTable.new()
	a.rack(PoolTable.EIGHT)
	a.solids = 1
	var b := PoolTable.new()
	assert_true(b.apply_dict(a.to_dict()))
	assert_eq([b.game, b.count, b.solids], [PoolTable.EIGHT, 16, 1])
	assert_eq(a.distance_to(b.to_dict()), 0.0)
	assert_eq(a.copy().to_dict(), a.to_dict())
	assert_eq(PoolTable.new().distance_to(a.to_dict()), INF, "andere Spielart")
	# Passt die Zahl der Kugeln nicht zur Spielart, bleibt alles beim Alten
	var bad := a.to_dict()
	bad.game = PoolTable.NINE
	assert_false(b.apply_dict(bad))
	bad.game = &"snooker"
	assert_false(b.apply_dict(bad))
	bad.game = 3
	assert_false(b.apply_dict(bad))
	assert_eq(b.to_dict(), a.to_dict())


func test_gleicher_stoss_gleicher_endstand() -> void:
	var a := _shot(0.03, 0.9)
	var b := _shot(0.03, 0.9)
	assert_true(a.settle())
	# b läuft in krummen Bildzeiten wie im Spiel
	var n := 0
	while not b.at_rest() and n < 5000:
		b.advance(0.004 + 0.021 * fmod(n * 0.37, 1.0))
		n += 1
	assert_eq(a.pos, b.pos)
	assert_eq(a.down, b.down)
	assert_eq(a.fallen, b.fallen)
	assert_eq(a.distance_to(b.to_dict()), 0.0)


func test_nachgerechnet_ab_mitten_im_stoss() -> void:
	var a := _shot(-0.04, 0.8)
	var start := PoolTable.new().to_dict()
	for i in 200:
		a.step()
	var b := PoolTable.new()
	b.apply_dict(start)
	b.strike(-0.04, 0.8)
	for i in a.steps:
		b.step()
	assert_eq(a.pos, b.pos)
	assert_eq(a.vel, b.vel)


func test_energie_nimmt_nur_ab() -> void:
	for power: float in [0.1, 0.5, 1.0]:
		var t := _shot(0.05, power)
		var before := t.energy()
		var grew := 0
		while not t.at_rest():
			t.step()
			var now := t.energy()
			if now > before + 1e-5:
				grew += 1
			before = now
		assert_eq(grew, 0, "Stärke %.1f" % power)


## Viele Stöße hintereinander: keine Überlappung, niemand außerhalb, alles kommt zur Ruhe.
func test_nichts_steckt_ineinander_oder_verlaesst_den_tisch() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var worst := INF
	var far := Vector2.ZERO
	var longest := 0
	var gone := 0
	for game in 18:
		var t := PoolTable.new()
		t.rack(PoolTable.GAMES[game % 3])
		for n in 6:
			t.strike(rng.randf_range(-PI, PI) if n > 0 else 0.0, rng.randf(), n == 0)
			while not t.at_rest():
				t.step()
				for i in t.count:
					if t.down[i] == 1:
						continue
					far = far.max(t.pos[i].abs())
					for j in i:
						if t.down[j] == 0:
							worst = minf(worst, t.pos[i].distance_to(t.pos[j]))
			longest = maxi(longest, t.steps)
			gone += t.fallen.size()
			if t.down[PoolTable.WHITE] == 1:
				t.place_white()
	assert_gt(worst, PoolTable.R * 2.0 - 0.0005, "kleinster Abstand zweier Kugeln")
	assert_lt(far.x, PoolTable.HALF.x + 0.03)
	assert_lt(far.y, PoolTable.HALF.y + 0.05)
	assert_lt(longest * PoolTable.DT, 12.0, "längster Stoß in Sekunden")
	assert_gt(gone, 5, "es fallen auch Kugeln")
	gut.p("Abstand %.5f, Rand %s, längster Stoß %.1f s, %d Kugeln gefallen" % [worst, far, longest * PoolTable.DT, gone])


func test_kein_tunneln_bei_vollem_tempo() -> void:
	# Weit schneller als erlaubt: trifft trotzdem Kugel und Bande
	var t := PoolTable.new()
	t.strike(0.0, 1.0)
	t.vel[0] = Vector2(160.0, 0.0)
	t.step()
	assert_eq(t.first_hit, 1, "vordere Kugel getroffen, nicht durchflogen")
	var u := PoolTable.new()
	for i in range(1, u.count):
		u.down[i] = 1
	u.strike(0.0, 1.0)
	u.vel[0] = Vector2(3.0, 90.0)
	for i in 200:
		u.step()
		assert_true(u.down[0] == 1 or absf(u.pos[0].y) <= PoolTable.HALF.y, "bleibt auf dem Tisch")


func test_gerader_stoss_versenkt_in_die_ecke() -> void:
	for k in 6:
		var t := PoolTable.new()
		for i in range(2, t.count):
			t.down[i] = 1
		var goal := PoolTable.pockets()[k]
		var way := goal.normalized() if k < 4 else Vector2(0, signf(goal.y))
		t.pos[1] = goal - way * 0.4
		t.pos[0] = goal - way * 0.7
		t.strike(way.angle(), 0.45)
		assert_true(t.settle())
		assert_true(1 in t.fallen, "Tasche %d" % k)
		assert_eq(t.first_hit, 1)


func test_leiser_stoss_bleibt_liegen() -> void:
	var t := _shot(PI, 0.0)
	assert_true(t.settle())
	assert_lt(t.pos[0].distance_to(PoolTable.START), 0.35)
	assert_eq(t.first_hit, -1)


func test_bande_wirft_zurueck() -> void:
	var t := PoolTable.new()
	t.pos[0] = Vector2(-0.5, 0.2)
	t.strike(PI * 0.5, 0.4)
	var rails := 0
	while not t.at_rest():
		t.hits.clear()
		t.step()
		rails += t.hits.filter(func(h: Array) -> bool: return h[0] == PoolTable.Hit.RAIL).size()
	assert_gt(rails, 0)
	assert_lt(t.pos[0].y, 0.4)
	assert_almost_eq(t.pos[0].x, -0.5, 0.0001, "gerade zurück")


func test_ziellinie() -> void:
	var t := PoolTable.new()
	var straight := t.trace(0.0)
	assert_eq(straight.ball, 1)
	assert_almost_eq((straight.at as Vector2).distance_to(t.pos[1]), PoolTable.R * 2.0, 0.0001)
	assert_almost_eq((straight.way as Vector2).angle(), 0.0, 0.001)
	var back := t.trace(PI)
	assert_eq(back.ball, -1)
	assert_almost_eq((back.at as Vector2).x, -PoolTable.HALF.x + PoolTable.R, 0.0001)


func test_weisse_kommt_neben_besetzten_startpunkt() -> void:
	var t := PoolTable.new()
	t.pos[3] = PoolTable.START
	t.down[0] = 1
	t.place_white()
	assert_eq(t.down[0], 0)
	assert_gt(t.pos[0].distance_to(t.pos[3]), PoolTable.R * 2.0)
	assert_lt(t.pos[0].distance_to(PoolTable.START), 0.2)


func test_kaputter_stand_wird_abgelehnt() -> void:
	var t := PoolTable.new()
	var before := t.pos.duplicate()
	assert_false(t.apply_dict({}))
	assert_false(t.apply_dict({"pos": PackedVector2Array([Vector2.ZERO]), "down": PackedByteArray([0])}))
	assert_false(t.apply_dict({"pos": "x", "down": 3}))
	assert_eq(t.pos, before)
