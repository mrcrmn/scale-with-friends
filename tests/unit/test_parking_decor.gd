extends GutTest
## Parkplätze auf den Höfen (ParkingPlan): Reihen nur, wo Platz ist, Autos in ihren Linien, immer gleich.

var town: TownPlan
var spots: DecorSpots
var plan: ParkingPlan


func before_all() -> void:
	var layout := ValleyLayout.new()
	town = TownPlan.new(layout)
	spots = DecorSpots.new(town, NaturePlan.new(layout, town))
	plan = ParkingPlan.new(spots)


func _box(row: Dictionary, i: int) -> Rect2:
	var size := ParkingPlan.BAY if Vector2(row.out).x == 0.0 else Vector2(ParkingPlan.BAY.y, ParkingPlan.BAY.x)
	return Rect2(ParkingPlan.bay(row, i) - size * 0.5, size)


func test_there_are_rows_with_parked_cars() -> void:
	assert_gt(plan.rows.size(), 3, "Reihen")
	assert_between(plan.cars.size(), 10, 60, "Autos")
	assert_eq(plan.notes.size(), plan.rows.size(), "je Reihe ein beschrifteter Platz")
	for row in plan.rows:
		assert_between(int(row.count), ParkingPlan.FEWEST, ParkingPlan.MOST)


func test_bays_lie_on_paving_and_keep_doors_roads_and_buildings_free() -> void:
	var keep := IndustryPlan.keep_clear(town)
	for row in plan.rows:
		for i: int in row.count:
			var box := _box(row, i)
			assert_true(ValleyLayout.PAVED.any(func(e: Array) -> bool: return (e[0] as Rect2).encloses(box)), "%s liegt im Gras" % box)
			for r in keep + TownPlan.RESERVED:
				assert_false(r.intersects(box), "%s versperrt %s" % [box, r])
			for lot in town.lots:
				assert_false(TownPlan.footprint(lot).intersects(box), "%s steckt in %s" % [box, lot.id])
			for p: Vector2 in [box.position, box.end, Vector2(box.position.x, box.end.y), Vector2(box.end.x, box.position.y), box.get_center()]:
				assert_false(town.layout.roads.on_road(p.x, p.y, 1.0), "%s ragt in die Straße" % p)


func test_harbor_bays_end_at_the_quay_wall() -> void:
	var b: Dictionary = ValleyLayout.BASIN
	var quay := Rect2(b.center - b.half, b.half * 2.0).grow(float(b.edge))
	for row in plan.rows:
		for i: int in row.count:
			assert_false(quay.intersects(_box(row, i)), "Platz %d bei %s steckt in der Kaimauer" % [i, row.at])


func test_rows_do_not_overlap() -> void:
	var boxes: Array[Rect2] = []
	for row in plan.rows:
		for i: int in row.count:
			var box := _box(row, i).grow(-0.01)
			for other in boxes:
				assert_false(other.intersects(box), "%s liegt auf %s" % [box, other])
			boxes.append(box)


func test_cars_stay_within_their_lines() -> void:
	for car in plan.cars:
		var data: CarData = car.data
		var hit := false
		for row in plan.rows:
			for i: int in row.count:
				# vorn und hinten darf ein langer Kombi ein Stück überstehen
				var out: Vector2 = Vector2(row.out).abs()
				var box := _box(row, i).grow_individual(out.x * 0.5, out.y * 0.5, out.x * 0.5, out.y * 0.5)
				if not box.has_point(Vector2(car.xf.origin.x, car.xf.origin.z)):
					continue
				hit = true
				for x: float in [-0.5, 0.5]:
					for z: float in [data.span.x, data.span.y]:
						var p: Vector3 = car.xf * Vector3(x * data.width, 0, z)
						assert_true(box.has_point(Vector2(p.x, p.z)), "%s ragt über die Linie" % data.id)
		assert_true(hit, "%s steht neben den Plätzen" % data.id)


func test_same_map_gives_the_same_cars() -> void:
	var layout := ValleyLayout.new()
	var same := TownPlan.new(layout)
	var again := ParkingPlan.new(DecorSpots.new(same, NaturePlan.new(layout, same)))
	assert_eq(again.cars.size(), plan.cars.size())
	for i in mini(again.cars.size(), plan.cars.size()):
		assert_eq([again.cars[i].type, again.cars[i].seed, again.cars[i].xf], [plan.cars[i].type, plan.cars[i].seed, plan.cars[i].xf])


func test_drawing_builds_every_car() -> void:
	var node := ParkingDecor.new(DecorSpots.new(town))
	add_child_autofree(node)
	var parked := node.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("Parkend"))
	assert_eq(parked.size(), node.plan.cars.size())
