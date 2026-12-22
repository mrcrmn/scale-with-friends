extends GutTest
## Rückseiten von Halle, Händler und Casino: Modelle vorhanden und im Budget, Türen, Tore, Wege und
## Straßen frei, Tafeln und Schrift überdecken sich nicht, höchstens zwei Lampen je Gebäude.

const MODEL_LIMIT := 8000
const TOTAL_LIMIT := 60000

static var town: TownPlan
static var plan: BacksPlan


func before_all() -> void:
	town = TownPlan.new(ValleyLayout.new())
	plan = BacksPlan.new(DecorSpots.new(town))


static func _triangles(file: String, model: StringName) -> int:
	var root := ModelShelf.take(file, model)
	var n := 0
	for mi in ModelLib.meshes(root):
		for i in mi.mesh.get_surface_count():
			n += (mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	root.free()
	return n


func test_modelle_sind_da_und_im_budget() -> void:
	for n: StringName in ModelShelf.names(BacksPlan.FILE):
		assert_between(_triangles(BacksPlan.FILE, n), 12, MODEL_LIMIT, "Dreiecke von %s" % n)
		var m := ModelShelf.take(BacksPlan.FILE, n)
		for mi in ModelLib.meshes(m):
			for i in mi.mesh.get_surface_count():
				var mat := mi.mesh.surface_get_material(i).resource_name.trim_prefix("swf_")
				assert_true(mat.begins_with("tint") or ModelLib.material(mat) != null, "%s: Material %s" % [n, mat])
		m.free()
	var total := 0
	for it in plan.items:
		if not ModelShelf.has(it.file, it.model):
			fail_test("%s fehlt in %s" % [it.model, it.file])
			continue
		total += _triangles(it.file, it.model)
	assert_between(total, 20000, TOTAL_LIMIT, "Dreiecke zusammen")


func test_jedes_modell_steht_irgendwo() -> void:
	var used := plan.items.map(func(it: Dictionary) -> StringName: return it.model)
	for n: StringName in ModelShelf.names(BacksPlan.FILE):
		assert_true(n in used, "%s wird nicht aufgestellt" % n)


func test_tueren_und_tore_bleiben_frei() -> void:
	for f in plan.footprints(town.layout):
		var rect: Rect2 = f.rect
		for door: Vector2 in BacksPlan.DOORS.get(f.wall, []):
			var free := Rect2(door.x, 0.0, door.y - door.x, BacksPlan.DOOR_REACH)
			assert_false(free.intersects(rect), "%s steht vor einer Tür (%s)" % [f.model, f.wall])


func test_nichts_auf_strasse_weg_oder_nachbargrundstueck() -> void:
	var spots := DecorSpots.new(town)
	for f in plan.footprints(town.layout):
		var rect: Rect2 = f.rect
		# Um die Breite des Wegs größer: dahinter muss man noch vorbeikommen
		for corner: Vector2 in [rect.position, Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y + BacksPlan.WAY), rect.end + Vector2(0, BacksPlan.WAY)]:
			var p := BacksPlan.at(town.layout, f.wall, corner.x, corner.y, 0.0).origin
			assert_false(town.layout.roads.on_road(p.x, p.z, 0.3), "%s: Straße" % f.model)
			for lot in town.lots:
				assert_false(TownPlan.footprint(lot).has_point(Vector2(p.x, p.z)), "%s: Parzelle %s" % [f.model, lot.id])
		var mid := BacksPlan.at(town.layout, f.wall, rect.get_center().x, rect.get_center().y, 0.0).origin
		assert_true(spots.ways.at(Vector2(mid.x, mid.z), minf(rect.size.x, rect.size.y) * 0.5).is_empty(), "%s: Gehweg" % f.model)


func test_frueher_aufgestellte_deko_ist_nicht_im_weg() -> void:
	add_child_autofree(Camera3D.new())
	var spots := DecorSpots.new(town)
	for group: GDScript in [ShopsDecor, CityDecor, IndustryDecor, HomesDecor, OutdoorDecor, CoolingDecor, CountryDecor,
			SubstationDecor, YardDecor]:
		add_child_autofree(group.new(spots))
	for f in plan.footprints(town.layout):
		var mid: Vector2 = (f.rect as Rect2).get_center()
		var p := BacksPlan.at(town.layout, f.wall, mid.x, mid.y, 0.0).origin
		assert_false(spots.is_taken(Vector2(p.x, p.z), minf(f.rect.size.x, f.rect.size.y) * 0.5), "%s steht in anderer Deko" % f.model)


func test_paketplaetze_bleiben_frei() -> void:
	var yard := TownPlan.HALL + Hall.PARCEL_SPOT
	var front := TownPlan.SHOP + Vector3(0, 0, BacksPlan.SHOP_BACK - Shop.BUILDING.z - 1.9)
	var zone := Rect2(front.x - Shop.ZONE_SIZE.x * 0.5, front.z - Shop.ZONE_SIZE.z * 0.5, Shop.ZONE_SIZE.x, Shop.ZONE_SIZE.z)
	for f in plan.footprints(town.layout):
		var rect: Rect2 = f.rect
		for corner: Vector2 in [rect.position, rect.end, Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y)]:
			var p := BacksPlan.at(town.layout, f.wall, corner.x, corner.y, 0.0).origin
			assert_gt(Vector2(p.x - yard.x, p.z - yard.z).length(), 2.5, "%s am Paketplatz der Halle" % f.model)
			assert_false(zone.has_point(Vector2(p.x, p.z)), "%s in der Abholzone" % f.model)


func test_boden_ist_eben_unter_dem_was_steht() -> void:
	for f in plan.footprints(town.layout):
		var rect: Rect2 = f.rect
		for corner: Vector2 in [rect.position, rect.end]:
			var p := BacksPlan.at(town.layout, f.wall, corner.x, corner.y, 0.0).origin
			assert_almost_eq(town.layout.height(p.x, p.z), p.y, 0.03, "%s schwebt oder steckt" % f.model)


func test_tafeln_ueberdecken_sich_nicht_und_haengen_an_der_wand() -> void:
	for wall: StringName in BacksPlan.BOARDS:
		var seen: Array[Rect2] = []
		for b: Array in BacksPlan.BOARDS[wall]:
			var m := ModelShelf.take(BacksPlan.FILE, b[0])
			var box := m.mesh.get_aabb()
			m.free()
			var rect := Rect2(float(b[1]) - box.size.x * 0.5, float(b[3]) - box.size.y * 0.5, box.size.x, box.size.y)
			for other in seen:
				assert_false(rect.intersects(other), "%s an %s" % [b[5][0][0], wall])
			seen.append(rect)
			assert_between(float(b[3]), 0.9, 3.2, "%s hängt in Lesehöhe" % b[5][0][0])


func test_schrift_schaut_von_der_wand_weg() -> void:
	assert_gt(plan.texts.size(), 25)
	for t in plan.texts:
		var xf: Transform3D = t.xf
		assert_almost_eq(xf.basis.determinant(), 1.0, 0.01, "%s ist gespiegelt" % t.text)
		var home: Vector3 = {&"hall": TownPlan.HALL, &"shop": TownPlan.SHOP + Vector3(0, 0, BacksPlan.SHOP_BACK * 0.5),
			&"casino": TownPlan.CASINO + Vector3(0, 0, Casino.DEPTH * 0.5)}[t.site]
		var away := xf.origin - home
		assert_gt(xf.basis.z.dot(Vector3(away.x, 0, away.z)), 0.0, "%s liest man von außen" % t.text)


func test_hoechstens_zwei_lampen_je_gebaeude() -> void:
	var count := {}
	for wall: StringName in BacksPlan.LAMPS.keys() + [BacksPlan.NEON[0]]:
		var site: StringName = BacksPlan.WALLS[wall][3]
		count[site] = int(count.get(site, 0)) + 1
	for site: StringName in count:
		assert_lte(int(count[site]), 2, "Lampen an %s" % site)


func test_szene_baut_fehlerfrei() -> void:
	add_child_autofree(Camera3D.new())
	var decor := BacksDecor.new(DecorSpots.new(town))
	add_child_autofree(decor)
	var meshes := decor.find_children("*", "MeshInstance3D", true, false)
	assert_between(meshes.size(), 6, 14, "ein bis zwei Netze je Wand")
	for m: MeshInstance3D in meshes:
		assert_gt(m.visibility_range_end, 0.0)
	assert_eq(decor.find_children("*", "Label3D", true, false).size(), plan.texts.size())
	assert_eq(decor.find_children("*", "OmniLight3D", true, false).size(), 0, "ohne Fenster kein Licht")
	assert_push_error_count(0)
