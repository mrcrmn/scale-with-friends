extends GutTest
## Straßenbau: Ortsstraßen bekommen Gehweg und Zebrastreifen, Schilder kommen aus dem Bausatz.

var builder: RoadBuilder


func before_all() -> void:
	var layout := ValleyLayout.new()
	builder = RoadBuilder.new(GroundPlan.new(TownPlan.new(layout)), GroundLook.new(), GroundProbe.new(layout))
	add_child(builder)


func after_all() -> void:
	builder.free()


func test_jede_strasse_hat_fahrbahn_und_linien() -> void:
	for r in builder.net.roads:
		assert_not_null(builder.get_node_or_null("Fahrbahn_%s" % r.id), "Fahrbahn %s" % r.id)
		if r.surface != RoadNetwork.GRAVEL:
			assert_true(builder.has_node("Linien_%s" % r.id), "Linien %s" % r.id)
		assert_eq(builder.has_node("Gehweg_%s" % r.id), r.kind == RoadNetwork.TOWN, "Gehweg %s" % r.id)


## Zwischen Schotter und Asphalt liegt immer ein Auslauf, sonst nie.
func test_schotter_laeuft_auf_dem_asphalt_aus() -> void:
	var seen := 0
	for ri in builder.net.roads.size():
		for m in builder.junctions.mouths(ri):
			var g := GroundMesh.new()
			builder._spill(g, ri, m)
			var differs := builder.junctions.is_loose(ri) != builder.junctions.is_loose(m.arm.road)
			assert_eq(g.is_empty(), not differs, "Knoten %d" % m.node.id)
			seen += int(differs)
	assert_gt(seen, 3)


func test_flaechen_zeigen_nach_oben() -> void:
	# Vorderseite im Uhrzeigersinn: Sonst wäre die Straße von oben unsichtbar
	var mesh := (builder.get_node("Gehweg_main") as MeshInstance3D).mesh
	var faces := mesh.get_faces()
	for i in range(0, faces.size(), 3):
		var up := (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i]).y
		if up < -0.0001:
			fail_test("Dreieck %d zeigt nach unten" % (i / 3))
			return
	assert_gt(faces.size(), 3000)


func test_gehweg_ist_flach_genug_zum_laufen() -> void:
	var mesh := (builder.get_node("Gehweg_main") as MeshInstance3D).mesh
	for v in mesh.get_faces():
		var on := builder.net.nearest(v.x, v.z)
		assert_lt(v.y - builder.net.height_on(on.road, on.s), 0.15, "Bordstein bleibt niedrig")
		if is_failing():
			return


func test_schilder_stehen_an_den_kreuzungen() -> void:
	var count := {}
	for it in builder._parts:
		count[it.piece] = int(count.get(it.piece, 0)) + 1
	assert_false(count.has(&"sign_yield"), "Verkehrszeichen stellt der SignPlan auf")
	assert_gt(int(count[&"sign_post"]), 3)
	assert_eq(int(count[&"blade_end"]), 2 * int(count[&"blade_mid"]))


func test_linien_aus_einer_liste() -> void:
	var g := GroundMesh.new()
	var ri := 0
	# Schräger Strich, gestrichelte Linie und Pfeilspitze: alles, was eine Kreuzung braucht
	builder._draw_lines(g, ri, [{"path": PackedVector2Array([Vector2(20, 0), Vector2(30, 1.5)]), "width": 0.2}])
	assert_eq(g.verts.size(), 5 * 4, "folgt der Straße in Stücken")
	builder._draw_lines(g, ri, [{"shape": PackedVector2Array([Vector2(20, 1), Vector2(20, 2), Vector2(21, 1.5)])}])
	assert_eq(g.verts.size(), 5 * 4 + 3)
	for i in range(0, g.indices.size(), 3):
		var up := (g.verts[g.indices[i + 2]] - g.verts[g.indices[i]]).cross(g.verts[g.indices[i + 1]] - g.verts[g.indices[i]]).y
		assert_gt(up, 0.0, "zeigt nach oben")
	var piece := RoadBuilder._cut(PackedVector2Array([Vector2(0, 0), Vector2(4, 0), Vector2(8, 0)]), 3.0, 5.0)
	assert_eq(piece, PackedVector2Array([Vector2(3, 0), Vector2(4, 0), Vector2(5, 0)]))


func test_fahrbahn_und_ecken_schliessen_aneinander() -> void:
	# Die Rundung an einer Einmündung beginnt genau dort, wo der gerade Rand aufhört
	for ri in builder.net.roads.size():
		var span := builder._span(ri)
		for m in builder.junctions.mouths(ri):
			for s: float in [m.from, m.to]:
				if s < span.x or s > span.y:
					continue
				var edge := builder._cross(ri, s, m.side * builder._half(ri, s, m.side), RoadBuilder.LIFT)
				var mesh := (builder.get_node("Fahrbahn_%s" % builder.net.roads[ri].id) as MeshInstance3D).mesh
				var hits := 0
				for v in (mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
					hits += int(Vector2(v.x - edge.x, v.z - edge.z).length() < 0.05)
				assert_gt(hits, 1, "Bogen und Rand teilen sich den Punkt an %s bei %.1f" % [builder.net.roads[ri].id, s])


## Linien lesen dieselbe Höhe wie das Netz; am Rand einer Einmündung am Hang liegt es höher als die Mitte.
func test_rand_steigt_nur_an_einmuendungen() -> void:
	var ri := builder.net.roads.find_custom(func(r: Dictionary) -> bool: return r.id == &"towpath")
	var half: float = builder.net.roads[ri].half
	var before := builder._rises
	builder._rises = {[ri, 1.0]: PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(12, 0.1), Vector2(14, 0)])}
	assert_eq(builder._rise(ri, 5.0, half), 0.0)
	assert_almost_eq(builder._rise(ri, 11.0, half), 0.05, 0.0001)
	assert_almost_eq(builder._rise(ri, 12.0, half * 0.5), 0.05, 0.0001, "zur Mitte hin linear")
	assert_eq(builder._rise(ri, 12.0, -half), 0.0, "andere Seite")
	builder._rises = before


func test_fahrbahn_ist_an_der_abbiegespur_breiter() -> void:
	var box := (builder.get_node("Fahrbahn_main") as MeshInstance3D).mesh.get_aabb()
	assert_gt(box.size.z, 9.0, "drei Spuren an der Ampel")


## Vorgartenhecken werden gut einen Meter hoch: Auch der unterste Wegweiser hängt darüber.
func test_wegweiser_haengen_ueber_den_hecken() -> void:
	for count in range(0, RoadBuilder.FINGER_MAX + 1):
		var lift := RoadBuilder.mast_lift(count)
		var lowest := RoadBuilder.FINGER_Y + lift - (count - 1) * RoadBuilder.FINGER_STEP
		assert_gte(lowest, RoadBuilder.FINGER_LOW - 0.001, "%d Wegweiser" % count)
		assert_lt(RoadBuilder.FINGER_Y + lift, RoadBuilder.BLADE_LOW + lift - 0.3, "Straßenschild darüber frei")
	assert_eq(RoadBuilder.mast_lift(1), 0.0, "ein einzelner Wegweiser braucht keinen höheren Mast")
