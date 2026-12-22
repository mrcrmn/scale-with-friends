extends GutTest
## Gärten im Wohngebiet: Modelle vorhanden und im Budget, Planung hält Straße, Häuser, Türen und die
## Wege vor Nr. 42 frei, Nachbarn sind verschieden, Bewegung ist reine Funktion der Uhr.

## Obergrenze an Dreiecken; alles andere darf SMALL haben
const SMALL := 2600
const LARGE := {&"greenhouse": 5400, &"treehouse": 6200, &"rocket": 4000, &"moped": 3900, &"flower_bed": 3300,
	&"pond": 3300, &"localhost_hut": 3200, &"tomatoes": 3100, &"tyre_swing": 3100}
## Ragen oben über die eigene Grundfläche: Baumkrone, Netz, Schirm
const OVERHANG: Array[StringName] = [&"treehouse", &"tyre_swing"]
const ON_DRIVE: Array[StringName] = [&"chalk", &"ball", &"tricycle", &"moped", &"trestle_bench"]
## Vor Nr. 42 frei: Einfahrt und Lieferplatz, Kurierweg, Protestgruppe mit Schildern, Haus, Garage
const KEEP_FREE: Array[Rect2] = [Rect2(-2.6, 3.5, 5.2, 13.0), Rect2(-3.6, 4.4, 10.6, 12.0), Rect2(-11.4, 6.0, 8.6, 6.8),
	Rect2(-12.8, -5.7, 9.2, 10.2), Rect2(-3.8, -4.3, 7.6, 8.6)]

static var town: TownPlan
static var plan: GardenPlan


func before_all() -> void:
	town = TownPlan.new(ValleyLayout.new())
	plan = GardenPlan.new(DecorSpots.new(town))


func test_modelle_sind_da_und_im_budget() -> void:
	var names := ModelShelf.names(GardenPlan.FILE)
	assert_gt(names.size(), 45)
	for n: StringName in names:
		var m := ModelShelf.take(GardenPlan.FILE, n)
		var tris := 0
		for i in m.mesh.get_surface_count():
			tris += (m.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			var mat := m.mesh.surface_get_material(i).resource_name.trim_prefix("swf_")
			assert_true(mat.begins_with("tint") or ModelLib.material(mat) != null, "%s: Material %s" % [n, mat])
		assert_between(tris, 12, int(LARGE.get(n, SMALL)), "Dreiecke von %s" % n)
		m.free()


func test_grundflaechen_passen_zu_den_modellen() -> void:
	for n: StringName in GardenPlan.SIZE:
		assert_true(ModelShelf.has(GardenPlan.FILE, n), "Modell %s" % n)
		if n in OVERHANG:
			continue
		var m := ModelShelf.take(GardenPlan.FILE, n)
		var box := m.mesh.get_aabb()
		var foot := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
		assert_true((GardenPlan.SIZE[n] as Rect2).grow(0.06).encloses(foot), "%s: %s deckt %s" % [n, GardenPlan.SIZE[n], foot])
		assert_between(box.position.y, -0.3, 0.05, "%s steht auf dem Boden" % n)
		m.free()


func test_jedes_haus_hat_einen_garten_und_nachbarn_sind_verschieden() -> void:
	var houses := town.of_kind(&"house")
	assert_eq(plan.gardens.size(), houses.size())
	var seen := {}
	for g in plan.gardens:
		seen[g.type] = true
		assert_gt((g.pieces as Array).size(), 0, "Garten von %s" % g.lot.id)
		for other in plan.gardens:
			if not is_same(g, other) and (g.lot.pos as Vector2).distance_to(other.lot.pos) < GardenPlan.NEAR:
				assert_ne(g.type, other.type, "%s und %s" % [g.lot.id, other.lot.id])
	assert_eq(seen.size(), GardenPlan.TYPES.size(), "alle Bewohnertypen kommen vor")


func test_stuecke_stehen_frei_und_auf_dem_boden() -> void:
	for g in plan.gardens:
		var door := GardenPlan.at(g.lot, GardenPlan.door_x(g.lot), 2.0)
		for p in g.pieces:
			var at := Vector2(p.xf.origin.x, p.xf.origin.z)
			var label := "%s bei %s" % [p.model, g.lot.id]
			assert_false(town.layout.roads.on_road(at.x, at.y, 0.3), label + " auf der Straße")
			if p.model != &"flower_box":                   # die hängen unter den Fenstern
				assert_almost_eq(float(p.xf.origin.y), town.layout.height(at.x, at.y), 0.16, label + " schwebt oder steckt")
			if not GardenPlan.SIZE.has(p.model):
				continue
			# Die Lichterkette hängt über dem Weg, nur ihre Pfosten stehen am Boden
			var feet: Array[Vector3] = [Vector3.ZERO]
			if p.model == &"string_lights":
				feet = [Vector3(-2.24, 0, 0), Vector3(2.24, 0, 0)]
			for foot in feet:
				var on: Vector3 = p.xf * foot
				assert_gt(Vector2(on.x, on.z).distance_to(door), 0.75, label + " im Weg zur Tür")
			for lot in town.lots:
				assert_false(TownPlan.footprint(lot).grow(-0.05).has_point(at), label + " im Haus " + str(lot.id))
			for r in GardenPlan.blocked_areas():
				assert_false(r.has_point(at), label + " auf gesperrter Fläche")


func test_blumenkaesten_haengen_frei() -> void:
	var boxes := 0
	for g in plan.gardens:
		for box in g.pieces.filter(func(p: Dictionary) -> bool: return p.model == &"flower_box"):
			boxes += 1
			for p in g.pieces:
				if p.model in GardenPlan.TALL and box.xf.origin.y - p.xf.origin.y < 2.0:
					var q: Vector3 = box.xf.affine_inverse() * (p.xf.origin as Vector3)
					assert_false(absf(q.x) < 0.8 and absf(q.z) < 0.6, "%s steckt im Blumenkasten von %s" % [p.model, g.lot.id])
	assert_gt(boxes, 40, "es bleiben genug Kästen")


func test_auf_den_veranden_waechst_nichts() -> void:
	var nature := NaturePlan.new(town.layout, town)
	GardenPlan.new(DecorSpots.new(town, nature)).publish()
	var porch: Vector2 = FacadePlan.FOOTING[&"porch"]
	for lot in town.of_kind(&"house"):
		var facade := StoryPlan.of(town).facades[lot.id] as FacadePlan
		if facade.has(&"porch"):
			for x: float in [-0.48, 0.0, 0.48]:
				for out: float in [0.1, 0.5, 0.95]:
					var p := StreetPlan._before(lot, facade.door_x + x * porch.x, out * porch.y)
					assert_true(nature.is_covered(p), "Gras in der Veranda von Nr. %d bei %s" % [facade.home.number, p])


## Die Katze im Vorgarten sitzt frei, auch die Schubkarre rückt für sie zur Seite.
func test_katzen_im_vorgarten_sitzen_frei() -> void:
	var cats := 0
	for g in plan.gardens:
		var facade := StoryPlan.of(town).facades[g.lot.id] as FacadePlan
		for r in facade.ground:
			if not r.size.is_equal_approx(Vector2(0.6, 0.6)):
				continue
			cats += 1
			var at := StreetPlan._before(g.lot, r.get_center().x, r.get_center().y)
			for p in g.pieces:
				if GardenPlan.SIZE.has(p.model):
					var size: Rect2 = GardenPlan.SIZE[p.model]
					var local: Vector3 = p.xf.affine_inverse() * Vector3(at.x, p.xf.origin.y, at.y)
					assert_false(size.grow(0.15).has_point(Vector2(local.x, local.z)), "%s auf der Katze bei %s" % [p.model, at])
	assert_gt(cats, 0, "mindestens eine Katze im Rasen")


func test_planung_ist_reproduzierbar() -> void:
	var again := GardenPlan.new(DecorSpots.new(town))
	for i in plan.gardens.size():
		assert_eq(again.gardens[i].type, plan.gardens[i].type)
		assert_eq(again.gardens[i].pieces, plan.gardens[i].pieces, "Garten %d" % i)


## Auf einer Auffahrt darf nur stehen, was dorthin gehört; Fußwege bleiben ganz frei.
func test_auffahrten_und_wege_bleiben_frei() -> void:
	var ways := plan.spots.ways
	var on_drive := 0
	for g in plan.gardens:
		for p in g.pieces:
			var way := ways.at(Vector2(p.xf.origin.x, p.xf.origin.z))
			if way.is_empty() or p.model == &"string_lights":      # hängt über dem Weg, die Pfosten stehen daneben
				continue
			assert_has(ON_DRIVE, p.model, "%s steht auf %s" % [p.model, way.id])
			assert_eq(way.kind, WayPlan.Kind.DRIVE)
			on_drive += 1
	assert_gt(on_drive, 3, "Kreide, Dreirad, Moped")


func test_wege_vor_nummer_42_bleiben_frei() -> void:
	for p in HomesDecor.forty_two(DecorSpots.new(town)):
		assert_true(ModelShelf.has(GardenPlan.FILE, p.model))
		var foot: Rect2 = GardenPlan.SIZE[p.model]
		var at := Vector2(p.xf.origin.x, p.xf.origin.z)
		var box := Rect2(at, Vector2.ZERO).grow(foot.size.length() * 0.5)
		for r in KEEP_FREE:
			assert_false(r.intersects(box), "%s steht in %s" % [p.model, r])


func test_ueberschneidung_gedrehter_flaechen() -> void:
	var a := {"c": Vector2.ZERO, "h": Vector2(2, 0.5), "u": Vector2.RIGHT}
	assert_true(GardenPlan.overlap(a, {"c": Vector2(2.2, 0), "h": Vector2(0.5, 0.5), "u": Vector2.RIGHT}))
	assert_false(GardenPlan.overlap(a, {"c": Vector2(2.2, 0.0), "h": Vector2(0.1, 0.1), "u": Vector2.RIGHT}))
	assert_true(GardenPlan.overlap(a, {"c": Vector2(2.2, 0.0), "h": Vector2(0.1, 0.1), "u": Vector2.RIGHT}, 0.2), "mit Abstand")
	assert_false(GardenPlan.overlap(a, {"c": Vector2(2.8, 1.4), "h": Vector2(0.9, 0.2), "u": Vector2(1, 1).normalized()}), "schräg daneben")


func test_maehroboter_faehrt_stetig_und_schlaeft_nachts() -> void:
	var mowers := 0
	for g in plan.gardens:
		if g.mower.is_empty():
			continue
		mowers += 1
		var dock := GardenPlan.mower_at(g.mower, 3.0)
		assert_eq(dock.origin, g.mower.dock)
		assert_eq(GardenPlan.mower_at(g.mower, 23.0), dock)
		var last := GardenPlan.mower_at(g.mower, 7.5)
		var way := 0.0
		for i in range(1, 6500):
			var now := GardenPlan.mower_at(g.mower, 7.5 + i * 0.002)      # 0,1 s Echtzeit
			var gap := now.origin.distance_to(last.origin)
			if gap > 0.12:
				fail_test("Sprung von %.2f m um %.3f Uhr" % [gap, 7.5 + i * 0.002])
				return
			way += gap
			last = now
		assert_between(way, 100.0, 400.0, "mäht den ganzen Tag, aber langsam")
	assert_gt(mowers, 0)


func test_figur_kippt_bleibt_liegen_und_steht_wieder_auf() -> void:
	var toy := TipToy.new(Transform3D(Basis(), Vector3(5, 1, 5)), 0.1, 1.45)
	assert_false(toy.step(0.1), "steht still")
	assert_eq(toy.pose().origin, Vector3(5, 1, 5))
	assert_true(toy.hit(Vector2(1, 0), 3.0))
	assert_false(toy.hit(Vector2(0, 1), 3.0), "fällt schon")
	for i in 240:
		toy.step(1.0 / 60.0)
	assert_eq(toy.state, TipToy.LYING)
	assert_almost_eq(toy.angle, 1.45, 0.001)
	assert_gt((toy.pose() * Vector3.UP).x, 5.8, "liegt in Stoßrichtung")
	for i in 60 * 50:
		toy.step(1.0 / 60.0)
	assert_eq(toy.state, TipToy.STANDING)
	assert_almost_eq(toy.pose().origin, Vector3(5, 1, 5), Vector3.ONE * 0.001)


func test_szene_baut_wenige_netze_und_figuren_kippen() -> void:
	var decor := HomesDecor.new(DecorSpots.new(town))
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.make_current()
	add_child_autofree(decor)
	assert_push_error_count(0)
	assert_lt(decor.find_children("*", "MeshInstance3D", true, false).size(), plan.gardens.size() * 14, "Gärten sind verschmolzen")
	assert_gt(decor._toys.size(), 5)
	var toy: TipToy = decor._toys[0].toy
	var walker := Node3D.new()
	add_child_autofree(walker)
	walker.add_to_group("blobs")
	walker.global_position = toy.base.origin + Vector3(0.8, 0, 0)
	decor._nudge(0.1)
	assert_eq(toy.state, TipToy.STANDING)
	walker.global_position = toy.base.origin + Vector3(0.45, 0, 0)
	decor._nudge(0.1)
	assert_eq(toy.state, TipToy.FALLING, "gestreift")
	decor._light(true)
	assert_true(decor._lamps[0].visible)
	decor._light(false)
	assert_false(decor._lamps[0].visible)
