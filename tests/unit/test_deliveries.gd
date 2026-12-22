extends GutTest
## Kurierlieferungen: richtige Kiste, Zustand, einmaliges Abholen.


func test_gpu_kommt_im_karton() -> void:
	assert_eq(Deliveries.crate_for(&"gpu_verdia"), &"karton_gpu")
	assert_eq(Deliveries.crate_for(&"fan_frostbyte"), &"karton_fan")
	assert_eq(Deliveries.crate_for(&"ac_split"), &"karton_ac")


func test_ohne_karton_kommt_das_teil() -> void:
	assert_eq(Deliveries.crate_for(&"akkuschrauber"), &"akkuschrauber")


func test_beschaedigt_und_falsch() -> void:
	var p := Deliveries.parcel_for({"item_id": &"gpu_verdia", "damaged": true, "wrong": false})
	assert_eq(p.id, &"karton_gpu")
	assert_almost_eq(p.condition, Deliveries.DAMAGED_CONDITION, 0.001)
	var w := Deliveries.parcel_for({"item_id": &"gpu_verdia", "damaged": false, "wrong": true})
	assert_ne(w.id, &"karton_gpu")
	assert_almost_eq(w.condition, 1.0, 0.001)


func test_abholen_nur_einmal() -> void:
	var d := Deliveries.new()
	d.remember(5, 2)
	assert_eq(d.claim(5), 2)
	assert_eq(d.claim(5), -1)
	assert_eq(d.claim(99), -1)


## Der Rack-Karton fiel auf Cutter und Armband und drückte sie durch den Boden: Jedes Paket steht frei.
func test_pakete_stehen_nie_aufeinander() -> void:
	var taken: Array[Rect2] = []
	for id: StringName in [&"cuttermesser", &"akkuschrauber", &"antistatik_armband", &"rack_kit", &"karton_gpu",
			&"kiste_deskjockey", &"karton_fan", &"karton_ac"]:
		var size := ItemDB.get_item(id).size
		var area := Deliveries.footprint(Transform3D(Basis(Vector3.UP, 0.4), Vector3.ZERO), size)
		var spot := Deliveries.free_spot(area.size, taken)
		assert_true(spot.is_finite(), "%s findet Platz" % id)
		area.position += spot
		for r in taken:
			assert_false(r.intersects(area), "%s steht auf etwas anderem" % id)
		taken.append(area)


func test_erstes_paket_steht_am_abstellpunkt_und_volle_flaeche_wird_gemeldet() -> void:
	assert_eq(Deliveries.free_spot(Vector2.ONE * 0.3, []), Vector2.ZERO)
	var full: Array[Rect2] = [Rect2(-20, -20, 40, 40)]
	assert_false(Deliveries.free_spot(Vector2.ONE * 0.3, full).is_finite())


func test_grundflaeche_folgt_der_drehung() -> void:
	var r := Deliveries.footprint(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(1, 0, 2)), Vector3(1.0, 0.2, 0.4))
	assert_almost_eq(r.size.x, 0.4, 0.001)
	assert_almost_eq(r.size.y, 1.0, 0.001)
	assert_almost_eq(r.get_center().x, 1.0, 0.001)
	assert_almost_eq(r.get_center().y, 2.0, 0.001)
