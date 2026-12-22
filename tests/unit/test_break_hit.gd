extends GutTest
## Umfahren: Was trifft der Van, was kostet es, und was merkt sich der Host?

const DT := 1.0 / 120.0


func _piece(id: StringName, at: Vector3, size: Vector3, kind_id := &"mailbox") -> BreakPiece:
	var p := BreakPiece.new(id, BreakTable.of_piece(kind_id), Transform3D(Basis(), at))
	var mesh := BoxMesh.new()
	mesh.size = size
	var b := BreakPiece.Bit.new()
	b.source = mesh.get_mesh_arrays()
	b.xf = Transform3D(Basis(), at + Vector3.UP * size.y * 0.5)
	b.mat = StandardMaterial3D.new()
	p.add(b, mesh.get_aabb())
	return p


func test_trifft_nur_was_im_weg_steht() -> void:
	var van := Transform3D()
	var v := Vector3(0, 0, -12)
	var size := Vector3(0.4, 1.2, 0.4)
	var nose := BreakSync.HALF.z
	assert_true(BreakHit.touches(van, BreakSync.HALF, v, DT, _piece(&"a", Vector3(0, 0, -nose - 0.4), size)), "gleich davor")
	assert_false(BreakHit.touches(van, BreakSync.HALF, v, DT, _piece(&"a", Vector3(0, 0, -nose - 1.5), size)), "noch weit weg")
	assert_false(BreakHit.touches(van, BreakSync.HALF, v, DT, _piece(&"a", Vector3(1.6, 0, -nose), size)), "daneben")
	assert_false(BreakHit.touches(van.translated(Vector3.UP * 3.0), BreakSync.HALF, v, DT, _piece(&"a", Vector3(0, 0, -nose), size)), "im Sprung darüber")


func test_mast_zaehlt_nur_unten() -> void:
	var lamp := _piece(&"lamp", Vector3.ZERO, Vector3(0.2, 5.0, 0.2), &"lamp")
	var arm := BoxMesh.new()
	arm.size = Vector3(3.0, 0.2, 0.2)
	var b := BreakPiece.Bit.new()
	b.source = arm.get_mesh_arrays()
	b.xf = Transform3D(Basis(), Vector3(1.5, 4.9, 0))
	b.mat = StandardMaterial3D.new()
	lamp.add(b, arm.get_aabb())
	assert_gt(lamp.box.size.x, 2.9)
	assert_lt(lamp.low_box().size.x, 0.3, "der Ausleger hängt über dem Van")


func test_tempoverlust_haelt_den_van_nicht_an() -> void:
	for kind in BreakTable.kinds():
		if kind.mode == BreakKind.Mode.HOLDS:
			continue
		assert_lt(BreakHit.loss(kind, kind.min_speed), kind.min_speed * 0.61, kind.id)
		assert_gt(BreakHit.loss(kind, 15.0), 0.0, kind.id)
		assert_between(BreakHit.strength(kind, 15.0), 0.05, 1.0, kind.id)


func test_nur_was_schwer_ist_verbeult_den_van() -> void:
	var dents := {}
	for kind in BreakTable.kinds():
		dents[kind.id] = BreakHit.dent(kind, 50.0 / 3.6)
	assert_lt(dents[&"leicht"], CarDamage.LEAST, "Hütchen")
	assert_between(dents[&"holz"], 0.1, 0.3, "Zaunfeld: Schramme")
	assert_gt(dents[&"laterne"], 0.6, "Laterne: Beule")


func test_zweiter_treffer_biegt_weiter_aber_nie_flach() -> void:
	var kind := BreakTable.of_piece(&"lamp")
	var v := Vector3(0, 0, -15)
	var once := BreakHit.lean(Vector2.ZERO, kind, v)
	var twice := BreakHit.lean(once, kind, v)
	assert_lt(once.y, 0.0, "nach vorn")
	assert_gt(twice.length(), once.length())
	assert_lte(BreakHit.lean(twice, kind, v).length(), BreakHit.LEAN_MAX + 0.001)


# --- Kollision --------------------------------------------------------------------------------

func test_zaunreihe_bekommt_eine_luecke() -> void:
	var row := BoxShape3D.new()
	row.size = Vector3(20, 1.2, 0.1)
	var gap := BreakSolids.share(row, Transform3D(Basis(), Vector3(4, 0.6, 0)), AABB(Vector3(-1, 0, -0.05), Vector3(2, 1.1, 0.1)), 1.1)
	assert_almost_eq(gap, Vector2(-5, -3), Vector2.ONE * 0.01)
	assert_eq(BreakSolids.remains(10.0, [gap]).size(), 2)
	assert_eq(BreakSolids.remains(10.0, [gap, Vector2(-3, -1)]), [Vector2(-10, -5), Vector2(-1, 10)] as Array[Vector2], "zwei Felder nebeneinander, eine Lücke")
	assert_eq(BreakSolids.remains(10.0, [Vector2(-11, 11)]).size(), 0)


func test_eigener_kasten_faellt_ganz_weg_wand_und_boden_bleiben() -> void:
	var low := AABB(Vector3(-0.3, 0, -0.3), Vector3(0.6, 1.2, 0.6))
	var own := BoxShape3D.new()
	own.size = Vector3(0.7, 1.3, 0.7)
	assert_eq(BreakSolids.share(own, Transform3D(Basis(), Vector3.UP * 0.65), low, 1.2), BreakSolids.ALL)
	var wall := BoxShape3D.new()
	wall.size = Vector3(8, 3.0, 0.2)
	assert_eq(BreakSolids.share(wall, Transform3D(Basis(), Vector3(0, 1.5, -0.3)), low, 1.2), BreakSolids.NONE, "Hauswand")
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(6, 0.2, 6)
	assert_eq(BreakSolids.share(floor_box, Transform3D(Basis(), Vector3(0, -0.08, 0)), low, 1.2), BreakSolids.NONE, "Bodenplatte")
	var block := BoxShape3D.new()
	block.size = Vector3(6, 1.2, 4)
	assert_eq(BreakSolids.share(block, Transform3D(Basis(), Vector3(0, 0.6, 0)), low, 1.2), BreakSolids.NONE, "großer Klotz")


func test_pfosten_am_rand_und_baenke_gehoeren_dazu() -> void:
	var line := AABB(Vector3(-1.78, 0, -0.1), Vector3(3.56, 1.3, 0.2))
	var post := BoxShape3D.new()
	post.size = Vector3(0.12, 1.8, 0.12)
	for side: float in [-1.72, 1.72]:
		assert_eq(BreakSolids.share(post, Transform3D(Basis(), Vector3(side, 0.9, 0)), line, 1.9), BreakSolids.ALL, "Wäscheleine")
	assert_eq(BreakSolids.share(post, Transform3D(Basis(), Vector3(2.1, 0.9, 0)), line, 1.9), BreakSolids.NONE, "der Pfosten daneben nicht")
	var bench := BoxShape3D.new()
	bench.size = Vector3(1.8, 0.44, 0.26)
	assert_eq(BreakSolids.share(bench, Transform3D(Basis(), Vector3(0, 0.22, 0.62)), AABB(Vector3(-0.9, 0, -0.75), Vector3(1.8, 0.74, 1.5)), 0.74), BreakSolids.ALL, "Picknicktisch")


func test_kollision_weg_und_wieder_da() -> void:
	var body := StaticBody3D.new()
	add_child_autofree(body)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(12, 1.2, 0.1)
	col.shape = shape
	col.position = Vector3(500, 0.6, 500)
	body.add_child(col)
	await wait_physics_frames(3)
	var solids := BreakSolids.new()
	var space := body.get_world_3d().direct_space_state
	var a := _piece(&"fence", Vector3(500, 0, 500), Vector3(2, 1.1, 0.1))
	var b := _piece(&"fence", Vector3(504, 0, 500), Vector3(2, 1.1, 0.1))
	assert_eq(solids.take(a, space), 1)
	assert_true(col.disabled)
	await wait_physics_frames(3)
	assert_eq(solids.take(b, space), 1, "auch das zweite Feld derselben Reihe")
	await wait_physics_frames(3)
	assert_eq(body.find_children("*", "CollisionShape3D", true, false).size(), 4, "Reihe und drei Reste")
	solids.give_back(a)
	solids.give_back(b)
	await wait_physics_frames(3)
	assert_false(col.disabled)
	assert_eq(body.find_children("*", "CollisionShape3D", true, false).size(), 1)


# --- Buch des Hosts ---------------------------------------------------------------------------

func test_buch_merkt_sich_jedes_stueck_einmal() -> void:
	var book := BreakLog.new()
	assert_true(book.hit(&"bin", Vector3.ZERO, Vector2.ZERO, 5.0))
	assert_false(book.hit(&"bin", Vector3(0.05, 0, 0), Vector2.ZERO, 6.0), "schon weg")
	assert_true(book.hit(&"lamp", Vector3.ONE, Vector2(0.3, 0), 5.0))
	assert_true(book.hit(&"lamp", Vector3.ONE, Vector2(0.6, 0), 7.0), "Gebogenes biegt sich weiter")
	assert_eq(book.entries.size(), 2)
	assert_eq(book.find(&"lamp", Vector3.ONE).lean, Vector2(0.6, 0))


func test_repariert_wird_nach_einem_tag_und_ungesehen() -> void:
	var book := BreakLog.new()
	book.hit(&"bin", Vector3.ZERO, Vector2.ZERO, 5.0)
	var watching := [[Vector3(0, 0, 40), Vector3.FORWARD]]
	var away := [[Vector3(0, 0, 40), Vector3.BACK]]
	assert_eq(book.mend(5.0 + BreakLog.KEEP - 1.0, away).size(), 0, "zu früh")
	assert_eq(book.mend(5.0 + BreakLog.KEEP, watching).size(), 0, "jemand schaut hin")
	assert_eq(book.mend(5.0 + BreakLog.KEEP, [[Vector3(0, 0, 5), Vector3.BACK]]).size(), 0, "zu nah, auch im Rücken")
	assert_eq(book.mend(5.0 + BreakLog.KEEP, away).size(), 1)
	assert_eq(book.entries.size(), 0)


func test_buch_uebersteht_den_spielstand() -> void:
	var book := BreakLog.new()
	book.hit(&"bin", Vector3(1, 2, 3), Vector2.ZERO, 5.0)
	book.hit(&"lamp", Vector3(4, 5, 6), Vector2(0.2, 0.1), 6.0)
	var text := JSON.stringify(JSON.from_native(book.to_save()), "\t", true, true)
	var json := JSON.new()
	json.parse(text)
	var other := BreakLog.new()
	other.load_save(JSON.to_native(json.data))
	assert_eq(other.entries, book.entries)
	other.load_save(null)
	assert_eq(other.entries.size(), 0, "alter Stand ohne Eintrag")
	other.load_save([{"id": 3}, "x", {"id": &"bin", "foot": Vector3.ONE, "lean": Vector2.ZERO}])
	assert_eq(other.entries.size(), 1)


func test_stadt_beschwert_sich_einmal_am_tag() -> void:
	var book := BreakLog.new()
	var told := 0
	for i in 30:
		told += int(book.annoyed(1))
	assert_eq(told, 1)
	for i in BreakLog.COMPLAIN - 1:
		assert_false(book.annoyed(2))
	assert_true(book.annoyed(2))
