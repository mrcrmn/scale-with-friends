extends GutTest
## Stick-Kurve, Trigger-Schwellen und Wiederholung.


func test_totzone_schluckt_den_drift() -> void:
	assert_eq(PadLook.shape(Vector2(0.08, -0.08)), Vector2.ZERO)
	assert_eq(PadLook.new().turn(Vector2(0.1, 0.0), 0.016), Vector2.ZERO)


func test_voller_ausschlag_auch_wenn_der_stick_nicht_ganz_1_erreicht() -> void:
	assert_almost_eq(PadLook.shape(Vector2(0.97, 0.0)).x, 1.0, 0.001)
	assert_almost_eq(PadLook.shape(Vector2(0.8, 0.8)).length(), 1.0, 0.001, "Ecken nicht schneller")


func test_kein_sprung_am_rand_der_totzone_und_fein_in_der_mitte() -> void:
	assert_lt(PadLook.shape(Vector2(PadLook.INNER + 0.02, 0.0)).x, 0.01)
	assert_lt(PadLook.shape(Vector2(0.5, 0.0)).x, 0.3)
	var last := 0.0
	for i in 100:
		var now := PadLook.shape(Vector2(i / 100.0, 0.0)).x
		assert_gte(now, last)
		last = now


func test_richtung_bleibt() -> void:
	var v := Vector2(0.3, -0.5)
	assert_almost_eq(PadLook.shape(v).angle(), v.angle(), 0.0001)


func test_bildrate_macht_keinen_unterschied() -> void:
	var sums := []
	for hz: float in [30.0, 60.0, 144.0]:
		var look := PadLook.new()
		var sum := 0.0
		for i in int(hz * 2.0):
			sum += look.turn(Vector2(1.0, 0.0), 1.0 / hz).x
		sums.append(sum)
	assert_almost_eq(sums[0], sums[2], sums[2] * 0.02)
	assert_almost_eq(sums[1], sums[2], sums[2] * 0.02)


func test_am_anschlag_wird_es_schneller_und_beim_loslassen_wieder_ruhig() -> void:
	var look := PadLook.new()
	var first := look.turn(Vector2(1, 0), 0.016).x
	for i in 60:
		look.turn(Vector2(1, 0), 0.016)
	assert_gt(look.turn(Vector2(1, 0), 0.016).x, first * 1.5)
	for i in 20:
		look.turn(Vector2.ZERO, 0.016)
	assert_almost_eq(look.turn(Vector2(1, 0), 0.016).x, first, first * 0.05)


func test_regler_macht_langsamer_und_schneller() -> void:
	var slow := PadLook.new().turn(Vector2(1, 0), 0.01, 0.0).x
	var mid := PadLook.new().turn(Vector2(1, 0), 0.01, 0.5).x
	var fast := PadLook.new().turn(Vector2(1, 0), 0.01, 1.0).x
	assert_almost_eq(mid / slow, PadLook.RANGE, 0.01)
	assert_almost_eq(fast / mid, PadLook.RANGE, 0.01)


func test_trigger_prellt_nicht() -> void:
	var l := PadLatch.new()
	var flips := 0
	for v: float in [0.1, 0.3, 0.45, 0.38, 0.42, 0.3, 0.9, 1.0, 0.5, 0.2, 0.3, 0.0]:
		flips += int(l.feed(v))
	assert_eq(flips, 2, "einmal drücken, einmal loslassen")
	assert_false(l.down)


func test_wiederholung() -> void:
	var r := PadRepeat.new()
	assert_eq(r.step(Vector2i.RIGHT, 0.016), Vector2i.RIGHT, "sofort")
	var steps := 0
	for i in 60:
		steps += int(r.step(Vector2i.RIGHT, 1.0 / 60.0) != Vector2i.ZERO)
	assert_between(steps, 5, 7, "nach der Pause zügig weiter")
	assert_eq(r.step(Vector2i.ZERO, 0.016), Vector2i.ZERO)
	assert_eq(r.step(Vector2i.DOWN, 0.016), Vector2i.DOWN)


func test_stick_als_richtung() -> void:
	assert_eq(PadRepeat.of_stick(Vector2(0.4, 0.2)), Vector2i.ZERO)
	assert_eq(PadRepeat.of_stick(Vector2(0.4, -0.9)), Vector2i.UP)
