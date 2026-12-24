extends GutTest
## Pannenplätze der Robotaxis auf der echten Karte: genug davon bei der Garage, nie im Weg, und der übrige
## Verkehr kommt samt Postvan an Taxi und Pylonen vorbei.

const DT := 1.0 / 30.0

static var _graph: LaneGraph
static var _valley: ValleyLayout
var _taxi := -1
var _van := -1
var _keep: PackedVector3Array


func before_all() -> void:
	for i in CarLooks.cars().size():
		if CarLooks.car(i).id == &"robotaxi":
			_taxi = i
		if CarLooks.car(i).id == &"postvan":
			_van = i
	if _graph == null:
		_valley = ValleyLayout.new()
		var town := TownPlan.new(_valley)
		_graph = LaneGraph.new(_valley.roads, 0.05, town.junctions, town.signals)
		for at: Vector3 in [Vector3(0, 0, Street.Z), TownPlan.SHOP, TownPlan.HALL, CourierService.street(Datacenter.SITE, Vector3.ZERO, _valley)]:
			_graph.keep_clear(at, 7.0, 26.0)
	_keep = [Garage.PARCEL_SPOT, TownPlan.HALL, TownPlan.SHOP]


func after_all() -> void:
	_graph = null
	_valley = null


func _spots(at := Vector3.ZERO) -> Array[ErrandRoute.Stop]:
	return BreakdownSpot.all(_graph, at, CarLooks.car(_taxi), _keep)


func test_genug_plaetze_bei_garage_und_halle() -> void:
	for at: Vector3 in [Vector3.ZERO, TownPlan.HALL]:
		var spots := _spots(at)
		var roads := {}
		for s in spots:
			var lane := _graph.lanes[s.lane]
			roads[_graph.net.roads[lane.road].name] = int(roads.get(_graph.net.roads[lane.road].name, 0)) + 1
			assert_between(s.cost, BreakdownSpot.NEAR, BreakdownSpot.FAR)
			for k in _keep:
				assert_gt(lane.at(s.s).distance_to(k), BreakdownSpot.KEEP - 1.0)
		gut.p("%d Plätze um %s: %s" % [spots.size(), at, roads])
		assert_gt(spots.size(), 6)


func test_taxi_steht_am_rand_und_kommt_dort_an() -> void:
	var spots := _spots()
	var data := CarLooks.car(_taxi)
	for k in 3:
		var stop := spots[(k * 7) % spots.size()]
		var trips := ErrandRoute.trips(_graph, stop, data)
		assert_gt(trips.size(), 3, "Wege dorthin")
		var sim := TrafficSim.new(_graph, 3)
		var c := sim.send(_taxi, 11, trips[0], stop)
		for i in int(80.0 / DT):
			sim.step(DT)
			if c.is_parked():
				break
		assert_true(c.is_parked(), "kommt an")
		var want := BreakdownSpot.pose(_graph.lanes[stop.lane], stop.s, data)
		var got := TrafficVisual.new(c)
		assert_lt(got.pose(_graph, 0.0).origin.distance_to(want.origin), 3.0, "steht, wo es soll")
		got.free()


## Taxi mit Pylonenring am Rand, dahinter kommt der Postvan zur Garage und anderer Verkehr.
func test_verkehr_und_postvan_kommen_an_taxi_und_ring_vorbei() -> void:
	var data := CarLooks.car(_taxi)
	var post := CarLooks.car(_van)
	var home := ErrandRoute.stop_near(_graph, Vector3(1.2, 0, Street.Z), Vector3(1.2, 0, 5.6), post)
	var stop: ErrandRoute.Stop = null
	for s in _spots():                       # auf der Straße der Garage, vor dem Halt des Postvans
		if s.lane == home.lane and s.s < home.s - 30.0:
			stop = s
	if stop == null:
		for s in _spots():
			if _graph.lanes[s.lane].road == _graph.lanes[home.lane].road:
				stop = s
	assert_not_null(stop)
	var sim := TrafficSim.new(_graph, 5)
	var taxi := sim.add(_taxi, 11, stop.lane, stop.s, 0.0)
	taxi.errand = TrafficCar.Errand.STOPPED
	taxi.stop_lane = stop.lane
	taxi.stop_s = stop.s
	var pose := BreakdownSpot.pose(_graph.lanes[stop.lane], stop.s, data)
	taxi.off = (pose.origin - _graph.lanes[stop.lane].at(stop.s)).dot(pose.basis.x)
	taxi.off_goal = taxi.off
	for p in TaxiCall.ring(data.width, data.span):
		var o := TrafficSim.Obstacle.new(pose * p, 0.3)
		o.parked = true
		sim.obstacles.append(o)
	var van: TrafficCar = null
	for t in ErrandRoute.trips(_graph, home, post):
		if t.lane == stop.lane and t.s < stop.s or t.route.has(stop.lane) or van == null and t.distance > 150.0:
			van = sim.send(_van, 0, t, home)
			if t.lane == stop.lane or t.route.has(stop.lane):
				break
	var behind := sim.add(0, 3, stop.lane, maxf(stop.s - 45.0, 4.0), 8.0)
	var passed := -1.0
	for i in int(120.0 / DT):
		sim.step(DT)
		if passed < 0.0 and (behind.lane != stop.lane or behind.s > stop.s + 10.0):
			passed = i * DT
		if passed >= 0.0 and van.is_parked():
			break
	gut.p("vorbei nach %.0f s" % passed)
	assert_between(passed, 0.0, 60.0, "das Auto dahinter kommt vorbei")
	assert_true(van.is_parked() and van.lane == home.lane, "der Postvan hält vor der Garage")
	assert_true(taxi.is_parked(), "das Taxi steht noch da")
