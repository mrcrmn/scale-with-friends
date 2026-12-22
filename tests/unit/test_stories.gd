extends GutTest
## Bewohner von Valley County: Jedes Haus hat eine eigene, wiederholbare Geschichte, der Tagesablauf
## hat keine Sprünge, alle Modelle und Bilder gibt es, und Türen und Wege bleiben frei.

static var _town: TownPlan
static var _plan: StoryPlan


func before_all() -> void:
	_town = TownPlan.new(ValleyLayout.new())
	_plan = StoryPlan.of(_town)


func _houses() -> Array[Dictionary]:
	return _town.of_kind(&"house")


func test_every_house_has_a_household() -> void:
	for lot in _houses():
		var home: Household = _plan.homes.get(lot.id)
		assert_not_null(home, lot.id)
		assert_true(Stories.TABLE.has(home.story), "%s: %s" % [lot.id, home.story])
		assert_gt(home.number, 0)
	assert_same(StoryPlan.of(_town), _plan, "gerechnet wird der Plan nur einmal")


func test_garden_and_household_match() -> void:
	var types := GardenPlan.assign(_houses())
	for i in types.size():
		var home: Household = _plan.homes[_houses()[i].id]
		assert_eq(home.data.type, types[i], "%s passt nicht zum Garten" % home.story)


## Nachbarn erzählen nie dasselbe und sehen auch nicht gleich aus.
func test_neighbours_differ() -> void:
	var houses := _houses()
	for i in houses.size():
		for k in i:
			if Vector2(houses[i].pos).distance_to(houses[k].pos) > 45.0:
				continue
			var a: Household = _plan.homes[houses[i].id]
			var b: Household = _plan.homes[houses[k].id]
			assert_ne(a.story, b.story, "%s und %s" % [houses[i].id, houses[k].id])
			var same := a.wall == b.wall and a.door == b.door and a.roof == b.roof
			assert_false(same, "%s sieht aus wie %s" % [houses[i].id, houses[k].id])


func test_house_numbers_are_unique_along_main_street() -> void:
	var roads := _town.layout.roads
	var seen := {42: true}
	for lot in _houses():
		var p := Vector2(lot.pos) + TownPlan.front(lot) * (float(lot.size.y) * 0.5 + 2.0)
		if int(roads.nearest(p.x, p.y).road) != int(roads.nearest(-8.2, 8.4).road):
			continue
		var number: int = (_plan.homes[lot.id] as Household).number
		assert_false(seen.has(number), "Nr. %d doppelt" % number)
		seen[number] = true


func test_plan_is_reproducible() -> void:
	var again := StoryPlan.new(TownPlan.new(ValleyLayout.new()))
	assert_eq(again.windows.count, _plan.windows.count)
	for id: String in _plan.homes:
		var a: Household = _plan.homes[id]
		var b: Household = again.homes[id]
		assert_eq([a.story, a.number, a.wall, a.roof, a.door, a.shift], [b.story, b.number, b.wall, b.roof, b.door, b.shift], id)
		assert_eq((_plan.facades[id] as FacadePlan).pieces, (again.facades[id] as FacadePlan).pieces, id)
	assert_eq(again.windows.texture().get_image().get_data(), _plan.windows.texture().get_image().get_data(), "Fenster")


## Zeiten liegen im Tag, und kein Haus brennt rund um die Uhr oder bleibt immer dunkel.
func test_lamps_follow_a_day() -> void:
	for id: String in _plan.homes:
		var home: Household = _plan.homes[id]
		var lit := 0
		for h in 48:
			for room: int in home.data.down + home.data.up:
				if room == Stories.Room.RIG:              # Rechner schlafen nicht
					continue
				var t := home.lamp(room, 0)
				for v in [t.x, t.y, t.z, t.w]:
					assert_between(v, 0.0, 24.0, "%s: Uhrzeit" % home.story)
				if Household.within(h * 0.5, t.x, t.y) or Household.within(h * 0.5, t.z, t.w):
					lit += 1
					break
		if home.story == &"holiday":
			continue
		assert_between(lit, 2, 47, "%s: Licht" % home.story)


func test_bedtime_is_dark_outside_the_night_owls() -> void:
	var dark := 0
	for id: String in _plan.homes:
		dark += 0 if (_plan.homes[id] as Household).is_up(3.0) else 1
	assert_gt(dark, _plan.homes.size() / 2, "um drei schlafen die meisten")
	assert_lt(dark, _plan.homes.size(), "aber nicht alle")


## Bewohner gehen, sie springen nicht: Zwischen zwei Bildern liegt höchstens ein Schritt.
func test_errands_are_continuous() -> void:
	const STEP := 0.1 / Errands.SECONDS                    # Zehntelsekunde
	for id: String in _plan.facades:
		var facade: FacadePlan = _plan.facades[id]
		var errands := Errands.of(facade.home, facade)
		for person in errands.people():
			var before := {}
			for act: Array in errands.acts:
				if act[0] != person:
					continue
				var from: float = float(act[1]) - 0.02
				var length := fposmod(float(act[2]) - float(act[1]), 24.0) + 0.04
				before = {}
				for k in ceili(length / STEP):
					var h := fposmod(from + k * STEP, 24.0)
					# In der Mitte passiert wenig; Anfang und Ende genau ansehen
					if k * STEP > 0.9 and k * STEP < length - 0.9:
						before = {}
						continue
					var now := errands.pose(person, h)
					if before.has("at") and now.out and before.out:
						var moved: float = (now.at as Vector3).distance_to(before.at)
						if moved > 0.4:
							fail_test("%s %s: %.2f m in 0,1 s um %.2f Uhr" % [id, facade.home.story, moved, h])
							return
					elif now.out and not before.is_empty() and not before.out:
						var door := facade.front(facade.door_x, 0.0).origin
						assert_lt((now.at as Vector3).distance_to(door), 1.0, "%s %s kommt aus der Haustür" % [id, facade.home.story])
					before = now
	pass_test("alle Wege stetig")


func test_every_piece_exists_in_blender() -> void:
	var root := ModelLib.scene(FacadePlan.FILE)
	assert_not_null(root)
	var used := {}
	for facade: FacadePlan in _plan.facades.values():
		for p in facade.pieces:
			used[p.model] = true
	for data: Dictionary in Stories.TABLE.values() + [Stories.DORIS]:
		for person: Array in data.people:
			for wear: StringName in person[1]:
				used[wear] = true
	for tool: Array in Resident.TOOLS.values():
		if tool[0] == FacadePlan.FILE:
			used[tool[1]] = true
	for model: StringName in used:
		assert_not_null(root.find_child(model, true, false), "%s fehlt in stories.glb" % model)
	root.free()


func test_models_stay_in_budget() -> void:
	var root := ModelLib.scene(FacadePlan.FILE)
	for mi in ModelLib.meshes(root):
		var n := 0
		for i in mi.mesh.get_surface_count():
			n += (mi.mesh as ArrayMesh).surface_get_array_index_len(i) / 3
		assert_lte(n, 8000, "%s: zu viele Dreiecke" % mi.name)
	root.free()


## Vor der Haustür steht nichts, und nichts ragt auf Gehweg, Fahrbahn oder ins Nachbarhaus.
func test_doors_and_ways_stay_clear() -> void:
	for lot in _houses():
		var facade: FacadePlan = _plan.facades[lot.id]
		var xf := TownLife.house_transform(lot)
		for box in facade.solids:
			var path := AABB(Vector3(facade.door_x - 0.55, 0.3, facade._front - 0.2), Vector3(1.1, 1.6, 6.0))
			assert_false(box.intersects(path), "%s %s: Kasten vor der Tür" % [lot.id, facade.home.story])
		for r in facade.footing():
			for corner in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)]:
				var at := xf * Vector3(corner.x, 0, float(lot.size.y) * 0.5 + corner.y)
				assert_false(_town.layout.roads.on_road(at.x, at.z), "%s %s steht auf der Straße" % [lot.id, facade.home.story])
				for other in _town.lots:
					if not is_same(other, lot) and Vector2(other.pos).distance_to(Vector2(at.x, at.z)) < 30.0:
						assert_false(TownPlan.footprint(other).has_point(Vector2(at.x, at.z)), "%s %s ragt in %s" % [lot.id, facade.home.story, other.id])


## Enge Gasse: Nichts steht vor der Wand auf dem Boden, der Weg gehört den Leuten.
func test_residents_stand_clear_of_porch_and_sign() -> void:
	var checked := 0
	for id: StringName in _plan.facades:
		var facade: FacadePlan = _plan.facades[id]
		var blocks: Array[Rect2] = []
		for piece in facade.pieces:
			if piece.model in [&"porch", &"estate_sign"]:
				var foot: Vector2 = FacadePlan.FOOTING[piece.model]
				var at: Vector3 = piece.xf.origin
				var out := at.z - facade.front(0, 0).origin.z
				blocks.append(Rect2(at.x - foot.x * 0.5, 0.0 if piece.model == &"porch" else out - foot.y * 0.5, foot.x, foot.y))
		for act: Array in facade.home.data.acts:
			if not facade.spots.has(act[4]) or act[4] in [&"porch", &"porch2", &"door"]:
				continue
			var at: Vector3 = facade.spots[act[4]].at
			for r in blocks:
				checked += 1
				var p := Vector2(at.x, at.z)
				assert_gt(p.distance_to(p.clamp(r.position, r.end)), 0.24, "%s: %s steht frei" % [facade.home.story, act[4]])
	assert_gt(checked, 5)


func test_tight_streets_keep_the_pavement_free() -> void:
	for id: StringName in Stories.TABLE:
		for floors in [1, 2]:
			var lot := {"size": Vector2(9, 9), "floors": floors, "seed": 77}
			var facade := FacadePlan.new(lot, Household.new(id, 77), true, Vector2(0.5, 0.5))
			for r in facade.ground:
				assert_lte(r.end.y, FacadePlan.ALLEY, "%s ragt in die Gasse" % id)


## Jedes Fenster der Kulisse kennt sein Zimmer, auch in Büros, Läden und Hallen.
func test_windows_know_their_room() -> void:
	for lot in _town.lots:
		if lot.kind in [&"house", &"office", &"cafe", &"diner", &"shack"]:
			var floors: int = lot.get("floors", 1)
			for f in floors if lot.kind in [&"house", &"office"] else 1:
				var door := int(lot.size.x / TownPlan.MODULE) / 2 if f == 0 else 0
				if lot.kind != &"house" or WindowTable.PANES.has((_plan.facades[lot.id] as FacadePlan).walls[Vector3i(0, f, door)]):
					assert_gt(_plan.custom(lot, 0, f, door).r, 0.0, "%s Geschoss %d" % [lot.id, f])
	assert_eq(_plan.custom({}, 0, 0, 0).r, 0.0, "ohne Parzelle gilt das Standardfenster")
	assert_not_null(_plan.windows.texture())


func test_floor_directory_names_every_storey() -> void:
	for lot in _town.of_kind(&"office"):
		assert_eq((_plan.tenants[lot.id] as Array).size(), int(lot.floors))


## Beschwerden zeigt nur, wer die Garage hört, und erst ab Stufe 1.
func test_only_neighbours_in_earshot_complain() -> void:
	var angry := 0
	for lot in _houses():
		var home: Household = _plan.homes[lot.id]
		if home.upset:
			angry += 1
			assert_lt(Vector2(lot.pos).length(), StoryPlan.HUM)
		for p in (_plan.facades[lot.id] as FacadePlan).pieces:
			if p.model in [&"mattress", &"protest_sheet", &"ear_muffs"]:
				assert_true(home.upset)
				assert_gt(int(p.stage), 0, "%s hängt erst, wenn es brummt" % p.model)
	assert_gt(angry, 3)


func test_text_fits_its_sign() -> void:
	var small := TownLife.fit("The Extraordinarily Long Family Name", 24, Vector2(0.38, 0.09))
	assert_lt(small, 24)
	assert_eq(TownLife.fit("Bo", 24, Vector2(2, 2)), 24)


## Was immer am Haus hängt, ist auch ohne Protest zu sehen; nur Beschwerden warten auf ihre Stufe.
func test_only_complaints_wait_for_their_stage() -> void:
	var life := TownLife.new(_town, _plan)
	for lot in _houses():
		var facade: FacadePlan = _plan.facades[lot.id]
		var stages := {}
		for p in facade.pieces + facade.texts:
			stages[p.stage] = true
		var before := life.get_child_count()
		life._dress(facade.pieces, facade.texts, Transform3D())
		assert_eq(life.get_child_count() - before, stages.size(), "%s: ein Knoten je Stufe" % lot.id)
		for i in range(before, life.get_child_count()):
			var node := life.get_child(i) as Node3D
			var hidden := life._stages.any(func(e: Dictionary) -> bool: return e.node == node)
			assert_eq(node.visible, not hidden)
	life.free()
