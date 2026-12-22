extends GutTest
## Stromfeier in der Welt: freie Plätze auf der echten Karte, Stand der Feier aus der Simulation, alle Modelle da.

const MODELS: Array[StringName] = [&"tp_stage", &"tp_switch", &"tp_lever", &"tp_lamp", &"tp_lectern", &"tp_banner", &"tp_drape", &"tp_rope",
	&"tp_pennant", &"tp_tophat", &"tp_chain", &"tp_board", &"tp_speaker", &"tp_cake", &"tp_flag"]

var town: TownPlan
var plan: TownPartyPlan


func before_all() -> void:
	town = TownPlan.new(ValleyLayout.new())
	var spots := DecorSpots.new(town, NaturePlan.new(town.layout, town))
	CityPlan.new(spots)                        # belegt den Platz wie im Spiel
	plan = TownPartyPlan.new(spots)


func test_all_models_exist() -> void:
	for m in MODELS:
		assert_true(ModelShelf.has("town_power.glb", m), m)


func test_the_square_has_room_for_stage_and_audience() -> void:
	assert_true(plan.has_square)
	var hall := Vector2(plan.hall.origin.x, plan.hall.origin.z)
	var at := Vector2(plan.stage.origin.x, plan.stage.origin.z)
	assert_between(at.distance_to(hall), 12.0, 32.0, "vor dem Rathaus")
	assert_eq(plan.crowd.size(), 10)
	for xf in plan.crowd:
		var p := Vector2(xf.origin.x, xf.origin.z)
		assert_false(town.layout.roads.on_road(p.x, p.y, 0.4), "niemand steht auf der Straße")
		assert_false(town.lots.any(func(l: Dictionary) -> bool: return TownPlan.footprint(l).has_point(p)), "niemand steht im Haus")
		var to := (plan.stage.origin - xf.origin).normalized()
		assert_gt((-xf.basis.z).dot(to), 0.7, "alle schauen zur Bühne")


func test_audience_leaves_the_aisle_and_each_other_free() -> void:
	for i in plan.crowd.size():
		var q := plan.stage.affine_inverse() * plan.crowd[i].origin
		assert_gt(absf(q.x), 0.8, "Gang zur Treppe")
		assert_lt(q.z, -TownPartyPlan.STAGE.z * 0.5 - TownPartyPlan.STEPS)
		for k in i:
			assert_gt(plan.crowd[i].origin.distance_to(plan.crowd[k].origin), 0.75)


func test_banners_hang_beside_the_road() -> void:
	assert_gt(plan.banners.size(), 8)
	for xf in plan.banners:
		var tip := xf * Vector3(0.8, 0.0, 0.0)
		assert_false(town.layout.roads.on_road(tip.x, tip.z, 0.1), "Tuch über der Fahrbahn bei %s" % tip)


func test_ropes_leave_headroom() -> void:
	assert_gt(plan.ropes.size(), 1)
	for r in plan.ropes + plan.arch_ropes:
		var low := TownPartyPlan.rope_at(r, 0.5)
		assert_gt(low.y - 0.35 - town.layout.height(low.x, low.z), 1.95)


func test_board_stands_at_the_substation_off_the_road() -> void:
	assert_true(plan.has_board)
	assert_false(town.layout.roads.on_road(plan.board.origin.x, plan.board.origin.z, 1.0))


func test_phase_follows_the_market() -> void:
	var m := PowerMarket.new(PowerMarketData.config())
	assert_eq(TownPower.phase_of(m, 10.0), TownPower.Phase.NONE)
	m.force_stage(PowerMarket.ALL_OF_IT, 10.0)
	assert_eq(TownPower.phase_of(m, 11.0), TownPower.Phase.WAITING)
	m.flip_switch(12.0)
	assert_eq(TownPower.phase_of(m, 12.5), TownPower.Phase.PARTY)
	assert_eq(TownPower.phase_of(m, 12.0 + TownPower.PARTY_H + 0.1), TownPower.Phase.STATUE)
	var copy := PowerMarket.new(PowerMarketData.config())
	copy.load_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
	assert_eq(TownPower.phase_of(copy, 20.0), TownPower.Phase.STATUE, "nach dem Laden steht das Denkmal")


func test_crowd_holds_flags_and_the_mayor_wears_hat_and_chain() -> void:
	var c := PartyCrowd.new(plan.crowd, plan.stage, Palette.mat(Color.CORAL))
	add_child_autofree(c)
	c._enter()
	assert_eq(c._people.size(), plan.crowd.size() + 1)
	assert_eq(c._flags.size(), 5)
	for cheer in [false, true]:
		c.cheering = cheer
		c._near = true
		for i in c._people.size():
			c._act(i, 0.1)
		for i: int in c._flags:
			var m: BlobModel = c._people[i]
			var stick: Vector3 = (c._flags[i] as Node3D).transform * Vector3(0.0, 0.1, 0.0)
			var hand := m.arms[0].transform * m.arms[0].hand.origin
			assert_lt(stick.distance_to(hand), 0.2, "Hand am Stock")
	var mayor: BlobModel = c._people.back()
	assert_not_null(mayor.pivot.find_child("tp_tophat*", true, false))
	assert_not_null(mayor.pivot.find_child("tp_chain*", true, false))
	c._leave()
	assert_eq(c._people.size(), 0)


## Die Teilchen tragen Startwerte in der Matrix: Wandert ihr Node mit, sieht man kein Feuerwerk.
func test_fireworks_particles_stay_in_world_space() -> void:
	var show := Fireworks.new(5.0, [Color.CORAL, Color.GOLD] as Array[Color])
	add_child_autofree(show)
	show.global_transform = plan.hall * Transform3D(Basis(), Vector3(0.0, 12.0, 0.0))
	assert_ne(show.global_transform, Transform3D())
	for p: FxParticles in show._pools + [show._trails]:
		assert_eq(p.global_transform, Transform3D(), "Vorrat steht im Weltursprung")
