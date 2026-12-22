extends GutTest
## Regeln des Stromkabels: Bremsen, Abrutschen, freie Dose, Stolpern, Zustand.


func test_brake_only_away_from_the_cable_end() -> void:
	var back := Vector3(-CableRules.SLACK, 0, 0)
	assert_almost_eq(CableRules.brake(Vector3(4, 0, 1), back, 80.0), Vector3(0, 0, 1), Vector3.ONE * 0.01)
	assert_eq(CableRules.brake(Vector3(-4, 0, 1), back, 80.0), Vector3(-4, 0, 1), "zurück geht immer")
	assert_eq(CableRules.brake(Vector3(4, 0, 1), back, 2.0), Vector3(4, 0, 1), "loses Kabel bremst nicht")


func test_walking_holds_longer_than_sprinting() -> void:
	assert_gt(_until_slip(4.0), 0.8)
	assert_lt(_until_slip(6.6), 0.3)


func _until_slip(speed: float) -> float:
	var g := CableRules.Grip.new()
	for i in 600:
		if g.pull(CableRules.SLACK, 78.0, speed, 1.0 / 120.0):
			return i / 120.0
	return 99.0


func test_loose_cable_never_slips() -> void:
	var g := CableRules.Grip.new()
	for i in 600:
		assert_false(g.pull(CableRules.SLACK, 5.0, 6.6, 1.0 / 120.0))
		if g.worry > 0.0:
			break


func test_free_socket() -> void:
	assert_eq(CableRules.free_socket([], 2), 2)
	assert_eq(CableRules.free_socket([2], 2), 1)
	assert_eq(CableRules.free_socket([0, 1, 2], 0), 3)
	assert_eq(CableRules.free_socket([0, 1, 2, 3], 0), -1)


func test_trip_needs_speed_and_height() -> void:
	var low := PackedVector3Array([Vector3(-1, 0.01, 0), Vector3(-0.5, 0.01, 0), Vector3(0.1, 0.01, 0), Vector3(0.5, 0.01, 0)])
	var high := PackedVector3Array([Vector3(-1, 0.2, 0), Vector3(-0.5, 0.2, 0), Vector3(0.1, 0.2, 0), Vector3(0.5, 0.2, 0)])
	var run := Vector3(0, 0, -6.5)
	assert_eq(CableRules.trips(low, Vector3.ZERO, run), -1, "liegt flach")
	assert_eq(CableRules.trips(high, Vector3.ZERO, Vector3(0, 0, -4.2)), -1, "Gehen reicht nicht")
	assert_gte(CableRules.trips(high, Vector3.ZERO, run), 0)
	assert_eq(CableRules.trips(high, Vector3(0, 0, 1), run), -1, "noch nicht da")
	assert_eq(CableRules.trips(high, Vector3.ZERO, Vector3(6.5, 0, 0)), -1, "längs daran entlang")
	assert_eq(CableRules.trips(high, Vector3.ZERO, run, 3), -1, "das eigene Ende zählt nicht")


func test_coil_has_the_full_length_and_lies_flat() -> void:
	var p := CableRules.coil(Vector3(0.33, 0.06, 0.4), Vector3(0.7, 0, 0.5), 0.0, CableRules.LENGTH)
	assert_almost_eq(CableRope.length_of(p), CableRules.LENGTH, 0.35)
	for i in range(1, p.size()):
		assert_between(p[i].y, CableRope.RADIUS - 0.001, CableRope.RADIUS * 3.0 + 0.001)


func test_state_has_one_holder() -> void:
	var s := CordState.new()
	assert_true(s.grab(7))
	assert_false(s.grab(8), "schon in anderen Händen")
	assert_false(s.plug(8, 1, 0))
	assert_true(s.plug(7, 1, 2))
	assert_eq(s.circuit, 1)
	assert_true(s.grab(8), "herausziehen")
	assert_eq(s.circuit, -1, "der Strom ist sofort weg")
	assert_false(s.drop(7))
	assert_true(s.drop(8))
	assert_eq(s.mode, CordState.LOOSE)


func test_state_survives_saving() -> void:
	var s := CordState.new()
	s.set_plugged(2, 1)
	var t := CordState.new()
	t.apply(s.saved())
	assert_eq([t.mode, t.circuit, t.socket], [CordState.PLUGGED, 2, 1])
	s.grab(1)
	t.apply(s.saved())
	assert_eq(t.mode, CordState.LOOSE, "nach dem Laden hält ihn niemand")


func test_cable_counts_as_clear_of_the_carrier() -> void:
	var line := PackedVector3Array([Vector3(-1, 0.9, 0), Vector3(0.1, 0.9, 0), Vector3(1, 0.9, 0)])
	assert_true(CableRules.near_body(line, Vector3.ZERO, 0.4, 1.4), "läuft durch den Bauch")
	assert_false(CableRules.near_body(line, Vector3(0, 0, 0.6), 0.4, 1.4), "ein Schritt daneben")
	var flat := PackedVector3Array([Vector3(-1, 0.01, 0), Vector3(0, 0.01, 0), Vector3(1, 0.01, 0)])
	assert_false(CableRules.near_body(flat, Vector3.ZERO, 0.4, 1.4), "unter den Füßen stört es nicht")


func test_packed_points_come_back_to_the_millimetre() -> void:
	var origin := Vector3(-347.95, 0.07, -4.5)
	var way := PackedVector3Array([origin, origin + Vector3(1.234, -0.06, 5.432), origin + Vector3(-6.7, 1.2, 0)])
	var back := CableRules.unpack(CableRules.pack(way, origin), origin, way.size())
	assert_eq(back.size(), way.size())
	for i in way.size():
		assert_lt(back[i].distance_to(way[i]), 0.001)
	assert_eq(CableRules.unpack(CableRules.pack(way, origin), origin, 60).size(), 0, "falsche Anzahl")


func test_plugged_way_uses_up_the_length() -> void:
	var exit := Vector3(2.34, 0.07, -3.08)
	for to: Vector3 in [Vector3(3.05, 0.06, -3.3), Vector3(-2.56, 0.06, 0.5), Vector3(3.16, 0.06, 2.56)]:
		var way := CableRules.run(exit, Vector3(2.6, 0, -2.9), 0.0, CableRules.LENGTH, to, Vector3.BACK)
		assert_almost_eq(CableRope.length_of(way), CableRules.LENGTH, 0.45, "nach %s" % to)
		assert_lt(way[-1].distance_to(to), 0.001)
