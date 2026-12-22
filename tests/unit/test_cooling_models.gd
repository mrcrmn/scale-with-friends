extends GutTest
## Modelle aus cooling.glb: alles da, Teile zum Drehen und Leuchten, Dreiecke im Budget; dazu die
## Plätze für Kühlturm und Kaltwassersatz im Industriegebiet.

const FILE := "cooling.glb"
const BUDGET := {
	&"fan_gale": 5500, &"ac_portable": 5000, &"ac_inverter": 5000, &"ac_industrial": 9000, &"ac_row": 6800,
	&"karton_gale": 1500, &"karton_portable": 1500, &"karton_inverter": 1500, &"karton_industrial": 1500, &"karton_row": 1500,
	&"coolant_manifold": 5000, &"coolant_hoses": 1000, &"coolant_pump": 8000, &"immersion_tank": 8500, &"chiller": 8000, &"cooling_tower": 8500,
}
const ROTORS := {&"fan_gale": 1, &"ac_portable": 0, &"ac_inverter": 0, &"ac_industrial": 2, &"ac_row": 4, &"chiller": 3, &"cooling_tower": 1}


func test_dreiecke_im_budget() -> void:
	for id: StringName in BUDGET:
		var model: Node3D = autofree(ModelShelf.take(FILE, id))
		assert_not_null(model, "Modell %s" % id)
		if model:
			assert_between(_triangles(model), 100, BUDGET[id], "Dreiecke %s" % id)


func test_rotoren_leuchten_und_kabel() -> void:
	for id: StringName in ROTORS:
		var model: Node3D = autofree(ModelShelf.take(FILE, id))
		var blades := model.find_children("Blades*", "MeshInstance3D", true, false)
		assert_eq(blades.size(), ROTORS[id], "Rotoren %s" % id)
		for b: MeshInstance3D in blades:
			assert_gt(ItemVisual.spin(b, 0.0), 0.0, "Drehzahl %s" % b.name)
			var c := b.get_aabb().get_center()
			assert_lt(Vector2(c.x, c.y).length(), 0.1 * b.get_aabb().size.x, "%s dreht sich um seine Mitte" % b.name)
	for data: ItemData in ItemDB.all():
		if data is DeviceData:
			var visual: Node3D = autofree(ItemVisual.build(data))
			assert_ne(ItemVisual.cord(visual), Vector3.ZERO, "Kabelausgang %s" % data.id)
			if data.device_kind == &"ac":
				assert_eq(visual.find_children("Led*", "MeshInstance3D", true, false).size(), 1, "Leuchte %s" % data.id)


func test_kartons_fassen_ihr_geraet() -> void:
	for crate: ItemData in ItemDB.all():
		if not (crate is CrateData) or not (ItemDB.get_item(crate.contents) is DeviceData):
			continue
		var inner := ItemDB.get_item(crate.contents)
		for axis in 3:
			assert_gte(crate.size[axis], inner.size[axis], "%s passt in %s" % [inner.id, crate.id])


func test_verteiler_passt_ins_rack() -> void:
	var box := (autofree(ModelShelf.take(FILE, &"coolant_manifold")) as MeshInstance3D).get_aabb()
	assert_gt(box.position.z, -Rack.DEPTH * 0.5)
	assert_lt(box.end.y, Rack.HEIGHT)
	assert_gt(box.position.y, 0.0)


func test_tank_hat_deckel_und_fluessigkeit() -> void:
	var tank: Node3D = autofree(ModelShelf.take(FILE, &"immersion_tank"))
	var lid := tank.get_node_or_null("TankLid") as MeshInstance3D
	assert_not_null(lid, "Deckel zum Aufklappen")
	assert_not_null(tank.get_node_or_null("TankLiquid"), "Kühlflüssigkeit")
	assert_true(_has_transparency(lid), "Deckel ist durchsichtig")
	var front := lid.transform * Vector3(0, 0, lid.get_aabb().position.z)
	lid.rotation.x = 1.0
	assert_gt((lid.transform * Vector3(0, 0, lid.get_aabb().position.z)).y, front.y + 0.5, "klappt nach oben auf")


func test_plaetze_im_industriegebiet() -> void:
	var layout := ValleyLayout.new()
	var town := TownPlan.new(layout)
	var places := CoolingDecor.plan(DecorSpots.new(town, NaturePlan.new(layout, town)))
	assert_eq(places.filter(func(p: Dictionary) -> bool: return p.model == CoolingDecor.TOWER).size(), 1, "ein Kühlturm")
	assert_gt(places.size(), 1, "dazu mindestens ein Kaltwassersatz")
	for i in places.size():
		var at: Vector3 = places[i].xf.origin
		var p := Vector2(at.x, at.z)
		var r: float = CoolingDecor.KINDS[places[i].model].radius
		assert_false(layout.roads.on_road(p.x, p.y, r), "nicht auf der Straße")
		for q in CoolingDecor._rim(p, r):
			var ground := layout.height(q.x, q.y)
			assert_gt(at.y, ground, "Platte liegt über dem Boden")
			assert_lt(at.y - places[i].pad, ground, "und reicht überall hinein")
		for lot in town.lots:
			assert_false(TownPlan.footprint(lot).intersects(Rect2(p - Vector2.ONE * r * 0.8, Vector2.ONE * r * 1.6)), "nicht in %s" % lot.id)
		for k in i:
			assert_gt(at.distance_to(places[k].xf.origin), r * 2.0, "Geräte stehen einzeln")
	var again := CoolingDecor.plan(DecorSpots.new(town, NaturePlan.new(layout, town)))
	assert_eq(again.map(func(p: Dictionary) -> Transform3D: return p.xf), places.map(func(p: Dictionary) -> Transform3D: return p.xf), "auf Host und Gast gleich")


func _has_transparency(mi: MeshInstance3D) -> bool:
	for i in mi.mesh.get_surface_count():
		var m := mi.get_active_material(i) as StandardMaterial3D
		if m and m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return true
	return false


func _triangles(root: Node) -> int:
	var sum := 0
	for mi in ModelLib.meshes(root):
		@warning_ignore("integer_division")
		sum += mi.mesh.get_faces().size() / 3
	return sum
