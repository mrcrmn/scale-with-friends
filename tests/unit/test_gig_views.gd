extends GutTest
## Texte der App „Gigs“, Ziel auf der Tour, Satz an der Haustür und der Weg des Bewohners dorthin.

var sim: GameSim


func before_each() -> void:
	sim = GameSim.new()
	sim.clock.hours = 13.0


func _start() -> PizzaRun:
	var homes := []
	for i in 3:
		homes.append({"lot": "house_%d" % i, "number": 10 + i, "name": "Fern %d" % i, "pos": Vector2(i * 20, 0)})
	assert_true(sim.gigs.begin(GigBoard.PIZZA, homes, sim.clock.day, 13.0, sim.time_h, "Marta"))
	return sim.gigs.run


func test_app_ohne_tour() -> void:
	var d := GigViews.phone(sim)
	assert_eq(d.jobs.size(), 1)
	assert_true(d.jobs[0].open)
	assert_eq(d.jobs[0].left_text, "4 of 4 tours left today")
	assert_true(d.run.is_empty())
	assert_eq(GigViews.tile(sim), "4 tours left")


func test_app_auf_der_tour() -> void:
	var run := _start()
	run.hand_out(7, sim.time_h)
	run.deliver(0, sim.gigs.find(GigBoard.PIZZA), sim.time_h)
	run.spoil(7, 0.4)
	var d := GigViews.phone(sim)
	assert_eq(d.run.orders.map(func(o: Dictionary) -> StringName: return o.tone), [&"good", &"warn", &"warn"])
	assert_string_contains(d.run.orders[0].body, "Delivered")
	assert_string_contains(d.run.orders[1].body, "topping a bit off")
	assert_almost_eq(float(d.run.orders[1].neat), 0.6, 0.01)
	assert_false(d.jobs[0].open, "nur eine Tour auf einmal")
	assert_eq(GigViews.tile(sim), "1 of 3 done")


func test_ziel_ist_die_naechste_haustuer() -> void:
	var run := _start()
	run.hand_out(7, sim.time_h)
	var g := GigViews.goal(run, sim.time_h, Vector3(1, 2, 3))
	assert_eq(g.target, &"pizza")
	assert_eq(g.point, Vector3(1, 2, 3))
	assert_eq(g.head, "Gig · 1 of 3")
	assert_string_contains(g.title, "No. 10")
	assert_almost_eq(float(g.progress), 1.0, 0.01, "frisch aus dem Ofen")


func test_einzelner_satz_endet_nach_einem_druck() -> void:
	var data := DialogData.new()
	var talk := Conversation.single(data, 0, "Mind the ivy.")
	assert_eq(talk.beats.size(), 1)
	assert_string_contains(TalkSync.line_of(talk.beats[0]), "Mind the ivy.")


func test_bewohner_kommt_heraus_und_geht_wieder_hinein() -> void:
	var door := Transform3D(Basis(Vector3.UP, 0.5), Vector3(3, 0, 2))
	assert_false(TownLife.door_pose(door, {"t": 0.1, "back": 0.0}).out, "erst nach dem Klingeln")
	var there := TownLife.door_pose(door, {"t": 10.0, "back": 0.0})
	assert_almost_eq((door.affine_inverse() * (there.at as Vector3)).z, TownLife.AT_DOOR, 0.01, "steht vor der Tür")
	assert_eq(there.walk, 0.0)
	assert_eq(there.door, 1.0, "Tür offen")
	var gone := TownLife.door_pose(door, {"t": 12.0, "back": TownLife.STEP_OUT})
	assert_lt((door.affine_inverse() * (gone.at as Vector3)).z, 0.0, "wieder drinnen")
	assert_eq(gone.door, 0.0, "Tür zu")
