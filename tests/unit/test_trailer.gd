extends GutTest
## Fahren mit Turbinen-Anhänger: spürbar schwerer, bei Tempo ruhig, bremst mit, kommt jeden Berg hoch
## und lässt sich rückwärts um die Ecke schieben. Messwerte liefert tools/tow_bench.gd.

var b: TowBench


var _hz := 0
var _steps := 0


func before_all() -> void:
	_hz = Engine.physics_ticks_per_second
	_steps = Engine.max_physics_steps_per_frame


func after_each() -> void:
	Engine.physics_ticks_per_second = _hz
	Engine.max_physics_steps_per_frame = _steps
	Engine.time_scale = 1.0


func before_each() -> void:
	Van.ensure_input_actions()
	DriveBench.hurry(10)
	b = TowBench.new()
	add_child_autofree(b)
	b.ground()


func _steady(r: Dictionary, what: String, fold := 60.0) -> void:
	assert_lt(r.gap, 0.05, "%s: Haken bleibt zu" % what)
	assert_eq(r.lift, 0, "%s: alle Räder am Boden" % what)
	assert_gt(r.up, 0.97, "%s: bleibt aufrecht" % what)
	assert_lt(r.fold, fold, "%s: Knick" % what)


func test_stands_still_without_trembling() -> void:
	var r: Dictionary = await b.still(4.0)
	assert_lt(r.mm, 4.0)
	assert_lt(r.deg, 0.15)


func test_pulls_away_heavier_but_strong_enough() -> void:
	var r: Dictionary = await b.pull_away(false, 9.0)
	assert_between(r.t50, 4.6, 8.0, "0 auf 50 merklich träger als die 3,7 s ohne Anhänger")
	_steady(r, "Anfahren", 3.0)


func test_brakes_with_the_van() -> void:
	var r: Dictionary = await b.tow_stop(50.0)
	assert_between(r.dist, 11.5, 18.0, "etwas länger als allein, der Anhänger bremst mit")
	_steady(r, "Bremsen", 3.0)


func test_a_jerk_at_speed_dies_down() -> void:
	for kmh: float in [50.0, 80.0, 110.0]:
		var r: Dictionary = await b.sway(kmh)
		_steady(r, "Schlenker bei %d" % kmh, 16.0)
		assert_lt(r.rest, 1.5, "nach vier Sekunden läuft er wieder gerade (%d km/h)" % kmh)


func test_tight_turns() -> void:
	for kmh: float in [15.0, 40.0]:
		var r: Dictionary = await b.tow_lock(kmh)
		_steady(r, "Volleinschlag bei %d" % kmh)
		assert_lt(r.radius, 18.0)


func test_backing_straight_is_forgiving_and_slow() -> void:
	var r: Dictionary = await b.back_straight(5.0)
	_steady(r, "Rückwärts", 6.0)
	assert_gt(r.way, 6.0)
	assert_lt(r.pace, 4.0, "mit Anhänger schiebt man langsam")


func test_backs_around_a_corner_both_ways() -> void:
	for degrees: float in [90.0, -90.0]:
		var r: Dictionary = await b.back_corner(degrees)
		assert_lt(r.time, 20.0, "Ecke %d°" % degrees)
		_steady(r, "Ecke", 70.0)


func test_jackknife_stays_calm() -> void:
	var r: Dictionary = await b.jackknife(7.0)
	_steady(r, "Eingeklappt", 100.0)
	assert_lt(r.spin, 2.5, "nichts schleudert herum")


func test_climbs_and_holds_the_steepest_road() -> void:
	var r: Dictionary = await b.tow_hill(0.16, 7.0)
	assert_lt(r.idle_roll, 0.15, "rollt am Hang nicht zurück")
	assert_gt(r.way, 25.0)
	assert_lt(r.gap, 0.05)


func test_no_jump_over_a_crest() -> void:
	_steady(await b.tow_crest(50.0), "Kuppe", 8.0)


func test_moving_the_van_brings_the_trailer() -> void:
	await b.hitched()
	b.van.place(Transform3D(Basis(Vector3.UP, 1.2), Vector3(60, 0.1, 30)))
	await b.hold(0.5)
	assert_lt(b.trailer.gap(b.van), 0.05)
	assert_lt(absf(b.fold()), 40.0)
	assert_gt(b.trailer.global_basis.y.y, 0.97)


## Zurückstellen (van_rescue.gd): Der Platz muss auch für den Anhänger reichen, und er kommt mit.
func test_rescue_needs_room_for_the_trailer_too() -> void:
	await b.hitched()
	var spot := Transform3D(Basis(), Vector3(80, 0.05, 0))
	assert_true(b.trailer.fits_behind(spot), "freier Platz")
	var wall := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	(col.shape as BoxShape3D).size = Vector3(4, 3, 1)
	wall.add_child(col)
	b.add_child(wall)
	wall.global_position = Vector3(80, 1.5, 7.0)            # hinter dem Van, wo der Anhänger stünde
	await b.hold(0.2)
	assert_false(b.trailer.fits_behind(spot), "der Van passt, der Anhänger nicht")
	var net := ValleyLayout.new().roads
	b.van.place(Transform3D(Basis(Vector3.BACK, PI), Vector3(net.roads[0].line[0].x + 6.0, 3.0, net.roads[0].line[0].y)))
	var at := b.van.rescue_spot(net, b.van.global_transform, [] as Array[RID])
	b.van.place(at)
	await b.hold(0.1)                                      # rückt im nächsten Physikschritt nach
	assert_lt(b.trailer.global_position.distance_to(at * (Trailer.BALL - Trailer.HITCH)), 0.6, "steht gleich wieder dahinter")
	assert_lt(b.trailer.gap(b.van), 0.05, "am Haken")
	assert_gt(b.trailer.global_basis.y.y, 0.97, "und nicht auf dem Kopf")


func test_hitch_and_leave_standing() -> void:
	await b.hitched()
	var power := b.van.gearbox.peak_torque
	b.trailer.unhitch()
	assert_true(b.trailer.freeze, "abgekuppelt steht er fest")
	assert_lt(b.van.gearbox.peak_torque, power)
	var at := b.trailer.global_position
	assert_true(b.trailer.can_hitch(b.van), "der Van steht noch davor")
	await b.run(2.5, func(_t: float) -> Dictionary: return {"throttle": 1.0})
	assert_lt(b.trailer.global_position.distance_to(at), 0.01)
	assert_false(b.trailer.can_hitch(b.van), "jetzt ist er zu weit weg")


func test_guest_shows_the_reported_angle() -> void:
	await b.hitched()
	b.van.set_simulating(false)
	b.trailer.follow(Quaternion(Vector3.UP, 0.4))
	await b.hold(1.0)
	assert_almost_eq(Trailer._yaw_of(b.trailer.bearing()), 0.4, 0.03)
	assert_lt(b.trailer.gap(b.van), 0.02, "am Haken klafft auch beim Mitspieler nichts")
