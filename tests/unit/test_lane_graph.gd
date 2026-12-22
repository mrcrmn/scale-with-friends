extends GutTest
## Fahrspuren aus dem Straßennetz: rechts der Mitte, lückenlos, auf Fahrbahnhöhe, auch am Hang.

## Teststrecke mit Steigung: Hauptstraße den Hang hinauf, eine Einmündung, ein spitzer Abzweig.
const HILL := [
	{"id": &"a", "name": "A", "kind": &"town", "width": 7.0, "points": [Vector2(0, 0), Vector2(400, 0)]},
	{"id": &"b", "name": "B", "kind": &"country", "width": 6.0, "points": [Vector2(200, 0), Vector2(200, -120), Vector2(320, -220)]},
	{"id": &"c", "name": "C", "kind": &"country", "width": 5.5, "points": [Vector2(300, 0), Vector2(380, 60), Vector2(500, 90)]},
]


static func hill() -> RoadNetwork:
	return RoadNetwork.new(func(x: float, z: float) -> float: return x * 0.05 - z * 0.03, Callable(), HILL)


static func networks() -> Array:
	return [hill(), ValleyLayout.new().roads]


func test_lanes_join_without_gaps() -> void:
	for net: RoadNetwork in networks():
		var g := LaneGraph.new(net)
		for lane in g.lanes:
			assert_gt(lane.next.size(), 0, "Spur %d geht weiter" % lane.id)
			assert_gt(lane.length, 0.5)
			for n in lane.next:
				var o := g.lanes[n]
				assert_lt(lane.points[lane.points.size() - 1].distance_to(o.points[0]), 0.05, "Spur %d → %d" % [lane.id, n])
				assert_lt(lane.heading(lane.length).angle_to(o.heading(0.0)), 0.6, "Knick %d → %d" % [lane.id, n])


func test_right_hand_traffic_on_the_road() -> void:
	for net: RoadNetwork in networks():
		var g := LaneGraph.new(net)
		for lane in g.lanes:
			if lane.turn:
				continue
			for i in range(0, lane.points.size(), 7):
				var p := lane.points[i]
				var near := net.nearest_on(lane.road, Vector2(p.x, p.z))
				var middle: bool = lane.approach and lane.offset == 0.0
				if middle and i * lane.step < 9.0:
					continue               # schwenkt gerade auf die Abbiegespur
				assert_almost_eq(near.dist, g.plan.lane_offset(lane.road, near.s, middle), 0.35)
				if middle and near.dist < 0.6:
					continue               # Abbiegespur in der Straßenmitte
				var fwd := lane.heading(i * lane.step)
				var c := net.point_at(lane.road, near.s)
				var to_mid := Vector3(c.x - p.x, 0, c.y - p.z)
				assert_lt(to_mid.dot(fwd.cross(Vector3.UP)), 0.0, "Mitte liegt links")


func test_lanes_follow_the_road_height() -> void:
	var net := hill()
	var g := LaneGraph.new(net, 0.05)
	for lane in g.lanes:
		for p in lane.points:
			var best := INF
			for ri in net.roads.size():
				var near := net.nearest_on(ri, Vector2(p.x, p.z))
				if near.dist < 9.0:
					best = minf(best, absf(net.height_on(ri, near.s) + 0.05 - p.y))
			assert_lt(best, 0.3, "Spur %d liegt auf der Fahrbahn" % lane.id)
	assert_gt(g.lanes[0].points[-1].y, 3.0, "die Teststraße steigt wirklich")


func test_junction_priority_and_dead_ends() -> void:
	var g := LaneGraph.new(hill())
	var yields := 0
	var loops := 0
	for lane in g.lanes:
		if lane.uturn:
			loops += 1
		if not lane.turn or lane.uturn:
			continue
		yields += lane.yields.size()
		for y in lane.yields:
			assert_true(y in lane.clashes)
			assert_false(lane.id in g.lanes[y].yields, "nie warten beide aufeinander")
		if g.lanes[lane.from].road == 0 and lane.blink == 0:
			assert_eq(lane.yields.size(), 0, "geradeaus auf der Hauptstraße hat Vorfahrt")
	assert_gt(yields, 0)
	assert_eq(loops, 4, "jede Sackgasse hat eine Wendeschleife")


func test_slow_before_bends_and_side_roads() -> void:
	var g := LaneGraph.new(hill())
	for lane in g.lanes:
		for i in lane.limit.size() - 1:
			var v0 := lane.limit[i]
			var v1 := lane.limit[i + 1]
			assert_true(v0 * v0 <= v1 * v1 + 2.0 * LaneGraph.BRAKE * lane.step + 0.1, "bremst rechtzeitig")
		if lane.turn and lane.blink != 0:
			assert_lte(lane.speed(lane.length * 0.5), LaneGraph.TURN_SPEED)


func test_keep_clear_marks_both_directions() -> void:
	var g := LaneGraph.new(hill())
	g.keep_clear(Vector3(100, 5, 6), 5.0)
	var marked := 0
	for lane in g.lanes:
		marked += lane.clear.size()
	assert_eq(marked, 2)


func test_covers_only_its_own_level() -> void:
	var g := LaneGraph.new(hill())
	var lane := g.lanes[0]
	var p := lane.at(lane.length * 0.5)
	var side := lane.heading(lane.length * 0.5).cross(Vector3.UP)
	assert_true(g.covers(p + Vector3.UP * 0.3), "auf der Spur")
	assert_false(g.covers(p + side * 14.0), "in der Wiese")
	assert_false(g.covers(p + Vector3.UP * 9.0), "auf einer Brücke darüber")
