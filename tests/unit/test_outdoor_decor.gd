extends GutTest
## Freizeit und Natur: Modelle vollständig und im Budget, Schauplätze frei und eben, Fundstücke einmalig.

const BUDGET := {&"swan_boat": 5200, &"balloon": 5000, &"ufo": 5400}
const SINGLE_USE := [&"golden_gpu", &"backdoor", &"cutter_stone", &"alien", &"gnome", &"bottle", &"crater", &"caravan", &"dish", &"dock", &"beach"]

var town: TownPlan
var nature: NaturePlan
var spots: DecorSpots
var plan: OutdoorPlan


func before_all() -> void:
	town = TownPlan.new(ValleyLayout.new())
	nature = NaturePlan.new(town.layout, town)
	spots = DecorSpots.new(town, nature)
	plan = OutdoorPlan.new(spots)


# --- Modelle ----------------------------------------------------------------------------

func test_modelle_da_und_im_budget() -> void:
	var names := ModelShelf.names(OutdoorDecor.FILE)
	assert_gt(names.size(), 45, "Modelle in der Datei")
	for model: StringName in names:
		var root := ModelShelf.take(OutdoorDecor.FILE, model)
		var tris := 0
		for mi in ModelLib.meshes(root):
			tris += int(mi.mesh.get_faces().size() / 3.0)
		assert_between(tris, 20, BUDGET.get(model, 4400), "Dreiecke in %s" % model)
		root.free()


func test_materialien_sind_bekannt() -> void:
	var fallback := ModelLib.material("gibt_es_nicht")
	var root := ModelLib.scene(OutdoorDecor.FILE)
	var unknown := {}
	for mi in ModelLib.meshes(root):
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i).resource_name.trim_prefix("swf_")
			if mat not in ["white", "tint"] and ModelLib.material(mat) == fallback:
				unknown[mat] = true
	root.free()
	assert_eq(unknown.keys(), [], "Materialien ohne Farbe in core/model_lib.gd")


# --- Plätze -----------------------------------------------------------------------------

func test_verschmolzene_netze_behalten_form_und_farben() -> void:
	for model: StringName in [&"rowboat", &"caravan", &"dock"]:
		for part: Dictionary in DecorSet._model_parts(OutdoorDecor.FILE, model):
			var bits := OutdoorMesh.split(part.mesh)
			var faces := 0
			var colors := {}
			for mesh: Mesh in [bits.plain, bits.rest]:
				if mesh:
					faces += mesh.get_faces().size()
			for c: Color in bits.plain.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
				colors[c.to_html()] = true
			assert_eq(faces, part.mesh.get_faces().size(), "%s vollständig" % model)
			assert_eq(bits.shade.get_faces().size(), faces, "Schatten von %s vollständig" % model)
			assert_eq(bits.plain.get_surface_count(), 1, "%s: schlichte Farben in einer Fläche" % model)
			assert_gt(colors.size(), 1, "%s bleibt bunt" % model)


func test_gleiche_karte_gleiche_plaetze() -> void:
	var again := OutdoorPlan.new(DecorSpots.new(town, nature))
	assert_eq(again.scenes.size(), plan.scenes.size())
	for i in plan.scenes.size():
		assert_eq(again.scenes[i].id, plan.scenes[i].id)
		assert_eq(again.scenes[i].pos, plan.scenes[i].pos)


func test_schauplaetze_sind_frei() -> void:
	for s in plan.scenes:
		var p: Vector2 = s.pos
		if s.id in [&"raft", &"ducks"]:
			assert_lt(town.layout.height(p.x, p.y), ValleyLayout.WATER_LEVEL - 0.6, "%s braucht tiefes Wasser" % s.id)
			continue
		assert_false(town.layout.roads.on_road(p.x, p.y, s.radius + 0.5), "%s steht auf der Straße" % s.id)
		assert_gt(town.layout.height(p.x, p.y), ValleyLayout.WATER_LEVEL, "%s steht im Wasser" % s.id)
		var box := Rect2(p - Vector2.ONE * float(s.radius), Vector2.ONE * float(s.radius) * 2.0)
		for lot in town.lots:
			assert_false(TownPlan.footprint(lot).intersects(box), "%s steht auf einer Parzelle" % s.id)
		for r in TownPlan.RESERVED:
			assert_false(r.intersects(box), "%s steht auf einer reservierten Fläche" % s.id)


func test_schauplaetze_ueberschneiden_sich_nicht_und_sind_eben() -> void:
	for i in plan.scenes.size():
		var a := plan.scenes[i]
		for j in i:
			var b := plan.scenes[j]
			assert_gt(Vector2(a.pos).distance_to(b.pos), float(a.radius) + float(b.radius), "%s und %s" % [a.id, b.id])
		if OutdoorPlan.KINDS.has(a.id):
			assert_lte(plan.slope_at(a.pos, a.radius), float(OutdoorPlan.KINDS[a.id].slope) + 0.001, "%s steht zu schräg" % a.id)


func test_grosse_schauplaetze_und_fundstuecke_genau_einmal() -> void:
	for id: StringName in SINGLE_USE:
		assert_eq(plan.of_id(id).size(), 1, "%s" % id)
	for id: StringName in OutdoorPlan.FINDS:
		var s := plan.first(id)
		assert_false(town.layout.roads.on_road(s.pos.x, s.pos.y, 20.0), "%s soll abseits liegen" % id)


func test_landstrassen_haben_blickfaenge() -> void:
	var total := 0.0
	var all := 0
	for r: Dictionary in town.layout.roads.roads:
		if r.kind != RoadNetwork.COUNTRY or float(r.length) < 500.0:
			continue
		var ri := town.layout.roads.road_index(r.id)
		var seen := plan.scenes.filter(func(s: Dictionary) -> bool: return town.layout.roads.nearest_on(ri, s.pos).dist < 75.0).size()
		assert_gte(seen, 1, "Blickfänge an %s" % r.id)
		total += float(r.length)
		all += seen
	assert_gte(all, floori(total / 300.0), "im Schnitt mindestens alle 300 m etwas zu entdecken")


func test_gleiche_blickfaenge_stehen_weit_auseinander() -> void:
	for id: StringName in [&"hay", &"picnic", &"lookout", &"posts"]:
		var list := plan.of_id(id)
		for i in list.size():
			for k in i:
				assert_gt(list[i].pos.distance_to(list[k].pos), OutdoorPlan.TWINS * 0.5, "%s doppelt in Sichtweite" % id)


func test_wiesenstuecke_stehen_im_gruenen() -> void:
	for id: StringName in [&"field", &"hay", &"picnic", &"hives", &"camp", &"ring"]:
		for s in plan.of_id(id):
			var c := town.layout.color(s.pos.x, s.pos.y)
			assert_gte(c.g, c.r, "%s auf Sand" % id)


func test_steg_reicht_ins_tiefe_wasser() -> void:
	var dock := plan.first(&"dock")
	var end := OutdoorPlan.local(dock, Vector2(0, -2.5 * int(dock.parts)))
	assert_lt(town.layout.height(end.x, end.y), ValleyLayout.WATER_LEVEL - 0.6)
	assert_almost_eq(town.layout.height(dock.pos.x, dock.pos.y), ValleyLayout.WATER_LEVEL + OutdoorPlan.DECK, 0.15, "Anschluss an Land")


# --- Bewegung ---------------------------------------------------------------------------

func test_strand_steht_trocken_auf_sand() -> void:
	var beach := plan.first(&"beach")
	var found := 0
	for x: float in [-5.4, -2.8, 0.4, 2.9, 5.8]:
		var at := OutdoorPlan.ashore(town.layout, beach, x, 5.0)
		if not at.is_finite():
			continue
		found += 1
		var p := OutdoorPlan.local(beach, at)
		var c := town.layout.color(p.x, p.y)
		assert_gt(town.layout.height(p.x, p.y), ValleyLayout.WATER_LEVEL, "trocken bei x = %.1f" % x)
		assert_gt(c.r, c.g, "auf Sand bei x = %.1f" % x)
	assert_gt(found, 2, "Platz für die meisten Strandsachen")


func test_bahnen_haengen_nur_an_der_zeit() -> void:
	for t: float in [0.0, 71.5, 4000.0]:
		assert_eq(OutdoorMotion.loop(t, Vector2(5, 5), 9.0, 0.5), OutdoorMotion.loop(t, Vector2(5, 5), 9.0, 0.5))
		assert_lte(OutdoorMotion.loop(t, Vector2.ZERO, 9.0, 0.5).length(), 9.001, "Enten bleiben in ihrer Runde")
	var a := OutdoorMotion.balloon(100.0, Vector2.ZERO, 80.0).origin
	assert_lt(a.distance_to(OutdoorMotion.balloon(101.0, Vector2.ZERO, 80.0).origin), 3.0, "der Ballon treibt langsam")


func test_feuer_nur_am_abend() -> void:
	assert_eq(OutdoorMotion.dark(12.0), 0.0)
	assert_eq(OutdoorMotion.dark(22.0), 1.0)
	assert_eq(OutdoorMotion.dark(3.0), 1.0)


func test_rehe_fliehen_und_kommen_zurueck() -> void:
	var herd := OutdoorMotion.Herd.new(Vector2.ZERO, [Vector2(38, 0), Vector2(-38, 0)] as Array[Vector2])
	herd.step(0.1, Vector2(24, 0))
	assert_eq(herd.state, OutdoorMotion.Herd.ALERT, "Kopf hoch")
	herd.step(0.1, Vector2(12, 0))
	assert_eq(herd.state, OutdoorMotion.Herd.RUN)
	for i in 100:
		herd.step(0.1, Vector2(12, 0))
	assert_almost_eq(herd.at.x, -38.0, 0.1, "weg von der Gefahr")
	for i in 900:
		herd.step(0.1, Vector2.INF)
	assert_almost_eq(herd.at.x, 0.0, 1.0, "zurück am Stammplatz")
	assert_eq(herd.state, OutdoorMotion.Herd.GRAZE)


func test_szene_baut_sich_auf() -> void:
	var decor := OutdoorDecor.new(DecorSpots.new(town, nature))
	add_child_autofree(decor)
	assert_not_null(decor.find_child("Pegel", true, false), "Pegellatte ist ein eigener Knoten")
	for boat: String in ["Tretboot1", "Tretboot2", "Tretboot3", "Ruderboot", "Badeinsel", "Ballon", "Ufo"]:
		assert_not_null(decor.find_child(boat, true, false), boat)
	# Niedrigwasser: Boote setzen auf dem Grund auf (geschaltet wird das später)
	decor.life.lake_level = -20.0
	for part in decor.life._parts:
		part.step(decor.life, 0.1)
	var boat: Node3D = decor.find_child("Tretboot1", true, false)
	assert_almost_eq(boat.position.y, town.layout.height(boat.position.x, boat.position.z) + 0.25, 0.01, "liegt auf Grund")
