extends GutTest


func test_leer_und_host_simuliert() -> void:
	var s := SeatModel.new(2)
	assert_true(s.is_empty())
	assert_eq(s.authority(), 1)
	assert_eq(s.driver(), 0)


func test_fahrer_wird_autoritaet() -> void:
	var s := SeatModel.new(2)
	assert_true(s.sit(7, 0))
	assert_eq(s.driver(), 7)
	assert_eq(s.authority(), 7)
	assert_eq(s.seat_of(7), 0)


func test_besetzter_platz_bleibt_besetzt() -> void:
	var s := SeatModel.new(2)
	s.sit(7, 0)
	assert_false(s.sit(9, 0))
	assert_eq(s.pick(0), 1, "freier Beifahrersitz statt Fahrersitz")
	assert_true(s.sit(9, s.pick(0)))
	assert_eq(s.pick(0), -1, "voll")


func test_platz_wechseln_und_aussteigen() -> void:
	var s := SeatModel.new(2)
	s.sit(7, 1)
	assert_true(s.sit(7, 0))
	assert_eq(s.seat_of(7), 0)
	assert_true(s.is_free(1))
	assert_eq(s.leave(7), 0)
	assert_eq(s.leave(7), -1)
	assert_eq(s.authority(), 1)


func test_stand_vom_host_uebernehmen() -> void:
	var s := SeatModel.new(2)
	watch_signals(s)
	assert_true(s.set_all(PackedInt32Array([0, 5])))
	assert_false(s.set_all(PackedInt32Array([0, 5])), "gleicher Stand ändert nichts")
	assert_signal_emit_count(s, "changed", 1)
	assert_eq(s.seat_of(5), 1)
	assert_eq(s.seat_of(0), -1, "0 ist kein Spieler")
