extends GutTest
## Ausgewogenheit der Karte: Fahrzeiten ab der Garage, zwei Wege zwischen allen wichtigen Orten.

var layout: ValleyLayout
var routes: RoadRoutes


func before_all() -> void:
	layout = ValleyLayout.new()
	routes = RoadRoutes.new(layout.roads)


func _pairs() -> Array:
	var ids := RoadRoutes.STOPS.keys()
	var out := []
	for i in ids.size():
		for k in range(i + 1, ids.size()):
			out.append([ids[i], ids[k]])
	return out


func test_haltepunkte_liegen_an_der_strasse() -> void:
	for id: StringName in RoadRoutes.STOPS:
		var p: Vector2 = RoadRoutes.STOPS[id]
		assert_true(layout.roads.on_road(p.x, p.y), "%s" % id)


func test_fahrzeiten_ab_der_garage() -> void:
	for id: StringName in RoadRoutes.GOALS:
		var goal: Vector2 = RoadRoutes.GOALS[id]
		var t := routes.time(routes.find(RoadRoutes.STOPS[&"garage"], RoadRoutes.STOPS[id]))
		assert_between(t, goal.x, goal.y, "Garage → %s" % id)


func test_zweiter_weg_lohnt_sich() -> void:
	# Der andere Weg kostet etwas, ist aber kein Unsinn, und er teilt sich höchstens ein Stück Straße
	for id: StringName in RoadRoutes.GOALS:
		var a: Vector2 = RoadRoutes.STOPS[&"garage"]
		var b: Vector2 = RoadRoutes.STOPS[id]
		var first := routes.find(a, b)
		var second := routes.alternative(a, b)
		var shared := 0
		var used := routes.pieces(first)
		for p in routes.pieces(second):
			if p in used:
				shared += 1
		assert_lt(shared, used.size(), "zweiter Weg nach %s ist ein anderer" % id)
		assert_lt(routes.time(second), routes.time(first) * 1.9, "zweiter Weg nach %s" % id)


func test_eine_gesperrte_strasse_trennt_nichts() -> void:
	# Fällt irgendein Stück des Wegs aus, kommt man trotzdem an. Ausgenommen sind die Stücke, an
	# denen die beiden Orte selbst liegen
	for pair: Array in _pairs():
		var a: Vector2 = RoadRoutes.STOPS[pair[0]]
		var b: Vector2 = RoadRoutes.STOPS[pair[1]]
		var used := routes.pieces(routes.find(a, b))
		for i in range(1, used.size() - 1):
			var other := routes.find(a, b, {used[i]: INF})
			assert_false(other.is_empty(), "%s → %s ohne %s" % [pair[0], pair[1], used[i]])


func test_weg_ist_zusammenhaengend() -> void:
	for pair: Array in _pairs():
		var pts := routes.drive(routes.find(RoadRoutes.STOPS[pair[0]], RoadRoutes.STOPS[pair[1]]))
		assert_gt(pts.size(), 3)
		var gap := 0.0
		for i in range(1, pts.size()):
			gap = maxf(gap, pts[i].pos.distance_to(pts[i - 1].pos))
		assert_lt(gap, RoadRoutes.SAMPLE * 2.5, "%s → %s" % pair)
		assert_eq(pts[0].v, 0.0, "beginnt im Stand")
		assert_eq(pts[-1].v, 0.0, "endet im Stand")


func test_weg_ueber_eine_bestimmte_strasse() -> void:
	var legs := routes.via(RoadRoutes.STOPS[&"garage"], RoadRoutes.STOPS[&"campus"], &"rattle")
	var seen := {}
	for leg in legs:
		seen[layout.roads.roads[leg.road].id] = true
	assert_true(seen.has(&"rattle"))
	assert_gt(routes.length(legs), 900.0)


func test_ohne_verbindung_kein_weg() -> void:
	var closed := {}
	for p in routes.pieces(routes.find(RoadRoutes.STOPS[&"garage"], RoadRoutes.STOPS[&"campus"])):
		closed[p] = INF
	closed[&"pier/1"] = INF
	assert_true(routes.find(Vector2(1, 19.5), Vector2(648, 600), closed).is_empty(), "Mole gesperrt")
