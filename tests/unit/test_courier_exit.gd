extends GutTest
## Rückweg des Paketboten: andere Tür, wenn eine zugestellt ist, und verschwinden nur ungesehen.

const AT := Vector3(0, 0, 0)


func _viewer(pos: Vector3, look: Vector3) -> TrafficSpawner.Viewer:
	return TrafficSpawner.Viewer.new(pos, look.normalized())


func _hidden(list: Array, covered := false) -> bool:
	var viewers: Array[TrafficSpawner.Viewer] = []
	viewers.assign(list)
	return CourierExit.hidden(AT, viewers, func(_a: Vector3, _b: Vector3) -> bool: return covered)


func test_wer_hinsieht_sieht_ihn() -> void:
	assert_false(_hidden([_viewer(Vector3(0, 0, 20), Vector3.FORWARD)]))
	assert_false(_hidden([_viewer(Vector3(0, 0, 20), Vector3(1, 0, -1))]), "auch am Bildrand")
	assert_true(_hidden([_viewer(Vector3(0, 0, 20), Vector3.BACK)]), "umgedreht")
	assert_false(_hidden([_viewer(Vector3(0, 0, 3), Vector3.BACK)]), "ganz nah zählt immer")
	assert_true(_hidden([_viewer(Vector3(0, 0, 200), Vector3.FORWARD)]), "weit weg")
	assert_true(_hidden([]))


func test_hinter_einer_wand_ist_er_unsichtbar() -> void:
	assert_true(_hidden([_viewer(Vector3(0, 0, 3), Vector3.FORWARD)], true))


func test_ein_einziger_zuschauer_genuegt() -> void:
	assert_false(_hidden([_viewer(Vector3(0, 0, 20), Vector3.BACK), _viewer(Vector3(-15, 0, 0), Vector3.RIGHT)]))


func test_schaut_eine_ecke_heraus_ist_er_zu_sehen() -> void:
	var viewers: Array[TrafficSpawner.Viewer] = [_viewer(Vector3(0, 0, 10), Vector3.FORWARD)]
	assert_false(CourierExit.hidden(AT, viewers, func(_a: Vector3, b: Vector3) -> bool: return b.x < 0.4))


func test_nimmt_die_naechste_tuer_wenn_eine_zugestellt_ist() -> void:
	var car: CarData = null
	for i in CarLooks.cars().size():
		if CarLooks.car(i).id == Courier.VAN:
			car = CarLooks.car(i)
	var doors := CourierExit.doors(CourierService.DOOR, car.width, car.span)
	assert_eq(doors[0], CourierService.DOOR, "am liebsten die Schiebetür")
	var from := Vector3(9, 0, 1)
	var path := CourierPath.new(PackedVector3Array([from, Vector3.ZERO]))
	var hull := Transform3D(Basis(), Vector3(0, 0, (car.span.x + car.span.y) * 0.5))
	path.block_box(hull, Vector3(car.width, 2, car.length()), CourierPath.BODY - 0.1)
	for d in doors:
		assert_true(CourierPath.reaches(path.find(from, d), d), "Tür bei %s" % d)
	path.block_box(Transform3D(Basis(), doors[0]), Vector3(1.4, 1, 1.4))
	assert_false(CourierPath.reaches(path.find(from, doors[0]), doors[0]))
	assert_true(CourierPath.reaches(path.find(from, doors[1]), doors[1]), "dann eben hinten")
