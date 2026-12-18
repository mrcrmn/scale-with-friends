extends GutTest

var rack: RackModel


func before_each() -> void:
	rack = RackModel.new()


func test_leer_mit_42_he() -> void:
	assert_eq(RackModel.UNITS, 42)
	assert_eq(rack.used_units(), 0)
	assert_true(rack.can_place(1, 42))
	assert_false(rack.can_place(1, 43))
	assert_false(rack.can_place(0, 1))
	assert_false(rack.can_place(42, 2))


func test_platzieren_und_belegen() -> void:
	assert_true(rack.place(10, &"server_racklord_2u", 20, 2, 90.0, 4))
	assert_eq(rack.used_units(), 2)
	assert_eq(rack.device_at(20), 10)
	assert_eq(rack.device_at(21), 10)
	assert_eq(rack.device_at(22), 0)
	assert_false(rack.can_place(21, 2), "überlappt")
	assert_false(rack.place(11, &"server_racklord_2u", 19, 2, 90.0), "überlappt HE 20")
	assert_false(rack.place(10, &"server_racklord_2u", 30, 2, 90.0), "uid schon verbaut")


func test_freier_platz_nahe_arbeitshoehe() -> void:
	assert_eq(rack.first_free(2, 20), 20)
	rack.place(1, &"x", 20, 2, 50.0)
	var u := rack.first_free(2, 20)
	assert_true(u == 18 or u == 22, "neben dem belegten Platz, war %d" % u)
	var full := RackModel.new()
	full.place(1, &"x", 1, 42, 50.0)
	assert_eq(full.first_free(1), -1)


func test_gpu_einbauen() -> void:
	rack.place(5, &"server_racklord_2u", 20, 2, 80.0, 2)
	assert_eq(rack.free_gpu_slots(5), 2)
	assert_true(rack.install_gpu(5, 100, 90.0))
	assert_false(rack.install_gpu(5, 100, 90.0), "gleiche GPU nicht doppelt")
	assert_true(rack.install_gpu(5, 101, 70.0, true))
	assert_false(rack.install_gpu(5, 102, 70.0), "keine Plätze mehr")
	assert_false(rack.install_gpu(99, 103, 70.0), "unbekannter Server")
	assert_gt(rack.failure_multiplier(5), QualityScore.failure_multiplier(80.0), "beschädigte GPU erhöht Ausfallrate")


func test_entfernen() -> void:
	rack.place(5, &"x", 1, 3, 80.0)
	assert_true(rack.remove(5))
	assert_eq(rack.used_units(), 0)
	assert_false(rack.remove(5))


func test_hoehe_umrechnen() -> void:
	assert_eq(RackModel.unit_y(1), 0.0)
	assert_almost_eq(RackModel.unit_y(43), 42 * 0.04445, 0.0001)
	assert_eq(RackModel.unit_at_height(0.0), 1)
	assert_eq(RackModel.unit_at_height(RackModel.unit_y(20) + 0.01), 20)
	assert_eq(RackModel.unit_at_height(99.0), 42)


func test_serialisierung_fuer_spaeten_beitritt() -> void:
	rack.place(5, &"server_racklord_2u", 20, 2, 80.0, 4)
	rack.install_gpu(5, 7, 66.0)
	var copy := RackModel.new()
	copy.from_dict(rack.to_dict())
	assert_eq(copy.device_at(21), 5)
	assert_eq(copy.used_units(), 2)
	assert_eq(copy.free_gpu_slots(5), 3)
