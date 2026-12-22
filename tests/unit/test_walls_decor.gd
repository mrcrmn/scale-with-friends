extends GutTest
## Stützmauern und Staumauer: Modelle, Budget und freie Plätze.

const MODEL_MAX := 8000
const TOTAL_MAX := 60000

var layout: ValleyLayout
var town: TownPlan
var plan: WallsPlan


func before_all() -> void:
	layout = ValleyLayout.new()
	town = TownPlan.new(layout)
	plan = WallsPlan.new(_spots())


func _spots() -> DecorSpots:
	return DecorSpots.new(town, NaturePlan.new(layout, town), StreetPlan.new(town))


func _tris(model: StringName) -> int:
	var root := ModelShelf.take(WallsPlan.FILE, model)
	var n := 0
	for mi in ModelLib.meshes(root):
		for i in mi.mesh.get_surface_count():
			n += (mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	root.free()
	return n


func _wall_items() -> Array:
	return plan.items.filter(func(it: Dictionary) -> bool: return it.bay < plan.bays.size())


func test_models_exist_and_stay_small() -> void:
	var total := 0
	var count := {}
	for it in plan.items:
		assert_true(ModelShelf.has(it.file, it.model), "%s fehlt in %s" % [it.model, it.file])
		count[it.model] = int(count.get(it.model, 0)) + 1
	for model: StringName in count:
		var n := _tris(model)
		assert_lte(n, MODEL_MAX, "%s hat %d Dreiecke" % [model, n])
		total += n * int(count[model])
	gut.p("aufgestellt: %d Stücke, %d Dreiecke" % [plan.items.size(), total])
	assert_lte(total, TOTAL_MAX)


func test_every_model_is_used() -> void:
	var used := {}
	for it in plan.items:
		used[it.model] = true
	for model: StringName in ModelShelf.names(WallsPlan.FILE):
		assert_true(used.has(model), "%s steht nirgends" % model)


func test_materials_are_known() -> void:
	for model: StringName in ModelShelf.names(WallsPlan.FILE):
		var root := ModelShelf.take(WallsPlan.FILE, model)
		for mi in ModelLib.meshes(root):
			for i in mi.mesh.get_surface_count():
				var mat := mi.mesh.surface_get_material(i).resource_name.trim_prefix("swf_")
				assert_true(mat == "tint" or ModelLib.material(mat) != null, "%s: Material %s" % [model, mat])
		root.free()


func test_same_plan_everywhere() -> void:
	var other := WallsPlan.new(_spots())
	assert_eq(other.items.size(), plan.items.size())
	for i in plan.items.size():
		if other.items[i].model != plan.items[i].model or other.items[i].xf != plan.items[i].xf or other.items[i].tint != plan.items[i].tint:
			fail_test("Stück %d weicht ab" % i)
			return
	pass_test("gleich")


func test_program_fits_the_bays() -> void:
	var nth := {}
	for r in plan.runs:
		if r.wall >= WallsPlan.PROGRAM.size():
			continue
		var i: int = nth.get(r.wall, 0)
		nth[r.wall] = i + 1
		var here := plan.bays.filter(func(b: Dictionary) -> bool: return b.run == r)
		assert_eq(here.size(), (WallsPlan.PROGRAM[r.wall][i] as Array).size(), "Mauer %d, Lauf %d" % [r.wall, i])
	for bay in plan.bays:
		for row: Array in WallsPlan.MOTIFS.get(bay.motif, []):
			if not bay.items.any(func(it: Dictionary) -> bool: return it.model == row[0]):
				gut.p("entfällt: %s im Feld %.1f..%.1f (Mauer %d, %s)" % [row[0], bay.x0, bay.x1, bay.run.wall, bay.motif])


func test_pieces_sit_on_their_wall() -> void:
	for it in _wall_items():
		var bay: Dictionary = plan.bays[it.bay]
		var r: Dictionary = bay.run
		var x: float = it.xf.origin.x
		var off: float = absf(it.xf.origin.z - float(r.face))
		assert_true(off < 0.001 or absf(off - WallsPlan.PILLAR_FRONT) < 0.001, "%s hängt %.2f m vor der Mauer" % [it.model, off])
		assert_between(it.xf.origin.y, WallsPlan.foot(r, x) - 0.6, WallsPlan.crown(r, x) + 0.01, "%s bei x %.1f" % [it.model, x])
		if WallsPlan.PIECES.has(it.model):
			var half: float = WallsPlan.PIECES[it.model].half
			assert_true(x - half >= bay.x0 and x + half <= bay.x1, "%s passt bei x %.1f nicht zwischen die Pfeiler" % [it.model, x])


func test_steps_and_roads_stay_free() -> void:
	for it in _wall_items():
		var half: float = WallsPlan.PIECES[it.model].half if WallsPlan.PIECES.has(it.model) else 0.2
		var x: float = it.xf.origin.x
		assert_false(x + half > RoadStructures.STEPS_X - RoadStructures.STEPS_WIDTH * 0.5 - 0.3 and x - half < RoadStructures.STEPS_X + RoadStructures.STEPS_WIDTH * 0.5 + 0.3
			and it.xf.origin.z < RoadStructures.STEPS[-1].y, "%s ragt in die Treppe" % it.model)
		assert_false(layout.roads.on_road(x, it.xf.origin.z, 0.8), "%s steht an der Fahrbahn" % it.model)


func test_blocks_keep_clear_of_houses() -> void:
	assert_eq(plan.solids.size(), 2, "Brunnen und Bank")
	for s in plan.solids:
		var at := Vector2(s.xf.origin.x, s.xf.origin.z)
		var box := Rect2(at - Vector2.ONE, Vector2.ONE * 2.0)
		for lot in town.lots:
			assert_false(TownPlan.footprint(lot).intersects(box), "Block steht auf Parzelle %s" % lot.get("kind", ""))


func test_murals_flank_the_first_steps() -> void:
	var at := {}
	for it in plan.items:
		at[it.model] = it.xf.origin
	assert_gt(at[&"mural_rack"].x, RoadStructures.STEPS_X)
	assert_lt(at[&"mural_blobs"].x, RoadStructures.STEPS_X)
	assert_gt(at[&"mural_words"].x, at[&"mural_rack"].x)
	var words := plan.texts.map(func(t: Dictionary) -> String: return t.text)
	for w in ["SCALE", "GENTLY", "US", "OUTAGES", "USERS", "MEMORY", "LEAK", "DAM", "0"]:
		assert_has(words, w)


func test_no_neighbours_alike() -> void:
	for i in range(1, plan.bays.size()):
		var a: Dictionary = plan.bays[i - 1]
		var b: Dictionary = plan.bays[i]
		if a.run == b.run and a.motif != &"":
			assert_ne(a.motif, b.motif)


func test_leak_ends_in_the_bucket() -> void:
	var from: Vector3 = plan.leak.from
	var to: Vector3 = plan.leak.to
	assert_gt(from.y, to.y + 1.0)
	assert_gt(from.z, WallsPlan.dam_z(from.y), "der Strahl beginnt vor dem Beton")
	assert_gt(to.z, WallsPlan.dam_z(to.y) + 0.25, "der Eimer steht vor der Schräge")
