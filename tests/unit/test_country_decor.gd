extends GutTest
## Land und Landstraße: Modelle, Plan (frei, flach genug, überall gleich), Tiere und Roboter auf ihren Wegen.

var town: TownPlan
var nature: NaturePlan
var spots: DecorSpots
var plan: CountryPlan


func before_all() -> void:
	var layout := ValleyLayout.new()
	town = TownPlan.new(layout)
	nature = NaturePlan.new(layout, town)
	spots = DecorSpots.new(town, nature)
	plan = CountryPlan.new(spots)


func _tris(mi: MeshInstance3D) -> int:
	var n := 0
	for part in ModelLib.meshes(mi):
		n += part.mesh.get_faces().size() / 3
	return n


func test_every_part_exists_in_its_file() -> void:
	var dice := RandomNumberGenerator.new()
	for id: StringName in CountryPlan.SCENES:
		var parts: Array[Dictionary] = plan.call("_" + id, dice)
		assert_gt(parts.size(), 1, "%s ist leer" % id)
		for part in parts:
			assert_true(ModelShelf.has(part.get("file", CountryPlan.DECOR), part.model), "%s: %s fehlt" % [id, part.model])
			assert_true(CountryPlan.SIZES.has(part.model) or CountryPlan.RUNS.has(part.model), "%s ohne Maß" % part.model)
	for model: StringName in CountryPlan.JOINTS:
		for joint: Array in CountryPlan.JOINTS[model]:
			assert_true(ModelShelf.has(CountryPlan.DECOR, joint[0]), "%s fehlt" % joint[0])


func test_scenes_are_listed_once() -> void:
	assert_eq(CountryPlan.ORDER.size(), CountryPlan.SCENES.size())
	for id: StringName in CountryPlan.SCENES:
		assert_has(CountryPlan.ORDER, id)
		assert_true(plan.has_method("_" + id), "%s hat keine Teile" % id)


func test_sizes_match_the_models() -> void:
	for model: StringName in CountryPlan.SIZES:
		var file := CountryPlan.INDUSTRY if model == &"cable_drum" else CountryPlan.DECOR
		var mi := ModelShelf.take(file, model)
		assert_not_null(mi, String(model))
		if mi == null:
			continue
		var box := mi.get_aabb()
		var size: Vector3 = CountryPlan.SIZES[model]
		assert_lt(absf(box.end.y - size.y), 2.2, "%s: Höhe passt nicht" % model)
		assert_lt(size.x, box.size.x + 0.25, "%s schmaler als geplant" % model)
		assert_lt(size.z, box.size.z + 0.25, "%s flacher als geplant" % model)
		mi.free()


func test_triangle_budgets() -> void:
	for model: StringName in ModelShelf.names(CountryPlan.DECOR):
		var mi := ModelShelf.take(CountryPlan.DECOR, model)
		var n := _tris(mi)
		assert_gt(n, 60, "%s ist leer" % model)
		assert_lt(n, 8000, "%s: %d Dreiecke" % [model, n])
		mi.free()


func test_plan_is_the_same_everywhere() -> void:
	var again := CountryPlan.new(DecorSpots.new(town, nature))
	assert_eq(again.scenes.size(), plan.scenes.size())
	assert_eq(again.items.size(), plan.items.size())
	for i in plan.items.size():
		assert_eq(again.items[i].model, plan.items[i].model)
		assert_eq(again.items[i].xf, plan.items[i].xf)
	for i in plan.herds.size():
		for k: int in plan.herds[i].animals.size():
			assert_eq(again.herds[i].animals[k].track.points, plan.herds[i].animals[k].track.points)


func test_enough_scenes_with_room_between_them() -> void:
	assert_gte(plan.scenes.size(), CountryPlan.LEAST - 2)
	for i in plan.scenes.size():
		for k in i:
			assert_gt((plan.scenes[i].pos as Vector2).distance_to(plan.scenes[k].pos), CountryPlan.GAP.x * 0.75)


func test_roads_water_and_lots_stay_clear() -> void:
	var layout := town.layout
	for it in plan.items:
		if CountryPlan.RUNS.has(it.model):
			var half: float = CountryPlan.RUNS[it.model].x * 0.5
			for x: float in [-half, 0.0, half]:
				_clear(layout, it, CountryPlan.local_of(it.xf, Vector3(x, 0, 0)), 0.3)
		else:
			for c in IndustryPlan.circles(CountryPlan.SIZES[it.model], it.xf):
				_clear(layout, it, Vector2(c.x, c.y), minf(c.z, 1.2))


func test_nothing_beside_bridges_tunnels_and_banks() -> void:
	var roads := town.layout.roads
	var ends: Array[Vector3] = []
	for ri in roads.roads.size():
		for sp: Dictionary in roads.roads[ri].spans:
			for s in range(int(sp.from), int(sp.to) + 1, 4):
				var p := roads.point_at(ri, s)
				ends.append(Vector3(p.x, p.y, roads.roads[ri].half))
	assert_gt(ends.size(), 20, "Karte ohne Brücken und Tunnel?")
	for s in plan.scenes:
		for c in ends:
			assert_gt((s.pos as Vector2).distance_to(Vector2(c.x, c.y)), c.z + 30.0, "%s an Brücke oder Tunnel" % s.id)
	for it in plan.items:
		var p := Vector2(it.xf.origin.x, it.xf.origin.z)
		for c in ends:
			assert_gt(p.distance_to(Vector2(c.x, c.y)), c.z + 12.0, "%s an Brücke oder Tunnel" % it.model)
		for dir: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var step := town.layout.height(p.x + dir.x * 3.0, p.y + dir.y * 3.0) - town.layout.height(p.x, p.y)
			assert_lt(absf(step), 1.9, "%s an einer steilen Böschung" % it.model)


## In der Welt suchen die anderen Gruppen zuerst; ihre Schauplätze bleiben frei und werden nicht wiederholt.
func test_leaves_room_for_the_outdoor_scenes() -> void:
	var free := DecorSpots.new(town, nature, StreetPlan.new(town))
	var outdoor := OutdoorPlan.new(free)
	var land := CountryPlan.new(free)
	assert_gt(outdoor.scenes.size(), 8)
	assert_gte(land.scenes.size(), CountryPlan.LEAST)
	for s in land.scenes:
		for o in outdoor.scenes:
			assert_ne(s.id, o.id)
			assert_gt((s.pos as Vector2).distance_to(o.pos), float(o.radius) + minf(s.half.x, s.half.y), "%s steht in %s" % [s.id, o.id])


func test_roadside_pieces_keep_clear_of_posts_and_rails() -> void:
	var taken: Array[Vector2] = []
	for it in StreetPlan.new(town).items:
		if it.kind in [&"delineator", &"guardrail", &"lamp"]:
			var at: Vector3 = it.xf.origin if it.has("xf") else it.pos
			taken.append(Vector2(at.x, at.z))
	assert_gt(taken.size(), 50)
	for it in plan.items:
		if it.model in [&"km_stone", &"emergency_phone", &"speed_camera"]:
			for p in taken:
				assert_gt(p.distance_to(Vector2(it.xf.origin.x, it.xf.origin.z)), 1.4, "%s an Pfosten oder Leitplanke" % it.model)


func _clear(layout: ValleyLayout, it: Dictionary, p: Vector2, radius: float) -> void:
	assert_false(layout.roads.on_road(p.x, p.y, radius + 0.4), "%s auf der Fahrbahn (%s)" % [it.model, p])
	assert_gt(layout.height(p.x, p.y), ValleyLayout.WATER_LEVEL, "%s im Wasser" % it.model)
	for lot in town.lots:
		assert_false(TownPlan.footprint(lot).has_point(p), "%s in einem Haus" % it.model)


func test_everything_stands_on_the_ground() -> void:
	for it in plan.items:
		if it.model == &"drone_crashed" or it.xf.basis.y.y < 0.5:   # im Baum bzw. umgekippt
			continue
		var h := plan.ground_at(Vector2(it.xf.origin.x, it.xf.origin.z))
		assert_between(it.xf.origin.y - h, -CountryPlan.SINK - 0.01, 0.12, "%s schwebt oder steckt" % it.model)


func test_animals_stay_in_their_paddock_and_never_jump() -> void:
	var one := CountryPlan.new(DecorSpots.new(town, nature), 41, [&"pasture", &"sheep"])
	assert_eq(one.herds.size(), one.scenes.size())
	for i in one.herds.size():
		var herd := one.herds[i]
		var s := one.scenes[i]
		assert_gt(herd.animals.size(), 2, "%s ohne Tiere" % herd.kind)
		var half: Vector2 = Vector2(9.0, 6.0) if herd.kind == &"cow" else Vector2(7.5, 4.5)
		for a: Dictionary in herd.animals:
			var last := CountryLife.beast_at(herd.kind, a, CountryLife.DAY - 0.25)
			for step in 1200:
				var now := CountryLife.beast_at(herd.kind, a, step * 0.25)
				var p: Vector3 = now.xf.origin
				assert_lt(p.distance_to(last.xf.origin), 0.35)
				var home := (Vector2(p.x, p.z) - Vector2(s.pos)).rotated(s.yaw)
				if absf(home.x) > half.x - 0.5 or absf(home.y) > half.y - 0.5:
					fail_test("%s läuft durch den Zaun (%s)" % [herd.kind, home])
					return
				last = now


func test_robot_keeps_to_its_track() -> void:
	var one := CountryPlan.new(DecorSpots.new(town, nature), 41, [&"robots"])
	assert_eq(one.scenes.size(), 1)
	var before := DecorSpots.new(town, nature)
	var rover: Dictionary = one.movers.filter(func(m: Dictionary) -> bool: return m.kind == &"rover")[0]
	for i in 200:
		var xf := CountryLife.rover_at(rover.track, i / 200.0, rover.stops)
		var home := (Vector2(xf.origin.x, xf.origin.z) - Vector2(one.scenes[0].pos)).rotated(one.scenes[0].yaw)
		var r := (home / CountryPlan.TRACK).length()
		assert_between(r, 0.85, 1.16)
		assert_false(before.is_taken(Vector2(xf.origin.x, xf.origin.z), 0.4), "Baum oder Kaktus auf der Teststrecke")


func test_texts_fit_and_face_outwards() -> void:
	assert_gt(plan.texts.size(), 8)
	for t in plan.texts:
		assert_between(t.size, 6, 200)
		assert_almost_eq((t.xf as Transform3D).basis.determinant(), 1.0, 0.01)


## Jede Schrift liegt dicht vor ihrer Fläche: ein Strahl von vorn trifft das Brett gleich hinter ihr.
func test_texts_sit_on_their_surface() -> void:
	var meshes := {}
	var plans: Array[CountryPlan] = [plan]
	for id: StringName in CountryPlan.ORDER:
		if plan.first(id).is_empty():
			plans.append(CountryPlan.new(DecorSpots.new(town, nature), 41, [id]))
			assert_eq(plans[-1].scenes.size(), 1, "%s findet keinen Platz" % id)
	for one in plans:
		for t in one.texts:
			var xf: Transform3D = t.xf
			var from := xf * Vector3(0.01, 0.03, 0.25)      # knapp neben der Mitte: dort liegt oft eine Fuge
			var best := INF
			var on := ""
			for it in one.items:
				if (it.xf.origin as Vector3).distance_to(from) > 6.0:
					continue
				if not meshes.has(it.model):
					var mi := ModelShelf.take(it.file, it.model)
					meshes[it.model] = mi.mesh.generate_triangle_mesh()
					mi.free()
				var home: Transform3D = it.xf.affine_inverse()
				var hit: Dictionary = (meshes[it.model] as TriangleMesh).intersect_segment(home * from, home * (xf * Vector3(0.01, 0.03, -0.25)))
				if hit and from.distance_to(it.xf * hit.position) < best:
					best = from.distance_to(it.xf * hit.position)
					on = it.model
			assert_between(best, 0.2505, 0.272, "„%s“ sitzt nicht auf %s" % [String(t.text).replace("\n", " "), on])


func test_decor_builds_and_cleans_up() -> void:
	var decor := CountryDecor.new(DecorSpots.new(town, nature))
	add_child_autofree(decor)
	assert_not_null(decor.life)
	var texts := decor.get_children().filter(func(n: Node) -> bool: return n is Label3D)
	assert_eq(texts.size(), decor.plan.texts.size())
	assert_eq(decor.life.seconds(), CountryLife.DAY * 0.5)
	decor.life._step(0.1)


func test_speed_camera_flashes_only_for_speeders() -> void:
	var decor := CountryDecor.new(DecorSpots.new(town, nature))
	add_child_autofree(decor)
	if decor.plan.cameras.is_empty():
		pass_test("keine lange Gerade auf dieser Karte")
		return
	var car := Node3D.new()
	car.add_to_group("vehicles")
	add_child_autofree(car)
	var trap: Vector3 = decor.plan.cameras[0].pos
	for speed: float in [12.0, 25.0]:
		decor.life._seen.clear()
		decor.life._flash.light_energy = 0.0
		car.global_position = trap + Vector3(4.0, 0, 0)
		decor.life._watch(0.1)
		car.global_position += Vector3(0, 0, speed * 0.1)
		decor.life._watch(0.1)
		assert_eq(decor.life._flash.light_energy > 0.0, speed > CountryLife.TRAP_SPEED, "%s m/s" % speed)


func test_blinking_leaves_the_materials_as_they_were() -> void:
	var before := ModelLib.material(&"land_beacon").emission_energy_multiplier
	var decor := CountryDecor.new(DecorSpots.new(town, nature))
	add_child(decor)
	decor.life._step(1.5)
	decor.free()
	assert_eq(ModelLib.material(&"land_beacon").emission_energy_multiplier, before)


## Die Körper der Tiere standen im ersten Tick im Ursprung: Beim Laden flog die Ware aus der Garage.
func test_nothing_in_the_garage_is_pushed_when_the_animals_appear() -> void:
	var crate := RigidBody3D.new()
	crate.gravity_scale = 0.0
	var col := CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	crate.add_child(col)
	crate.collision_mask = 0xffff
	crate.position = Vector3(0.6, 0.4, 0.4)
	add_child_autofree(crate)
	var life := CountryLife.new(plan)
	add_child_autofree(life)
	await wait_physics_frames(5)
	assert_almost_eq(crate.position, Vector3(0.6, 0.4, 0.4), Vector3.ONE * 0.01)
