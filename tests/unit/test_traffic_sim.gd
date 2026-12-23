extends GutTest
## Verkehr ohne Szene: Abstand, Bremsen, Ausweichen, Vorfahrt, Auftauchen und Netzpaket.

const DT := 1.0 / 30.0
const COMPACT := 0
const BUS := 6
const ROBOTAXI := 10
const GARBAGE := 11
const TOW := 12


func _sim(seed_value := 3) -> TrafficSim:
	return TrafficSim.new(LaneGraph.new(preload("res://tests/unit/test_lane_graph.gd").hill()), seed_value)


func _run(sim: TrafficSim, seconds: float, each := Callable()) -> void:
	for i in int(seconds / DT):
		sim.step(DT)
		if each.is_valid():
			each.call()


## Kleinster Abstand zweier Autos auf derselben Spur (Stoßstange zu Stoßstange).
static func _closest(sim: TrafficSim) -> float:
	var best := INF
	for a in sim.cars:
		for b in sim.cars:
			if a != b and a.lane == b.lane and (b.s > a.s or (b.s == a.s and b.id > a.id)):
				best = minf(best, b.s - b.data.tail() - a.s - a.data.nose())
	return best


func test_follows_with_distance() -> void:
	var sim := _sim()
	var front := sim.add(COMPACT, 1, 0, 60.0, 4.0)
	sim.add(COMPACT, 2, 0, 30.0, 11.0)
	var closest := [INF]
	_run(sim, 6.0, func() -> void:
		front.v = minf(front.v, 4.0)
		closest[0] = minf(closest[0], _closest(sim)))
	assert_gt(closest[0], 1.0, "fährt nicht auf")
	assert_lt(closest[0], 14.0, "holt aber auf")


func test_brakes_honks_and_passes_an_obstacle() -> void:
	var sim := _sim()
	var c := sim.add(COMPACT, 1, 0, 20.0)
	var lane := sim.graph.lanes[0]
	var block := TrafficSim.Obstacle.new(lane.at(70.0), 1.2)
	sim.obstacles = [block]
	_run(sim, 10.5)
	assert_lt(c.v, 0.3, "hält vor dem Hindernis")
	assert_lt(c.s + c.data.nose(), 70.0 - 1.2)
	assert_gt(c.honks, 0, "hupt")
	var side := [0.0]
	_run(sim, 16.0, func() -> void: side[0] = minf(side[0], c.off))
	assert_true(c.lane != 0 or c.s > 80.0, "fährt irgendwann vorbei")
	assert_lt(side[0], -1.5, "über die Gegenspur")
	assert_almost_eq(c.off, 0.0, 0.2, "und wieder zurück")


func test_passes_a_standing_blob_after_about_eight_seconds() -> void:
	for oncoming in [false, true]:
		var sim := _sim()
		var c := sim.add(COMPACT, 1, 0, 20.0)
		var lane := sim.graph.lanes[0]
		sim.obstacles = [TrafficSim.Obstacle.new(lane.at(70.0), 0.4)]
		if oncoming:                       # auf der Gegenspur steht jemand in einiger Entfernung
			var other := sim.graph.lanes[lane.opposite]
			sim.obstacles.append(TrafficSim.Obstacle.new(other.at(other.length - 115.0), 1.0, Vector3.ZERO, true))
		var stood := [0.0]
		_run(sim, 40.0, func() -> void: stood[0] += DT if c.v < 0.3 and c.s < 90.0 and c.lane == 0 else 0.0)
		assert_between(stood[0], 3.0, 10.0, "steht nicht ewig (Gegenspur %s)" % ("belegt" if oncoming else "frei"))
		assert_true(c.lane != 0 or c.s > 80.0, "und kommt vorbei")


func test_robotaxi_keeps_more_distance() -> void:
	var gaps := []
	for type in [COMPACT, ROBOTAXI]:
		var sim := _sim()
		var front := sim.add(COMPACT, 1, 0, 90.0, 7.0)
		var c := sim.add(type, 2, 0, 40.0, 7.0)
		var gap := [0.0]
		_run(sim, 9.0, func() -> void:
			front.v = minf(front.v, 7.0)
			if front.lane == 0 and c.lane == 0:
				gap[0] = front.s - front.data.tail() - c.s - c.data.nose())
		gaps.append(gap[0])
	assert_gt(gaps[1], gaps[0] + 3.0, "höflich auf Abstand")


func test_robotaxi_brakes_early_and_gently() -> void:
	var hardest := []
	for type in [COMPACT, ROBOTAXI]:
		var sim := _sim()
		var c := sim.add(type, 1, 0, 10.0, 10.0)
		sim.obstacles = [TrafficSim.Obstacle.new(sim.graph.lanes[0].at(90.0), 1.2)]
		var worst := [0.0]
		var last := [c.v]
		_run(sim, 9.0, func() -> void:
			worst[0] = minf(worst[0], (c.v - last[0]) / DT)
			last[0] = c.v)
		assert_lt(c.s + c.data.nose(), 90.0 - 1.2, "hält davor")
		hardest.append(worst[0])
	assert_gt(hardest[1], hardest[0] - 0.05, "bremst nicht härter als andere")


func test_garbage_truck_stops_at_the_edge_and_moves_on() -> void:
	var sim := _sim(9)
	var c: TrafficCar
	for lane in sim.graph.lanes:
		if sim._may_work(lane, TrafficCar.new(GARBAGE, 1), lane.length * 0.5):
			c = sim.add(GARBAGE, 1, lane.id, 6.0, 5.0)
			break
	assert_not_null(c, "es gibt eine Straße, auf der er halten darf")
	c.work_in = 0.0
	var stops := []
	var standing := [0.0, 0.0]             # gerade, längster Halt
	var moved := [0.0]
	_run(sim, 420.0, func() -> void:
		if c.hazard > 0.0:
			var lane := sim.graph.lanes[c.lane]
			if standing[0] == 0.0:
				stops.append(c.s)
			assert_false(lane.turn, "nie auf der Kreuzung")
			assert_gt(lane.length - c.s, TrafficSim.WORK_BEFORE - 3.0, "nie kurz vor der Kreuzung")
			assert_gt(c.s - c.data.tail(), TrafficSim.WORK_AFTER - 3.0, "nie kurz dahinter")
			assert_lt(c.v, 0.2, "steht dabei")
			standing[0] += DT
		else:
			standing[0] = 0.0
		standing[1] = maxf(standing[1], standing[0])
		moved[0] += c.v * DT)
	assert_gt(stops.size(), 1, "hält immer wieder")
	assert_lt(standing[1], c.data.work_time + 0.5, "und fährt dann weiter")
	assert_gt(moved[0], 900.0, "ist trotzdem meistens unterwegs")


func test_work_stop_does_not_block_the_street() -> void:
	var sim := _sim(9)
	var truck: TrafficCar
	for lane in sim.graph.lanes:
		if sim._may_work(lane, TrafficCar.new(GARBAGE, 1), lane.length * 0.5):
			truck = sim.add(GARBAGE, 1, lane.id, maxf(40.0, lane.length * 0.4), 5.0)
			break
	var car := sim.add(COMPACT, 2, truck.lane, truck.s - 25.0, 5.0)
	truck.work_in = 0.0
	var stood := [0.0, 0.0]
	_run(sim, 60.0, func() -> void:
		stood[0] = stood[0] + DT if car.v < 0.2 else 0.0
		stood[1] = maxf(stood[1], stood[0]))
	assert_lt(stood[1], 14.0, "wer dahinter fährt, wartet nur kurz")


func test_drives_around_something_at_the_edge() -> void:
	var sim := _sim()
	var c := sim.add(COMPACT, 1, 0, 20.0)
	var lane := sim.graph.lanes[0]
	sim.obstacles = [TrafficSim.Obstacle.new(lane.at(70.0) + lane.heading(70.0).cross(Vector3.UP) * 1.6, 0.4)]
	_run(sim, 7.0)
	assert_gt(c.s, 75.0, "ein Blob am Rand hält niemanden auf")


func test_oncoming_van_passes() -> void:
	var sim := _sim()
	var c := sim.add(COMPACT, 1, 0, 20.0)
	var lane := sim.graph.lanes[0]
	var other := sim.graph.lanes[lane.opposite]
	var van := TrafficSim.Obstacle.new(other.at(other.length - 90.0), 1.0, Vector3.ZERO, true)
	sim.obstacles = [van]
	var slowest := [99.0]
	for i in 150:
		var at := other.length - 90.0 + i * DT * 12.0
		van.pos = other.at(at)
		van.vel = other.heading(at) * 12.0
		sim.step(DT)
		if c.lane == 0 and c.s < 90.0:
			slowest[0] = minf(slowest[0], c.v)
	assert_gt(slowest[0], 6.0, "Gegenverkehr auf der eigenen Spur bremst nicht")


func test_dense_traffic_keeps_moving_without_crashes() -> void:
	var sim := _sim(5)
	for lane in sim.graph.lanes:
		if not lane.turn:
			var s := 12.0
			while s < lane.length - 12.0 and sim.cars.size() < 34:
				sim.add(CarLooks.pick_car(sim.rng, lane.width), sim.rng.randi() % 60000, lane.id, s, 5.0)
				s += 24.0
	var travelled := {}
	var last := {}
	var worst := [INF]
	_run(sim, 200.0, func() -> void:
		worst[0] = minf(worst[0], _closest(sim))
		for c in sim.cars:
			if last.has(c.id):
				travelled[c.id] = travelled.get(c.id, 0.0) + (last[c.id] as Vector3).distance_to(c.pos)
			last[c.id] = c.pos)
	assert_gt(sim.cars.size(), 25)
	assert_gt(worst[0], -0.3, "kein Auto fährt ins andere")
	for id: int in travelled:
		assert_gt(travelled[id], 120.0, "Auto %d kommt voran" % id)


func test_cars_never_share_a_crossing() -> void:
	var sim := _sim(8)
	for lane in sim.graph.lanes:
		if not lane.turn and lane.length > 30.0:
			sim.add(COMPACT, lane.id, lane.id, lane.length - 20.0, 6.0)
	_run(sim, 60.0, func() -> void:
		for a in sim.cars:
			for b in sim.cars:
				if a.id < b.id and sim.graph.lanes[a.lane].turn and b.lane in sim.graph.lanes[a.lane].clashes:
					fail_test("Autos %d und %d gleichzeitig auf kreuzenden Wegen" % [a.id, b.id]))
	pass_test("Kreuzung frei")


func test_bus_does_not_wait_forever_at_a_dead_end() -> void:
	var sim := _sim()
	var bus := sim.add(BUS, 1, 0, 100.0)
	for lane in sim.graph.lanes:
		if lane.dead_end:
			bus.lane = lane.id
			bus.s = maxf(0.0, lane.length - 30.0)
			bus.route = PackedInt32Array()
			break
	sim.index()
	var end := bus.lane
	_run(sim, 45.0)
	assert_ne(bus.lane, end, "wendet nach einer Weile doch")


func test_keeps_driveways_clear() -> void:
	var sim := _sim()
	var lane := sim.graph.lanes[0]
	lane.clear.append(Vector2(80.0, 90.0))
	sim.obstacles = [TrafficSim.Obstacle.new(lane.at(100.0), 3.4)]
	for s in [70.0, 50.0, 30.0]:
		sim.add(COMPACT, 1, 0, s, 8.0)
	_run(sim, 5.0)
	var inside := 0
	for c in sim.cars:
		if c.s + c.data.nose() > 80.5 and c.s - c.data.tail() < 89.5 and c != sim.cars[0]:
			inside += 1
	assert_eq(inside, 0, "nur der Vorderste steht in der Einfahrt, die anderen warten davor")


func test_spawns_only_out_of_sight() -> void:
	var sim := _sim(4)
	var sp := TrafficSpawner.new(sim, 2.0)
	sp.viewers = [TrafficSpawner.Viewer.new(Vector3(40, 2, 0), Vector3(1, 0, 0))]
	var known := {}
	for i in 60 * 30:
		sim.step(DT)
		if i % 10 == 0:
			var before := {}
			for c in sim.cars:
				before[c.id] = c.pos
			sp.tick()
			for c in sim.cars:
				if not before.has(c.id):
					assert_true(TrafficSpawner.unseen(c.pos, sp.viewers), "taucht ungesehen auf")
					known[c.id] = true
				before.erase(c.id)
			for id: int in before:
				assert_true(TrafficSpawner.unseen(before[id], sp.viewers), "verschwindet ungesehen")
	assert_gt(known.size(), 1, "es kommen Autos")


func test_day_has_more_traffic_than_night() -> void:
	assert_gt(TrafficSpawner.rush(17.5), TrafficSpawner.rush(13.0))
	assert_gt(TrafficSpawner.rush(13.0), TrafficSpawner.rush(2.0) * 2.0)


func test_packet_knows_all_types() -> void:
	var sim := _sim()
	var bytes := PackedByteArray()
	bytes.resize(TrafficCar.BYTES)
	assert_eq(TrafficCar.BYTES, 15, "je Auto nicht mehr als früher")
	for type in CarLooks.cars().size():
		var c := sim.add(type, 100 + type, 0, 20.0)
		for id: int in [c.id, 1, TrafficCar.MAX_ID]:
			c.id = id
			c.hazard = 1.0 if type % 2 else 0.0
			c.write(sim.graph, bytes, 0)
			var g := TrafficCar.read(sim.graph, bytes, 0)
			assert_eq([g.id, g.type, g.hazard > 0.0, g.lane], [id, type, c.hazard > 0.0, c.lane], CarLooks.car(type).id)
		sim.cars.erase(c)


func test_same_bus_never_twice() -> void:
	var sim := _sim(12)
	var taken: Array[String] = []
	for k in CarLooks.car(BUS).most:
		var s := CarLooks.pick_seed(sim.rng, BUS, taken)
		var key := CarLooks.look(BUS, s).key()
		assert_does_not_have(taken, key, "jede Linie nur einmal")
		taken.append(key)


func test_packet_round_trip_and_guest_follows() -> void:
	var host := _sim(6)
	var c := host.add(COMPACT, 4711, 0, 20.0)
	var bytes := PackedByteArray()
	bytes.resize(TrafficCar.BYTES)
	c.write(host.graph, bytes, 0)
	var g := TrafficCar.read(host.graph, bytes, 0)
	assert_eq([g.id, g.type, g.look_seed, g.lane, g.route[0]], [c.id, c.type, c.look_seed, c.lane, c.route[0]])
	assert_almost_eq(g.s, c.s, 0.05)
	assert_almost_eq(g.v, c.v, 0.1)
	var worst := 0.0
	for i in 900:
		host.step(DT)
		g.coast(host.graph, DT)
		if i % 6 == 0:
			c.write(host.graph, bytes, 0)
			g.correct(host.graph, TrafficCar.read(host.graph, bytes, 0))
		if i > 30:
			worst = maxf(worst, g.path(host.graph, 0.0).distance_to(c.path(host.graph, 0.0)))
	assert_lt(worst, 1.5, "Gast und Host sehen das Auto an derselben Stelle")


## Der Kollisionskörper darf nie im Weltursprung auftauchen: Dort steht die Garage.
func test_body_appears_where_the_car_is() -> void:
	var sim := _sim()
	var visual := TrafficVisual.new(sim.add(COMPACT, 1, 0, 60.0, 4.0))
	add_child_autofree(visual)
	var at := Transform3D(Basis(), Vector3(40.0, 1.0, -30.0))
	var seen: Array[Vector3] = []
	var watch := func(n: Node) -> void:
		if n is AnimatableBody3D:
			seen.append((n as Node3D).global_position)
	get_tree().node_added.connect(watch)
	visual.make_body(true, at)
	get_tree().node_added.disconnect(watch)
	assert_eq(seen, [at.origin] as Array[Vector3])


func test_nobody_runs_a_red_light_and_everybody_gets_through() -> void:
	var town := TownPlan.new(ValleyLayout.new())
	var g := LaneGraph.new(town.layout.roads, 0.0, town.junctions, town.signals)
	var sim := TrafficSim.new(g, 5)
	sim.signal_time = 600.0
	for lane in g.lanes:
		if sim.cars.size() < 26 and lane.signal_group < 0 and not lane.turn and lane.length > 45.0 and absf(lane.at(0.0).z - 20.0) < 70.0:
			sim.add(sim.cars.size() % 5, 7 + sim.cars.size(), lane.id, 20.0, 6.0)
	var was := {}
	var seen := [0, 0, 0.0]                        # gefahren, bei Rot, längster Halt
	_run(sim, 150.0, func() -> void:
		for c in sim.cars:
			var lane := g.lanes[c.lane]
			var nose := c.s + c.data.nose()
			if lane.signal_group >= 0:
				if nose >= lane.length and was.get(c.id, INF) < lane.length:
					seen[0] += 1
					if g.signals.state(lane.node, lane.signal_group, sim.signal_time) in [SignalPlan.State.RED, SignalPlan.State.RED_YELLOW]:
						seen[1] += 1
				was[c.id] = nose
			else:
				was.erase(c.id)
			seen[2] = maxf(seen[2], c.still))
	assert_gt(seen[0], 8, "es wird gefahren")
	assert_eq(seen[1], 0, "niemand bei Rot")
	assert_lt(seen[2], SignalPlan.CYCLE * 1.5, "niemand steht ewig")


## Ohne Strom hält jeder an der Linie, dann geht es der Reihe nach. Danach regeln wieder die Ampeln.
func test_dark_junctions_work_like_an_all_way_stop() -> void:
	var town := TownPlan.new(ValleyLayout.new())
	var g := LaneGraph.new(town.layout.roads, 0.0, town.junctions, town.signals)
	for seed_value: int in [5, 6, 7]:
		var sim := TrafficSim.new(g, seed_value)
		sim.signal_time = 600.0
		for lane in g.lanes:
			if sim.cars.size() < 26 and lane.signal_group < 0 and not lane.turn and lane.length > 45.0 and absf(lane.at(0.0).z - 20.0) < 70.0:
				sim.add(sim.cars.size() % 5, 7 + sim.cars.size(), lane.id, 20.0, 6.0)
		_run(sim, 20.0)
		for ji: int in g.signals.programs:
			g.signals.set_power(ji, false, sim.signal_time)
		var was := {}
		var seen := {"passed": 0, "fast": 0, "still": 0.0, "together": 0, "arms": {}, "t": 0.0}
		_run(sim, 150.0, func() -> void:
			seen.t += DT
			var inside := {}                       # Kreuzung → Wege, auf denen gerade jemand fährt
			for c in sim.cars:
				var lane := g.lanes[c.lane]
				var nose := c.s + c.data.nose()
				if lane.signal_group >= 0:
					if nose >= lane.length and was.get(c.id, INF) < lane.length and seen.t > 8.0:
						seen.passed += 1
						seen.arms[lane.id] = true
						seen.fast += int(c.v > 5.0)
					was[c.id] = nose
				else:
					was.erase(c.id)
				if lane.turn and lane.from >= 0 and g.lanes[lane.from].signal_group >= 0:
					for other: int in inside.get(lane.node, []):
						seen.together += int(other in lane.clashes)
					inside[lane.node] = inside.get(lane.node, []) + [lane.id]
				seen.still = maxf(seen.still, c.still))
		assert_gt(seen.passed, 8, "Seed %d: es geht voran" % seed_value)
		assert_gt((seen.arms as Dictionary).size(), 2, "aus mehreren Richtungen")
		assert_eq(seen.fast, 0, "niemand rauscht durch")
		assert_eq(seen.together, 0, "nie zwei, die sich in die Quere kommen")
		assert_lt(seen.still, 40.0, "niemand steht ewig")
		for ji: int in g.signals.programs:
			g.signals.set_power(ji, true, sim.signal_time)
		was.clear()
		var red := [0, 0]
		_run(sim, 100.0, func() -> void:
			for c in sim.cars:
				var lane := g.lanes[c.lane]
				var nose := c.s + c.data.nose()
				if lane.signal_group >= 0:
					if nose >= lane.length and was.get(c.id, INF) < lane.length:
						red[0] += 1
						red[1] += int(g.signals.state(lane.node, lane.signal_group, sim.signal_time) in [SignalPlan.State.RED, SignalPlan.State.RED_YELLOW])
					was[c.id] = nose
				else:
					was.erase(c.id))
		assert_gt(red[0], 4, "die Ampeln lassen wieder fahren")
		assert_eq(red[1], 0, "und niemand fährt bei Rot")


func test_first_to_stop_goes_first_without_power() -> void:
	var town := TownPlan.new(ValleyLayout.new())
	var g := LaneGraph.new(town.layout.roads, 0.0, town.junctions, town.signals)
	var ji: int = g.signals.programs.keys()[0]
	g.signals.set_power(ji, false, 600.0)
	# Zwei Wege, die sich kreuzen, aus verschiedenen Richtungen
	var first: LaneGraph.Lane = null
	var second: LaneGraph.Lane = null
	for lane in g.lanes:
		if first == null and lane.turn and lane.node == ji and lane.from >= 0 and g.lanes[lane.from].signal_group >= 0:
			for k in lane.clashes:
				if g.lanes[k].from != lane.from and g.lanes[k].from >= 0 and g.lanes[lane.from].length > 12.0 and g.lanes[g.lanes[k].from].length > 12.0 \
						and g.lanes[lane.from].next.size() > 0:
					first = lane
					second = g.lanes[k]
					break
	assert_not_null(first)
	for swapped in [false, true]:
		var sim := TrafficSim.new(g, 9)
		sim.signal_time = 600.0
		var ways := [second, first] if swapped else [first, second]
		var cars := []
		for i in 2:
			var from := g.lanes[ways[i].from]
			var c := sim.add(COMPACT, 3 + i, from.id, from.length - 7.0 - i * 4.5, 1.0)
			c.route = PackedInt32Array([ways[i].id, ways[i].next[0]])
			sim._plan(c)
			cars.append(c)
		var entered := []
		_run(sim, 25.0, func() -> void:
			for i in 2:
				if not i in entered and (cars[i] as TrafficCar).lane != ways[i].from:
					entered.append(i))
		assert_eq(entered, [0, 1], "wer zuerst stand, fährt zuerst")
