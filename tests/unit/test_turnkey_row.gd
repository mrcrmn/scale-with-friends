extends GutTest
## Stellplätze der Fertig-Racks in der Halle: Lage, was im Weg steht und was der Platz je Zustand zeigt.

const ITEMS: Array[StringName] = [&"airack_hive", &"airack_cathedral", &"airack_wafer", &"airack_colossus"]


func test_plaetze_liegen_an_der_gasse_und_ueberschneiden_sich_nicht() -> void:
	var lane: Rect2 = HallPlan.BLOCKED.lane
	var seen: Array[Rect2] = []
	for i: int in TurnkeyFloor.spots_at(TurnkeyFloor.HALL):
		var xf := TurnkeyRow.place(i)
		# Auf dem Platz ist die Kiste gedreht: ihre Tiefe liegt quer zur Halle
		var r := Rect2(xf.origin.x - TurnkeyRack.CRATE_SIZE.z * 0.5, xf.origin.z - TurnkeyRack.CRATE_SIZE.x * 0.5,
			TurnkeyRack.CRATE_SIZE.z, TurnkeyRack.CRATE_SIZE.x)
		assert_true(lane.encloses(r), "Platz %d steht frei von Deko" % (i + 1))
		assert_lt(absf(xf.basis.z.x + signf(xf.origin.x)), 0.01, "Vorderseite zeigt zur Gasse")
		for other in seen:
			assert_false(other.intersects(r), "Platz %d steht frei" % (i + 1))
		seen.append(r)
	assert_gte(2.0 * (TurnkeyRow.X - TurnkeyRack.CRATE_SIZE.z * 0.5), 2.0, "zwei Blobs kommen in der Gasse aneinander vorbei")


func test_was_auf_dem_platz_steht_haelt_die_spedition_auf() -> void:
	var xf := TurnkeyRow.place(0)
	var at := Vector2(xf.origin.x, xf.origin.z)
	assert_true(TurnkeyRow.on_spot(at, xf.origin))
	assert_false(TurnkeyRow.on_spot(at, Vector3(0, 0, xf.origin.z)), "wer in der Gasse steht, stört nicht")
	assert_true(TurnkeyRow.car_on_spot(at, Transform3D(Basis(), Vector3(-0.4, 0.5, 0.0))), "der Van in der Gasse ragt hinein")
	assert_false(TurnkeyRow.car_on_spot(at, Transform3D(Basis(), Vector3(0, 0.5, 9.0))), "vor dem Tor nicht")
	assert_false(TurnkeyRow.car_on_spot(at, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 0.5, 9.0))), "auch quer nicht")


func test_platz_zeigt_kiste_dann_rack() -> void:
	for id in ITEMS:
		var r := _rack()
		assert_false(r.occupied())
		assert_eq(r._body.collision_layer, 0, "durch einen freien Platz läuft man hindurch")
		r.apply({"item": id, "state": TurnkeyFloor.CRATE}, 0, false, 0.0, false)
		assert_true(r.occupied())
		assert_false(r._model.visible, "%s steckt noch in der Kiste" % id)
		assert_not_null(r._crate)
		assert_eq(r._body.collision_layer, 1)
		r.apply({"item": id, "state": TurnkeyFloor.OPEN}, 0, false, 0.0, false)
		assert_true(r._model.visible)
		assert_null(r._crate)
		assert_eq(r._screen.text, "READY")
		r.apply({"item": id, "state": TurnkeyFloor.ON}, 0, true, 560.0, false)
		assert_eq(r._screen.text, "560 CE")
		assert_gt(r._fans.size(), 0, "%s hat Lüfter" % id)
		assert_gt(r._lamps.size(), 0, "%s hat Lichter" % id)
		r.apply({"item": id, "state": TurnkeyFloor.ON}, 2, true, 500.0, false)
		assert_string_contains(r._screen.text, "2 DEAD")
		r.apply({}, 0, false, 0.0, false)
		assert_false(r.occupied(), "verkauft: der Platz ist wieder frei")
		assert_eq(r._body.collision_layer, 0)


## Zwei gleiche Racks nebeneinander: Das rote Blinken des einen darf das andere nicht färben.
func test_jedes_rack_hat_eigene_lichter() -> void:
	var a := _rack()
	var b := _rack()
	for r: TurnkeyRack in [a, b]:
		r.apply({"item": &"airack_hive", "state": TurnkeyFloor.ON}, 0, true, 240.0, false)
	for i in a._lamps.size():
		assert_ne(a._lamps[i][0], b._lamps[i][0])


func test_kiste_geht_auf_und_verschwindet() -> void:
	var r := _rack()
	r.apply({"item": &"airack_hive", "state": TurnkeyFloor.CRATE}, 0, false, 0.0, false)
	var box: Node3D = r._crate
	r.apply({"item": &"airack_hive", "state": TurnkeyFloor.OPEN}, 0, false, 0.0, true)
	assert_true(r._model.visible)
	assert_gt(r._model.position.y, 0.0, "der Schrank steht noch auf der Palette")
	await wait_seconds(2.4)
	assert_false(is_instance_valid(box), "die Kiste ist weg")
	assert_almost_eq(r._model.position.y, 0.0, 0.001, "und der Schrank steht am Boden")


func _rack() -> TurnkeyRack:
	var r := TurnkeyRack.new()
	add_child_autofree(r)
	return r
