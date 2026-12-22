extends GutTest
## Dartscheibe: Punkt → Feld, Zielpunkte und die Empfehlung, wohin man wirft.


func test_mitte_ringe_und_rand() -> void:
	assert_eq(DartBoard.points(Vector2.ZERO), 50)
	assert_eq(DartBoard.points(Vector2(0.02, 0.0)), 25)
	assert_eq(DartBoard.points(Vector2(0, 0.08)), 20)
	assert_eq(DartBoard.points(Vector2(0, 0.145)), 60)
	assert_eq(DartBoard.points(Vector2(0, 0.225)), 40)
	assert_eq(DartBoard.points(Vector2(0, 0.25)), 0, "Rand mit den Zahlen zählt nicht")
	assert_eq(DartBoard.points(Vector2(0, -0.08)), 3)
	assert_eq(DartBoard.points(Vector2(0.08, 0)), 6, "rechts liegt die 6")
	assert_eq(DartBoard.points(Vector2(-0.08, 0)), 11)


func test_jedes_feld_wird_an_seiner_mitte_getroffen() -> void:
	for n in DartBoard.NUMBERS:
		for ring: int in [DartBoard.Ring.SINGLE, DartBoard.Ring.DOUBLE, DartBoard.Ring.TRIPLE]:
			var f := DartBoard.field(DartBoard.spot(n, ring))
			assert_eq([f.number, f.ring], [n, ring], "%d Ring %d" % [n, ring])
	assert_eq(DartBoard.points(DartBoard.spot(25, DartBoard.Ring.BULL)), 50)
	assert_eq(DartBoard.points(DartBoard.spot(25, DartBoard.Ring.OUTER_BULL)), 25)
	assert_eq(DartBoard.points(DartBoard.spot(0, DartBoard.Ring.MISS)), 0)


func test_grenzen_zwischen_den_zahlen() -> void:
	# Genau zwischen 20 und 1 liegt die Naht bei 9 Grad
	var r := 0.18
	assert_eq(DartBoard.number_at(Vector2.from_angle(PI * 0.5 - deg_to_rad(8.9)) * r), 20)
	assert_eq(DartBoard.number_at(Vector2.from_angle(PI * 0.5 - deg_to_rad(9.1)) * r), 1)
	assert_eq(DartBoard.number_at(Vector2.from_angle(PI * 0.5 + deg_to_rad(9.1)) * r), 5)


func test_kurznamen() -> void:
	var names: Array[String] = []
	for at: Vector2 in [Vector2.ZERO, Vector2(0.02, 0), DartBoard.spot(20, DartBoard.Ring.TRIPLE), DartBoard.spot(8, DartBoard.Ring.DOUBLE), DartBoard.spot(19), Vector2(0.5, 0)]:
		names.append(DartBoard.short(DartBoard.field(at)))
	assert_eq(names, ["BULL", "25", "T20", "D8", "19", "–"] as Array[String])


func test_empfehlung_bringt_nie_ueber_null() -> void:
	for left in range(1, 302):
		var p := DartBoard.points(DartBoard.advice(left))
		assert_between(p, 1, left, "Rest %d" % left)
	for left: int in [1, 20, 32, 40, 45, 50, 60]:
		assert_eq(DartBoard.points(DartBoard.advice(left)), left, "Rest %d geht mit einem Pfeil" % left)
