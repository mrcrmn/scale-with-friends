extends GutTest
## Paketbote im Verkehr: Halt am Straßenrand, Weg dorthin, Weiterfahrt und wie die anderen
## an ihm vorbeikommen. Rechnet auf der echten Karte, also dort, wo er im Spiel hält.

const DT := 1.0 / 30.0
const COMPACT := 0
const GARAGE_STREET := Vector3(0, 0, Street.Z)
const GARAGE_DOOR := Vector3(1.2, 0, 5.6)
const HALL_DOOR := Vector3(-340.8, 0, 9.2)

static var _graph: LaneGraph
static var _valley: ValleyLayout
var _van := -1


func before_all() -> void:
	for i in CarLooks.cars().size():
		if CarLooks.car(i).id == &"postvan":
			_van = i
	if _graph == null:
		var valley := ValleyLayout.new()
		_valley = valley
		var town := TownPlan.new(valley)
		_graph = LaneGraph.new(valley.roads, 0.05, town.junctions, town.signals)
		for at: Vector3 in [GARAGE_STREET, TownPlan.SHOP, TownPlan.HALL, CourierService.street(Datacenter.SITE, Vector3.ZERO, _valley)]:
			_graph.keep_clear(at, 7.0, 26.0)


func after_all() -> void:
	_graph = null
	_valley = null


func _stop(door := GARAGE_DOOR) -> ErrandRoute.Stop:
	return ErrandRoute.stop_near(_graph, Vector3(door.x, 0, Street.Z), door, CarLooks.car(_van))


func _run(sim: TrafficSim, seconds: float, until := Callable()) -> float:
	for i in int(seconds / DT):
		sim.step(DT)
		if until.is_valid() and until.call():
			return i * DT
	return seconds


func _send(sim: TrafficSim, stop: ErrandRoute.Stop, nth := 0) -> TrafficCar:
	return sim.send(_van, 0, ErrandRoute.trips(_graph, stop, CarLooks.car(_van))[nth], stop)


func test_haelt_neben_der_einfahrt_auf_der_seite_des_hauses() -> void:
	var data := CarLooks.car(_van)
	for door: Vector3 in [GARAGE_DOOR, HALL_DOOR]:
		var stop := _stop(door)
		assert_gte(stop.lane, 0, "es gibt einen Halt")
		var lane := _graph.lanes[stop.lane]
		var at := lane.at(stop.s)
		assert_gt((door - at).dot(lane.heading(stop.s).cross(Vector3.UP)), 0.0, "die Schiebetür zeigt zum Haus")
		assert_lt(at.distance_to(door), 24.0, "nicht weit zu laufen")
		for z in lane.clear:
			assert_true(stop.s - data.tail() >= z.y or stop.s + data.nose() <= z.x, "nicht in der Einfahrt")


func test_wege_fuehren_ohne_luecke_zum_halt() -> void:
	for door: Vector3 in [GARAGE_DOOR, HALL_DOOR]:
		var stop := _stop(door)
		var trips := ErrandRoute.trips(_graph, stop, CarLooks.car(_van))
		assert_gt(trips.size(), 8, "genug Plätze zum Auftauchen")
		var sides := {}
		for t in trips:
			assert_between(t.distance, ErrandRoute.NEAR, ErrandRoute.FAR)
			var at := t.lane
			for n in t.route:
				assert_true(n in _graph.lanes[at].next, "jede Spur geht in die nächste über")
				at = n
			assert_eq(at, stop.lane)
			sides[t.pos.x > door.x] = true
		gut.p("%d Startplätze, %d Seiten" % [trips.size(), sides.size()])


func test_faehrt_hin_haelt_am_rand_und_faehrt_weiter() -> void:
	for door: Vector3 in [GARAGE_DOOR, HALL_DOOR]:
		var stop := _stop(door)
		var sim := TrafficSim.new(_graph, 3)
		var c := _send(sim, stop)
		var took := _run(sim, 90.0, func() -> bool: return c.is_parked())
		gut.p("Anfahrt %.0f s" % took)
		assert_true(c.is_parked(), "kommt an")
		assert_eq(c.lane, stop.lane)
		assert_almost_eq(c.s, stop.s, 2.6)
		assert_gt(c.off, 0.5, "am Straßenrand")
		var there := c.s
		_run(sim, 70.0)
		assert_almost_eq(c.s, there, 0.05, "wartet, bis der Bote zurück ist")
		assert_gt(c.hazard, 0.0, "mit Warnblinker")
		sim.dismiss(c)
		_run(sim, 12.0)
		assert_true(c.lane != stop.lane or c.s > there + 25.0, "fährt weiter")
		assert_eq(c.hazard, 0.0)


func test_andere_fahren_am_haltenden_paketboten_vorbei() -> void:
	var stop := _stop()
	var sim := TrafficSim.new(_graph, 5)
	var c := _send(sim, stop)
	_run(sim, 90.0, func() -> bool: return c.is_parked())
	var lane := _graph.lanes[stop.lane]
	var other := sim.add(COMPACT, 2, stop.lane, 4.0, 6.0)
	var closest := [INF]
	var took := _run(sim, 40.0, func() -> bool:
		if other.lane == stop.lane:
			var along := absf((other.pos - c.pos).dot(c.fwd))
			if along < 2.0:
				closest[0] = minf(closest[0], absf((other.pos - c.pos).dot(c.fwd.cross(Vector3.UP))))
		return other.lane != stop.lane or other.s > c.s + 12.0)
	gut.p("vorbei nach %.1f s, Seitenabstand %.2f m" % [took, closest[0]])
	assert_lt(took, 20.0, "wartet nicht, bis der Bote fertig ist (Spur %.0f m lang)" % lane.length)
	assert_gt(closest[0], (c.data.width + other.data.width) * 0.5, "ohne ihn zu streifen")
	assert_true(c.is_parked(), "der Van steht noch da")


func test_haelt_vor_einem_hindernis_statt_ewig_zu_warten() -> void:
	var stop := _stop()
	var sim := TrafficSim.new(_graph, 4)
	var c := _send(sim, stop)
	var lane := _graph.lanes[stop.lane]
	# Jemand hat genau dort geparkt, wo der Bote halten will
	for d in [-1.5, 0.0, 1.5]:
		sim.obstacles.append(TrafficSim.Obstacle.new(lane.at(stop.s + d) + lane.heading(stop.s).cross(Vector3.UP) * 0.7, 1.0, Vector3.ZERO, true))
	_run(sim, 120.0, func() -> bool: return c.errand != TrafficCar.Errand.COMING)
	assert_ne(c.errand, TrafficCar.Errand.COMING, "gibt nicht auf halbem Weg auf und steht nicht ewig")


func test_umweg_fuehrt_wieder_zum_ziel() -> void:
	var stop := _stop()
	var data := CarLooks.car(_van)
	var found := 0
	for t in ErrandRoute.trips(_graph, stop, data):
		var way := ErrandRoute.detour(_graph, t.lane, stop.lane, data, t.route[0])
		if way.is_empty():
			continue
		found += 1
		assert_ne(way[0], t.route[0], "nicht dort, wo es klemmt")
		assert_eq(way[-1], stop.lane)
	gut.p("%d Umwege" % found)
	assert_gt(found, 0)
	assert_false(ErrandRoute.detour(_graph, ErrandRoute.trips(_graph, stop, data)[0].lane, stop.lane, data).is_empty())


func test_verschwindet_erst_nach_dem_auftrag_und_nur_ungesehen() -> void:
	var stop := _stop()
	var sim := TrafficSim.new(_graph, 6)
	var spawner := TrafficSpawner.new(sim, 0.0)
	spawner.hour = 12.0
	var trips := ErrandRoute.trips(_graph, stop, CarLooks.car(_van))
	# Der Spieler steht vor der Garage und schaut zur Straße
	spawner.viewers = [TrafficSpawner.Viewer.new(Vector3(0, 1.5, 6), Vector3(0, 0, 1))]
	var c := spawner.send(_van, trips, stop)
	assert_not_null(c, "irgendwo sieht gerade niemand hin")
	if c == null:
		return
	assert_true(TrafficSpawner.unseen(c.pos, spawner.viewers))
	var until := func() -> bool:
		spawner.tick()
		return c.is_parked()
	_run(sim, 120.0, until)
	assert_true(c in sim.cars and c.is_parked(), "bleibt da, auch wenn es sonst keinen Verkehr geben soll")
	c.still = 100.0
	spawner.tick()
	assert_true(c in sim.cars, "auch nach langem Halten")
	sim.dismiss(c)
	spawner.tick()
	assert_true(c in sim.cars, "vor den Augen des Spielers löst er sich nicht auf")
	var last := [Vector3.ZERO]
	_run(sim, 120.0, func() -> bool:
		last[0] = c.pos
		spawner.tick()
		return c not in sim.cars)
	assert_false(c in sim.cars, "irgendwann ist er weg")
	assert_true(TrafficSpawner.unseen(last[0], spawner.viewers), "als niemand hinsah")
	gut.p("verschwindet %.0f m weit weg" % last[0].distance_to(Vector3(0, 1.5, 6)))


## Das Rechenzentrum liegt nicht an der Main Street: Der Postvan muss oben an der Einfahrt halten.
func test_haelt_vor_dem_rechenzentrum() -> void:
	var door := DatacenterPlan.ORIGIN + DatacenterPlan.PARCEL_SPOT
	var stop := ErrandRoute.stop_near(_graph, CourierService.street(Datacenter.SITE, door, _valley), door, CarLooks.car(_van))
	assert_gte(stop.lane, 0, "es gibt einen Halt")
	assert_lt(_graph.lanes[stop.lane].at(stop.s).distance_to(door), 60.0, "nicht am anderen Ende des Tals")
	for z in _graph.lanes[stop.lane].clear:
		var data := CarLooks.car(_van)
		assert_true(stop.s - data.tail() >= z.y or stop.s + data.nose() <= z.x, "nicht in der Einfahrt")
	assert_gt(ErrandRoute.trips(_graph, stop, CarLooks.car(_van)).size(), 4, "genug Plätze zum Auftauchen")
	assert_eq(CourierService.street(Hall.SITE, HALL_DOOR, _valley), Vector3(HALL_DOOR.x, 0, Street.Z))
