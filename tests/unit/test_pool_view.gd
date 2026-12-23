extends GutTest
## Billardtisch: Modell und Maße passen zur Rechnung, der Laufweg bleibt frei, der Queue zeigt auf
## die Weiße und passt über Bande und Kugeln.


func test_modell_ist_vollstaendig_und_passt_zur_rechnung() -> void:
	var parts: Array[StringName] = [&"pool_tisch", &"pool_queue", &"pool_lampe", &"pool_kette"]
	for kind in PoolTable.GAMES:
		for i: int in PoolTable.BALLS[kind]:
			parts.append(PoolView.ball_model(kind, i))
	for id in parts:
		assert_true(ModelShelf.has(PoolView.FILE, id), "Modell %s" % id)
	var table: MeshInstance3D = autofree(ModelShelf.take(PoolView.FILE, &"pool_tisch"))
	var box := table.get_aabb()
	assert_almost_eq(box.position.y, 0.0, 0.01, "steht auf dem Boden")
	assert_lte(box.end.x, PoolView.OUT.x + 0.02)
	assert_lte(box.end.z, PoolView.OUT.y + 0.02)
	assert_between(box.end.y, PoolView.RAIL, PoolView.RAIL + 0.035, "Bande, darauf nur die Kreide")
	var ball: MeshInstance3D = autofree(ModelShelf.take(PoolView.FILE, &"pool_kugel_0"))
	assert_almost_eq(ball.get_aabb().size.x, PoolTable.R * 2.0, 0.002, "Kugeln so groß wie gerechnet")
	var cue: MeshInstance3D = autofree(ModelShelf.take(PoolView.FILE, &"pool_queue"))
	assert_almost_eq(cue.get_aabb().end.z, PoolView.CUE, 0.02)
	assert_almost_eq(cue.get_aabb().position.z, 0.0, 0.01, "Spitze im Ursprung")


func test_kugeln_in_der_rinne_passen() -> void:
	var last := PoolView.TRAY.x + (PoolView.TRAY_SLOTS - 1) * PoolView.TRAY_GAP + PoolTable.R
	assert_lt(last, 0.67, "bis zum Holz am rechten Ende")
	for kind in PoolTable.GAMES:
		assert_lte(int(PoolTable.BALLS[kind]) - 1, PoolView.TRAY_SLOTS, "alle Kugeln passen in die Rinne")


func test_jede_kugel_sieht_in_der_anzeige_anders_aus() -> void:
	for kind: StringName in [PoolTable.EIGHT, PoolTable.NINE]:
		var seen := {}
		for i in range(1, int(PoolTable.BALLS[kind])):
			seen[PoolPanel.look(kind, i)] = true
		assert_eq(seen.size(), int(PoolTable.BALLS[kind]) - 1, kind)


func test_laufweg_passt_in_den_platz_der_bar() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for k in 400:
		var ball := Vector2(rng.randf_range(-0.96, 0.96), rng.randf_range(-0.46, 0.46))
		var p := PoolView.stand(ball, rng.randf() * TAU)
		assert_lte(absf(p.x), 2.5 - Blob.RADIUS)
		assert_lte(absf(p.y), 2.0 - Blob.RADIUS)
		var gap := (p.abs() - PoolView.OUT).max(Vector2.ZERO).length()
		if gap < Blob.RADIUS:
			fail_test("steht im Tisch: %s" % p)
			return
	pass_test("frei")


func test_laufen_um_den_tisch_schneidet_ihn_nicht() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	var half := PoolView.OUT + Vector2.ONE * PoolView.RING
	for k in 60:
		var at := PoolView.round_corner((Vector2.from_angle(rng.randf() * TAU) * 4.0).clamp(-half, half))
		var to := PoolView.round_corner((Vector2.from_angle(rng.randf() * TAU) * 4.0).clamp(-half, half))
		var steps := 0
		while at.distance_to(to) > 0.05 and steps < 400:
			at = at.move_toward(PoolView.walk(at, to), 0.03)
			steps += 1
			if (at.abs() - PoolView.OUT).max(Vector2.ZERO).length() < Blob.RADIUS - 0.08:
				fail_test("läuft durch den Tisch bei %s" % at)
				return
		assert_lt(steps, 400, "kommt an")


func test_queue_zeigt_auf_die_weisse_und_ueber_die_bande() -> void:
	var table := PoolTable.new()
	table.rack()
	for spot: Vector2 in [Vector2(-0.5, 0.0), Vector2(-0.96, 0.0), Vector2(0.4, 0.46), Vector2(-0.9, -0.42)]:
		table.pos[PoolTable.WHITE] = spot
		for k in 24:
			var a := k * TAU / 24.0
			var rise := PoolView.rise_for(table, a)
			var cue := PoolView.cue_at(spot, a, 0.0, rise)
			var ball := PoolView.on_cloth(spot)
			var to := (ball - cue.origin).normalized()
			assert_almost_eq(to.dot(-cue.basis.z.normalized()), 1.0, 0.0001, "Spitze zeigt auf die Mitte")
			# Wo der Queue die Bande kreuzt, liegt er darüber
			var back := cue.basis.z.normalized()
			for s in range(1, 60):
				var p := cue.origin + back * (s * PoolView.CUE / 60.0)
				var flat := Vector2(p.x, p.z).abs()
				if (flat.x > PoolTable.HALF.x or flat.y > PoolTable.HALF.y) and flat.x < PoolView.OUT.x and flat.y < PoolView.OUT.y:
					assert_gt(p.y, PoolView.RAIL - 0.002, "Queue steckt in der Bande (%s, %.0f°)" % [spot, rad_to_deg(a)])


func test_griff_um_den_queue() -> void:
	var size := BlobVisual.SIZE * HandShape.get_shape().scale
	var grip := PoolArms.solve(HandShape.get_shape(), size)
	assert_not_null(grip)
	assert_true(grip.item.is_finite())
	assert_almost_eq(absf(grip.item.basis.determinant()), 1.0, 0.05, "Griff verzerrt nicht")


func test_klaenge_sind_aufnahmen_in_der_lautstaerke_der_alten() -> void:
	var many := {"pool_click": 4, "pool_crack": 3, "pool_cue": 3, "pool_rail": 3, "pool_drop": 2, "pool_chalk": 1}
	for sound: String in many:
		var takes: Array = Sfx._variants.get(sound, [Sfx.streams.get(sound)])
		assert_eq(takes.size(), many[sound], sound)
		assert_eq(Sfx._gain[sound], Sfx.GAIN_WAV, sound)
		for take: AudioStream in takes:
			assert_true(take is AudioStreamOggVorbis, sound)
			assert_between(take.get_length(), 0.1, 1.3, sound)
