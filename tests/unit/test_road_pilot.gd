extends GutTest
## Autopilot für --drive: lenkt zurück auf die Straße und folgt ihr.

var layout := ValleyLayout.new()


func test_geradeaus_auf_der_main_street() -> void:
	var s := RoadPilot.steer(layout.roads, Vector2(0, Street.Z), Vector2(1, 0))
	assert_almost_eq(s, 0.0, 0.05)


func test_lenkt_zur_strasse_zurueck() -> void:
	# Nördlich der Main Street (kleineres z), Fahrt nach Osten: die Straße liegt rechts
	assert_gt(RoadPilot.steer(layout.roads, Vector2(0, Street.Z - 8.0), Vector2(1, 0)), 0.1)
	# Südlich davon: links
	assert_lt(RoadPilot.steer(layout.roads, Vector2(0, Street.Z + 8.0), Vector2(1, 0)), -0.1)


func test_folgt_der_fahrtrichtung() -> void:
	# Fahrt nach Westen: Ziel liegt westlich
	var aim := RoadPilot.aim(layout.roads, Vector2(0, Street.Z), Vector2(-1, 0))
	assert_lt(aim.x, -10.0)


func test_bleibt_auf_seiner_ebene() -> void:
	# Unter dem Viadukt folgt er dem Towpath, oben auf dem Viadukt der Viaduct Road
	var net := layout.roads
	var over := net.road_index(&"viaduct")
	var under := net.road_index(&"towpath")
	var at := Vector2.ZERO
	var best := INF
	var s := 0.0
	while s < net.roads[over].length:
		var hit := net.nearest_on(under, net.point_at(over, s))
		if hit.dist < best:
			best = hit.dist
			at = net.point_at(over, s)
		s += 1.0
	var low: Dictionary = net.nearest_on(under, at)
	var aim := RoadPilot.aim(net, at, net.direction_at(under, low.s), net.height_on(under, low.s))
	assert_lt(float(net.nearest_on(under, aim).dist), 0.5, "unten")
	var top: Dictionary = net.nearest_on(over, at)
	aim = RoadPilot.aim(net, at, net.direction_at(over, top.s), net.height_on(over, top.s))
	assert_lt(float(net.nearest_on(over, aim).dist), 0.5, "oben")


func test_bremst_vor_kurven() -> void:
	var straight := RoadPilot.pace(layout.roads, Vector2(-40, Street.Z), Vector2(1, 0))
	var out := RoadPilot.controls(layout.roads, Vector3(-40, 0, Street.Z), Vector2(1, 0), 5.0, 1.0)
	assert_eq(out.throttle, 1.0)
	assert_eq(out.brake, 0.0)
	# Snake Lane: enge Kehren
	var ri := layout.roads.road_index(&"snake")
	var p := layout.roads.point_at(ri, 30.0)
	var d := layout.roads.direction_at(ri, 30.0)
	var y := layout.roads.height_on(ri, 30.0)
	assert_lt(RoadPilot.pace(layout.roads, p, d, y), straight)
	out = RoadPilot.controls(layout.roads, Vector3(p.x, y, p.y), d, 25.0, 1.0)
	assert_eq(out.throttle, 0.0)
	assert_gt(float(out.brake), 0.3)


func test_sieht_kurven_hinter_dem_strassenende() -> void:
	# Main Street geht in die Lakeshore Road über, die gleich nach Süden abbiegt
	var net := layout.roads
	var ri := net.road_index(&"main")
	var end := net.point_at(ri, net.roads[ri].length)
	assert_lt(RoadPilot.pace(net, end - Vector2(6, 0), Vector2(1, 0), 0.0), 11.0, "bremst vor der Kurve")
	var aim := RoadPilot.aim(net, end - Vector2(2, 0), Vector2(1, 0), 0.0)
	assert_lt(float(net.nearest_on(net.road_index(&"lakeshore"), aim).dist), 0.5, "zielt schon auf die nächste Straße")


func test_haelt_auf_eine_sackgasse_zu() -> void:
	var net := layout.roads
	var ri := net.road_index(&"pier")
	var end := net.point_at(ri, net.roads[ri].length)
	var aim := RoadPilot.aim(net, end + Vector2(0, 5), Vector2(0, -1), RoadNetwork.PIER_TOP)
	assert_almost_eq(aim.distance_to(end), 0.0, 0.1)


func test_faehrt_rechts_um_den_kreisverkehr() -> void:
	var town := TownPlan.new(layout)               # trägt die Kreisverkehre ins Straßennetz ein
	var net := layout.roads
	assert_eq(net.rings.size(), town.junctions.nodes.filter(func(n: JunctionPlan.Crossing) -> bool: return n.kind == JunctionPlan.Kind.RING).size())
	for ring in net.rings:
		var c: Vector2 = ring.pos
		var dir := net.direction_at(ring.road, ring.s)
		var pos := c - dir * 28.0
		var fwd := dir
		var turned := 0.0
		for i in 400:                              # einfache Fahrt: dreht höchstens so schnell wie ein Van
			var steer := RoadPilot.steer(net, pos, fwd)
			var before := (pos - c).angle()
			fwd = fwd.rotated(steer * 0.055)
			pos += fwd * 0.2
			turned += angle_difference(before, (pos - c).angle())
			assert_gt(pos.distance_to(c), 7.2, "nicht über die Insel")
			if is_failing() or (pos - c).dot(dir) > 22.0:
				break
		assert_gt((pos - c).dot(dir), 21.0, "kommt auf der anderen Seite heraus")
		assert_lt(turned, -2.0, "gegen den Uhrzeigersinn")
