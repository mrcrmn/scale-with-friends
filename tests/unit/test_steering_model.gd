extends GutTest
## Lenkung des Vans: Rampe, Anschlag nach Tempo, Gegenlenk-Hilfe, Stick.

const DT := 1.0 / 120.0

var s: SteeringModel


func before_each() -> void:
	s = SteeringModel.new(VanTuning.new())


func _time_to_full(speed: float) -> float:
	s.input = 0.0
	var t := 0.0
	while s.input < 1.0 and t < 3.0:
		s.step(DT, 1.0, speed)
		t += DT
	return t


func test_rampe_ist_bei_tempo_ruhiger() -> void:
	var slow := _time_to_full(3.0)
	var fast := _time_to_full(30.0)
	assert_lt(slow, 0.35)
	assert_gt(fast, slow * 1.3)
	assert_lt(fast, 0.9, "aber nie zäh")


func test_loslassen_und_gegenlenken_gehen_schneller_als_einlenken() -> void:
	s.input = 1.0
	s.step(DT, 0.0, 25.0)
	var back := 1.0 - s.input
	s.input = 0.0
	s.step(DT, 1.0, 25.0)
	assert_gt(back, s.input)
	s.input = 1.0
	s.step(DT, -1.0, 25.0)
	assert_almost_eq(1.0 - s.input, back, 0.001, "Richtungswechsel so schnell wie loslassen")


func test_anschlag_wird_mit_dem_tempo_kleiner() -> void:
	var last := INF
	for kmh: float in [5.0, 30.0, 60.0, 90.0, 130.0]:
		var a := s.limit(kmh / 3.6)
		assert_true(a <= last, "%d km/h" % kmh)
		last = a
	assert_almost_eq(s.limit(1.0), s.tune.max_steer, 0.001, "beim Rangieren voller Einschlag")
	assert_gt(s.limit(20.0, 1.0), s.limit(20.0, 0.6), "auf losem Boden weniger")


func test_gegenlenken_hilft_nur_wenn_das_heck_kommt() -> void:
	assert_eq(s.angle(15.0, 0.0), 0.0)
	assert_eq(s.angle(15.0, s.tune.countersteer_from * 0.9), 0.0, "kleine Winkel bleiben dem Fahrer")
	assert_lt(s.angle(15.0, 0.4), 0.0, "rutscht nach rechts: lenkt nach rechts")
	assert_gt(s.angle(15.0, -0.4), 0.0)
	assert_eq(s.angle(1.0, 0.4), 0.0, "im Schritttempo keine Hilfe")
	assert_lt(absf(s.angle(15.0, 0.4, 1.0, 0.0)), absf(s.angle(15.0, 0.4)), "Handbremse: weniger Hilfe")


func test_stick_ist_um_die_mitte_fein() -> void:
	for i in 240:
		s.step(DT, 0.5, 10.0)
	assert_between(s.input, 0.2, 0.45)
	for i in 240:
		s.step(DT, -1.0, 10.0)
	assert_eq(s.input, -1.0)
