extends GutTest
## Verkehrszeichen: Regeln, Richtung, Abstand und Platz.

static var _plan: SignPlan


static func plan() -> SignPlan:
	if _plan == null:
		var town := TownPlan.new(ValleyLayout.new())
		_plan = SignPlan.new(town, Places.new(town.layout, town).signed())
	return _plan


func after_all() -> void:
	_plan = null


func test_every_approach_has_exactly_one_priority_sign() -> void:
	var p := plan()
	for n in p.plan.nodes:
		if n.kind == JunctionPlan.Kind.LINK:
			continue
		for i in n.arms.size():
			var found := p.posts.filter(func(q: SignPlan.Post) -> bool:
				return q.node == n.id and q.arm == i and q.travel == -n.arms[i].side and q.plates.any(func(f: StringName) -> bool: return f in SignPlan.PRIORITY))
			assert_eq(found.size(), 1, "Kreuzung %d Arm %d" % [n.id, i])
			if found.size() == 1:
				var a := n.arms[i]
				var want := {JunctionPlan.Rule.MAJOR: &"priority", JunctionPlan.Rule.YIELD: &"yield", JunctionPlan.Rule.STOP: &"stop", JunctionPlan.Rule.FREE: &"right_first"}
				assert_eq(found[0].plates[0], want[a.rule], "passt zur Vorfahrt")


func test_signs_face_their_driver_on_the_right() -> void:
	var p := plan()
	assert_gt(p.posts.size(), 30)
	for q in p.posts:
		var way := p.net.direction_at(q.road, q.s) * q.travel
		assert_gt(q.dir.dot(way), 0.99, "gilt für diese Fahrtrichtung")
		var right := Vector2(-way.y, way.x)
		var off := (q.pos - p.net.point_at(q.road, q.s)).dot(right)
		assert_between(off - p.net.half_at(q.road, q.s), 0.3, 3.2, "rechts neben der Fahrbahn")


func test_signs_never_stand_on_a_road_or_on_each_other() -> void:
	var p := plan()
	for q in p.posts:
		assert_false(p.net.on_road(q.pos.x, q.pos.y, 0.2), "%s bei %s steht auf der Straße" % [q.plates, q.pos])
		assert_lte(q.plates.size(), 2)
		for o in p.posts:
			if o != q:
				assert_gt(o.pos.distance_to(q.pos), 1.2, "%s und %s" % [q.plates, o.plates])
				if o.road == q.road and o.travel == q.travel and absf(o.s - q.s) < 60.0:
					for f in q.plates:
						assert_false(f in o.plates and f not in SignPlan.PRIORITY and q.text == o.text, "%s doppelt bei %s" % [f, q.pos])


func test_sidewalk_stays_passable() -> void:
	var p := plan()
	for q in p.posts:
		if p.net.roads[q.road].kind == RoadNetwork.TOWN:
			var out: float = p.net.nearest_on(q.road, q.pos).dist - p.net.half_at(q.road, q.s)
			assert_true(out < 0.6 or out > StreetPlan.WALK + 0.3, "am Bordstein oder hinter dem Gehweg, nie mittendrin")


func test_limit_signs_match_the_real_limit() -> void:
	var p := plan()
	for q in p.posts:
		for f in q.plates:
			if not f.begins_with("limit_") and f != &"zone_30":
				continue
			var v := int(String(f).get_slice("_", 1))
			var ahead := clampf(q.s + q.travel * 24.0, 0.0, p.net.roads[q.road].length)
			assert_eq(p.plan.limit_at(q.road, ahead), v, "%s bei %s" % [f, q.pos])


func test_grade_signs_carry_the_percent() -> void:
	var p := plan()
	for q in p.of(&"grade_up") + p.of(&"grade_down"):
		assert_true(q.text.ends_with("%"), q.text)
		assert_between(q.text.to_int(), 7, 20)


func test_same_signs_on_every_computer() -> void:
	var town := TownPlan.new(ValleyLayout.new())
	var b := SignPlan.new(town, Places.new(town.layout, town).signed())
	assert_eq(b.posts.size(), plan().posts.size())
	for i in b.posts.size():
		assert_eq([b.posts[i].plates, b.posts[i].pos], [plan().posts[i].plates, plan().posts[i].pos])


func test_jokes_are_rare() -> void:
	assert_lte(plan().of(&"joke").size(), 6)


func test_every_sign_has_a_model() -> void:
	var models: Node3D = autofree(ModelLib.scene(RoadSigns.FILE))
	var names := models.find_children("*", "MeshInstance3D", true, false).map(func(m: Node) -> String: return m.name)
	assert_gt(names.size(), 40)
	for q in plan().posts:
		if q.is_board():
			assert_has(names, "board_%s" % q.plates[0])
			continue
		for f in q.plates:
			if f != &"signal":
				assert_has(names, "sign_%s" % f)


func test_street_furniture_keeps_clear_of_signs() -> void:
	var p := plan()
	var street := StreetPlan.new(p.town, null, StreetPlan.SEED, p)
	for lamp in street.of_piece(&"lamp"):
		for q in p.posts:
			assert_gt(Vector2(lamp.pos.x, lamp.pos.z).distance_to(q.pos), 0.5, "Laterne und %s" % [q.plates])
