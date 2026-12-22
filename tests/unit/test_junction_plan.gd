extends GutTest
## Kreuzungsplan: Art und Vorfahrt je Kreuzung, weiche Aufweitung, runde Ecken, Markierungen.

const Hill := preload("res://tests/unit/test_lane_graph.gd")

## Kleine Stadt zum Prüfen (eine Straße schließt immer an eine weiter oben an): große Kreuzung, Kreisverkehr am Ortsrand, Wohnstraßen, steile und spitze
## Einmündungen.
const TOWN := [
	{"id": &"rural", "name": "Rural", "kind": &"country", "width": 7.0, "main": true, "points": [Vector2(300, -300), Vector2(300, 300)]},
	{"id": &"main", "name": "Main", "kind": &"town", "width": 7.5, "main": true, "points": [Vector2(-300, 0), Vector2(300, 0)]},
	{"id": &"cross_n", "name": "Cross", "kind": &"town", "width": 7.0, "main": true, "points": [Vector2(0, 0), Vector2(0, -160)]},
	{"id": &"cross_s", "name": "Cross", "kind": &"town", "width": 7.0, "main": true, "points": [Vector2(0, 0), Vector2(0, 160)]},
	{"id": &"home", "name": "Home", "kind": &"town", "width": 5.5, "points": [Vector2(0, 160), Vector2(-160, 160)]},
	{"id": &"lane", "name": "Lane", "kind": &"town", "width": 5.5, "points": [Vector2(-80, 160), Vector2(-80, 260)]},
	{"id": &"skew", "name": "Skew", "kind": &"country", "width": 6.0, "points": [Vector2(300, 180), Vector2(380, 120), Vector2(520, 60)]},
]


static func town_net() -> RoadNetwork:
	return RoadNetwork.new(func(_x: float, _z: float) -> float: return 0.0, Callable(), TOWN)


static func plans() -> Array[JunctionPlan]:
	return [JunctionPlan.new(town_net()), TownPlan.new(ValleyLayout.new()).junctions]


func test_two_computers_get_the_same_plan() -> void:
	var a := TownPlan.new(ValleyLayout.new()).junctions
	var b := TownPlan.new(ValleyLayout.new()).junctions
	assert_eq(a.nodes.size(), b.nodes.size())
	for i in a.nodes.size():
		assert_eq(a.nodes[i].kind, b.nodes[i].kind)
		for k in a.nodes[i].arms.size():
			var x := a.nodes[i].arms[k]
			var y := b.nodes[i].arms[k]
			assert_eq([x.road, x.side, x.rule, x.stop, x.half], [y.road, y.side, y.rule, y.stop, y.half])


func test_kinds_fit_the_place() -> void:
	var p := JunctionPlan.new(town_net())
	var kinds := {}
	for n in p.nodes:
		kinds[Vector2i(n.pos.round())] = n.kind
	assert_eq(kinds.get(Vector2i(0, 0)), JunctionPlan.Kind.SIGNAL, "zwei große Ortsstraßen: Ampel")
	assert_eq(kinds.get(Vector2i(300, 0)), JunctionPlan.Kind.RING, "Ortsrand an der Landstraße: Kreisverkehr")
	assert_eq(kinds.get(Vector2i(-80, 160)), JunctionPlan.Kind.RIGHT_FIRST, "Wohnstraßen: rechts vor links")
	assert_eq(kinds.get(Vector2i(300, 180)), JunctionPlan.Kind.PRIORITY, "Landstraße: Vorfahrtstraße")


func test_every_arm_has_one_clear_rule() -> void:
	for p in plans():
		for n in p.nodes:
			var majors := 0
			for a in n.arms:
				match n.kind:
					JunctionPlan.Kind.PRIORITY:
						assert_eq(a.host, a.rule == JunctionPlan.Rule.MAJOR, "nur die Hauptstraße hat Vorfahrt")
						majors += int(a.host)
					JunctionPlan.Kind.RING:
						assert_eq(a.rule, JunctionPlan.Rule.YIELD, "wer hineinfährt, wartet")
					JunctionPlan.Kind.RIGHT_FIRST, JunctionPlan.Kind.LINK:
						assert_eq(a.rule, JunctionPlan.Rule.FREE)
			if n.kind == JunctionPlan.Kind.PRIORITY:
				assert_between(majors, 1, 2)
				assert_gt(n.arms.size(), majors, "jemand muss warten")


func test_width_changes_softly() -> void:
	for p in plans():
		for ri in p.net.roads.size():
			var ring := []
			for z: Dictionary in p.net.roads[ri].wide:
				if z.has("ring"):
					ring.append(z.s)
			var s := 0.0
			var last := p.half_width(ri, 0.0, 1)
			while s < p.net.roads[ri].length:
				s += 0.5
				var h := p.half_width(ri, s, 1)
				if not ring.any(func(r: float) -> bool: return absf(r - s) < 24.0):
					assert_lt(absf(h - last), 0.12, "Verziehung bei %s s=%.0f" % [p.net.roads[ri].id, s])
				last = h


func test_corners_touch_both_edges() -> void:
	for p in plans():
		for n in p.nodes:
			for f in n.fillets:
				for e: Array in [[f.a, f.path[0], f.path[-1]], [f.b, f.path[0], f.path[-1]]]:
					var a := n.arms[e[0]]
					var best := INF
					for q: Vector2 in [e[1], e[2]]:
						var hit := p.net.nearest_on(a.road, q)
						best = minf(best, absf(hit.dist - p.net.half_at(a.road, hit.s)))
					assert_lt(best, 0.12, "Ecke an Kreuzung %d liegt am Fahrbahnrand" % n.id)


func test_pockets_come_in_pairs_with_arrows() -> void:
	for p in plans():
		for n in p.nodes:
			var hosts := n.arms.filter(func(a: JunctionPlan.Arm) -> bool: return a.host and a.store > 0.0)
			assert_ne(hosts.size(), 1, "die Fahrbahn springt nicht")
			if hosts.is_empty():
				continue
			var arrows := 0
			for l in p.lines(hosts[0].road):
				arrows += int(l.kind == JunctionPlan.Line.ARROW)
			assert_gt(arrows, 1, "Pfeile auf der Abbiegespur")


func test_lines_stay_on_the_road_and_off_the_junction() -> void:
	for p in plans():
		for ri in p.net.roads.size():
			for l in p.lines(ri):
				var pts: PackedVector2Array = l.path if l.has("path") else l.shape
				for q in pts:
					assert_between(q.x, -0.6, p.net.roads[ri].length + 0.6)
					assert_lt(absf(q.y), p.net.half_at(ri, q.x) + 0.6, "Linie auf der Fahrbahn")
				if l.kind != JunctionPlan.Line.CENTER:
					continue
				for e: Array in p.marks(ri):
					var n: JunctionPlan.Crossing = e[1]
					if n.kind != JunctionPlan.Kind.SIGNAL:
						continue
					for q in pts:
						assert_gt(absf(q.x - float(e[0])), 4.0, "keine Mittellinie über die Ampelkreuzung")


func test_limits_make_sense() -> void:
	var p := JunctionPlan.new(town_net())
	assert_eq(p.limit_at(1, 200.0), 50, "Hauptstraße im Ort")
	assert_eq(p.limit_at(0, 100.0), 70, "Landstraße")
	assert_eq(p.limit_at(4, 60.0), 30, "Wohnstraße")
	for q in plans():
		for ri in q.net.roads.size():
			var to := 0.0
			for z: Dictionary in q.zones[ri]:
				assert_almost_eq(float(z.from), to, 0.01, "Zonen schließen aneinander an")
				to = z.to
			assert_almost_eq(to, q.net.roads[ri].length, 0.01)
