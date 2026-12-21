extends GutTest
## Straßenbau: Ortsstraßen bekommen Gehweg und Zebrastreifen, Schilder kommen aus dem Bausatz.

var builder: RoadBuilder


func before_all() -> void:
	builder = RoadBuilder.new(ValleyLayout.new())
	add_child(builder)


func after_all() -> void:
	builder.free()


func test_jede_strasse_hat_fahrbahn_und_linien() -> void:
	for r in builder.net.roads:
		assert_not_null(builder.get_node_or_null("Fahrbahn_%s" % r.id), "Fahrbahn %s" % r.id)
		assert_not_null(builder.get_node_or_null("Linien_%s" % r.id), "Linien %s" % r.id)
		assert_eq(builder.has_node("Gehweg_%s" % r.id), r.kind == RoadNetwork.TOWN, "Gehweg %s" % r.id)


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
	var box := (builder.get_node("Gehweg_birch_n") as MeshInstance3D).mesh.get_aabb()
	assert_lt(box.end.y, 0.15, "Bordstein bleibt niedrig")


func test_schilder_stehen_an_den_kreuzungen() -> void:
	var count := {}
	for it in builder._parts:
		count[it.piece] = int(count.get(it.piece, 0)) + 1
	assert_eq(int(count[&"sign_yield"]), 4, "je Einmündung ein Vorfahrtsschild")
	assert_gt(int(count[&"sign_post"]), 3)
	assert_eq(int(count[&"blade_end"]), 2 * int(count[&"blade_mid"]))


func test_zebrastreifen_nur_an_ortsstrassen() -> void:
	var mouths: Array[Dictionary] = [{"s": 50.0, "half": 3.0, "side": 1.0, "town": true},
		{"s": 50.0, "half": 3.0, "side": -1.0, "town": true}, {"s": 200.0, "half": 3.5, "side": 1.0, "town": false}]
	assert_eq(RoadBuilder._zebras(mouths).size(), 2, "gegenüberliegende Einmündungen teilen sich die Streifen")
