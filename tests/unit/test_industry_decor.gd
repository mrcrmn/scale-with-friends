extends GutTest
## Deko für Gewerbe, Industrie und Hafen: Dateien, Bauteile und Budgets der Modelle, und der Plan, was wo
## steht (IndustryPlan) – überall frei, immer gleich, in allen drei Zonen und am Kai.

const MOVING := {
	"gabelstapler": ["WheelFL", "WheelFR", "WheelRL", "WheelRR", "SteeringWheel", "Beacon", "Mast", "Mast/MastInner", "Mast/MastInner/Fork"],
	"hubwagen": ["Forks", "RollerL", "RollerR", "Steer", "Steer/Handle"],
	"sackkarre": ["Wheels"],
}

var town: TownPlan
var nature: NaturePlan
var plan: IndustryPlan


func before_all() -> void:
	var layout := ValleyLayout.new()
	town = TownPlan.new(layout)
	nature = NaturePlan.new(layout, town)
	plan = IndustryPlan.new(DecorSpots.new(town, nature))


func _tris(mi: MeshInstance3D) -> int:
	var n := 0
	for part in ModelLib.meshes(mi):
		n += part.mesh.get_faces().size() / 3
	return n


func test_every_planned_model_exists_and_has_a_size() -> void:
	for it in plan.items:
		assert_true(ModelShelf.has(it.file, it.model), "%s fehlt in %s" % [it.model, it.file])
	for group: StringName in IndustryPlan.GROUPS:
		for part: Array in IndustryPlan.GROUPS[group]:
			assert_true(IndustryPlan.SIZES.has(part[0]), "%s ohne Maß" % part[0])


func test_sizes_match_the_models() -> void:
	for model: StringName in IndustryPlan.SIZES:
		var mi := ModelShelf.take(IndustryPlan.FILES.get(model, IndustryPlan.DECOR), model)
		assert_not_null(mi, String(model))
		if mi == null:
			continue
		var box := mi.get_aabb()
		var size: Vector3 = IndustryPlan.SIZES[model]
		assert_lt(box.size.x, size.x + 0.25, "%s breiter als geplant" % model)
		assert_lt(box.size.z, size.z + 0.45, "%s tiefer als geplant" % model)
		mi.free()


func test_triangle_budgets() -> void:
	for file: String in [IndustryPlan.DECOR, IndustryPlan.LOGISTICS]:
		for model: StringName in ModelShelf.names(file):
			var mi := ModelShelf.take(file, model)
			var n := _tris(mi)
			assert_gt(n, 40, "%s ist leer" % model)
			assert_lt(n, 8000 if file == IndustryPlan.LOGISTICS else 2500, "%s: %d Dreiecke" % [model, n])
			mi.free()


func test_vehicles_have_moving_parts_at_their_joints() -> void:
	for model: String in MOVING:
		var mi := ModelShelf.take(IndustryPlan.LOGISTICS, StringName(model))
		for path: String in MOVING[model]:
			assert_not_null(mi.get_node_or_null(path), "%s ohne %s" % [model, path])
		mi.free()
	var truck := ModelShelf.take(IndustryPlan.LOGISTICS, &"gabelstapler")
	# Rad dreht um seine Mitte: der Ursprung liegt auf halber Radhöhe
	var wheel := truck.get_node("WheelFL") as MeshInstance3D
	assert_almost_eq(wheel.get_aabb().get_center().y, 0.0, 0.01)
	assert_almost_eq(wheel.position.y, wheel.get_aabb().size.y * 0.5, 0.02)
	truck.free()


func test_plan_is_the_same_everywhere() -> void:
	var again := IndustryPlan.new(DecorSpots.new(town, nature))
	assert_eq(again.items.size(), plan.items.size())
	for i in plan.items.size():
		assert_eq(again.items[i].model, plan.items[i].model)
		assert_eq(again.items[i].xf, plan.items[i].xf)
		assert_eq(again.items[i].tint, plan.items[i].tint)


func test_all_zones_and_the_quay_are_served() -> void:
	for zone in IndustryPlan.ZONES:
		var f := town.layout.flat(zone)
		var box := Rect2(Vector2(f.center) - Vector2(f.half), Vector2(f.half) * 2.0).grow(20.0)
		var groups := {}
		for it in plan.items:
			if it.group not in [&"quay", &"water"] and box.has_point(Vector2(it.xf.origin.x, it.xf.origin.z)):
				groups[it.group] = true
		assert_gt(groups.size(), 3, "%s: nur %s" % [zone, groups.keys()])
		assert_true(groups.has(&"site"), "%s ohne Baustelle" % zone)
	assert_gt(plan.in_group(&"quay").size(), 10)
	assert_gt(plan.in_group(&"water").size(), 5)
	assert_gt(plan.texts.size(), 15)


func test_roads_and_hall_doors_stay_free() -> void:
	var fresh := DecorSpots.new(town, nature)
	for it in plan.items:
		if it.group in [&"quay", &"water"] or not IndustryPlan.SIZES.has(it.model):
			continue
		for c in IndustryPlan.circles(IndustryPlan.SIZES[it.model], it.xf):
			assert_false(town.layout.roads.on_road(c.x, c.y, c.z + 0.9), "%s auf der Straße bei %s" % [it.model, it.xf.origin])
			assert_true(fresh.is_free(Vector2(c.x, c.y), c.z, 0.9, 0.0), "%s steht im Weg bei %s" % [it.model, it.xf.origin])
	for lot in town.lots:
		if lot.kind not in [&"warehouse", &"factory"]:
			continue
		var n := TownPlan.front(lot)
		var r := Vector2(-n.y, n.x)
		for reach: float in [1.0, 4.0, 8.0]:
			var gate: Vector2 = Vector2(lot.pos) + n * (float(lot.size.y) * 0.5 + reach)
			for it in plan.items:
				var d := Vector2(it.xf.origin.x, it.xf.origin.z) - gate
				assert_false(absf(d.dot(r)) < 3.2 and absf(d.dot(n)) < 1.0, "%s vor dem Tor von %s" % [it.model, lot.id])


func test_everything_stands_on_the_ground() -> void:
	for it in plan.items:
		if it.group in [&"quay", &"water"] or not is_zero_approx(IndustryPlan.LIFT.get(it.model, 0.0)):
			continue
		var h := town.layout.height(it.xf.origin.x, it.xf.origin.z)
		var over: float = it.xf.origin.y - h
		assert_between(over, -0.12, 1.01, "%s schwebt oder versinkt bei %s" % [it.model, it.xf.origin])


func test_groups_are_placed_whole_or_not_at_all() -> void:
	var before := plan.items.size()
	# Mitten auf der Straße ist kein Platz
	var p := town.layout.roads.point_at(0, 40.0)
	assert_eq(plan.place(&"pallets", IndustryPlan.GROUPS[&"pallets"], p, Vector2(0, 1)).size(), 0)
	assert_eq(plan.items.size(), before)


func test_a_group_is_drawn_as_one_mesh() -> void:
	var count := 0
	for cluster: Array in plan.clusters():
		count += cluster.size()
	assert_eq(count, plan.items.filter(func(it: Dictionary) -> bool: return not it.floats).size(), "jedes Teil in genau einer Gruppe")
	var drums: Array = plan.clusters().filter(func(c: Array) -> bool: return c[0].group == &"drums")[0]
	var origin: Vector3 = drums[0].xf.origin
	var mesh := MergedMesh.build(drums, origin)
	assert_eq(mesh.get_surface_count(), 1, "matte Farben teilen sich ein Material")
	assert_lt(mesh.get_aabb().get_longest_axis_size(), 4.0, "liegt am eigenen Ursprung")
	assert_almost_eq(mesh.get_aabb().position.y + origin.y, town.layout.height(origin.x, origin.z), 0.1)
	MergedMesh.forget()
