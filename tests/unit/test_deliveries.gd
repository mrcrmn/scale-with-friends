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


func _order(id: int, item: StringName, qty := 1) -> Dictionary:
	return {"id": id, "item_id": item, "qty": qty}


func test_kleinteile_kommen_zusammen_in_einem_paket() -> void:
	var l := Deliveries.loads([_order(1, &"akkuschrauber"), _order(2, &"antistatik_armband"), _order(3, &"cuttermesser")])
	assert_eq(l.size(), 1)
	assert_eq(l[0].id, Deliveries.PARCEL)
	assert_eq(l[0].orders, [1, 2, 3])
	var item := ItemInstance.new(ItemDB.get_item(l[0].id), 7)
	item.extra = l[0].extra
	assert_eq(Deliveries.inside(item).map(func(e: Dictionary) -> StringName: return e.id),
		[&"akkuschrauber", &"antistatik_armband", &"cuttermesser"])


func test_grosse_ware_kommt_einzeln_und_zuerst() -> void:
	var l := Deliveries.loads([_order(1, &"cuttermesser", 2), _order(2, &"gpu_verdia", 2)])
	assert_eq(l.map(func(e: Dictionary) -> StringName: return e.id), [&"karton_gpu", &"karton_gpu", Deliveries.PARCEL])
	assert_eq(l[2].extra[Deliveries.INSIDE].size(), 2)
	assert_eq(l[2].orders, [1], "zwei Stück, eine Bestellung")


func test_volles_paket_macht_ein_zweites_auf() -> void:
	var orders := []
	for i in 3:
		orders.append(_order(i, &"cuttermesser", 4))
	var l := Deliveries.loads(orders)
	assert_eq(l.map(func(e: Dictionary) -> int: return e.extra[Deliveries.INSIDE].size()), [8, 4])


func test_paketinhalt_uebersteht_den_spielstand() -> void:
	var item := ItemInstance.new(ItemDB.get_item(Deliveries.PARCEL), 7)
	item.extra = Deliveries.loads([_order(1, &"akkuschrauber"), _order(2, &"cuttermesser")])[0].extra
	var data: Dictionary = bytes_to_var(var_to_bytes(item.to_dict()))
	var back := ItemInstance.from_dict(data)
	assert_eq(Deliveries.inside(back), Deliveries.inside(item))
	var text: Dictionary = str_to_var(var_to_str(item.to_dict()))
	assert_eq(Deliveries.inside(ItemInstance.from_dict(text)), Deliveries.inside(item))


func test_kaputter_oder_fehlender_inhalt() -> void:
	var item := ItemInstance.new(ItemDB.get_item(Deliveries.PARCEL), 7)
	assert_eq(Deliveries.inside(item), [] as Array[Dictionary], "alter Stand ohne Inhalt")
	assert_eq(Deliveries.inside(null), [] as Array[Dictionary])
	item.extra = {Deliveries.INSIDE: [{"id": "gibt_es_nicht"}, 5, {"id": "cuttermesser"}]}
	assert_eq(Deliveries.inside(item).size(), 1)
	assert_eq(Deliveries.inside(item)[0].order, -1)


func test_oeffnen_erledigt_alle_bestellungen_im_paket() -> void:
	var item := ItemInstance.new(ItemDB.get_item(Deliveries.PARCEL), 7)
	item.extra = Deliveries.loads([_order(4, &"akkuschrauber"), _order(5, &"cuttermesser", 2)])[0].extra
	var d := Deliveries.new()
	assert_eq(d.claim_all(item), [] as Array[int], "nichts gemerkt")
	d.remember(7, 4)
	assert_eq(d.claim_all(item), [4, 5] as Array[int])
	assert_eq(d.claim_all(item), [] as Array[int], "nur einmal")


## Speichern mitten in der Zustellung: Nur was schon als angekommen gilt, muss in den Stand.
func test_rest_einer_zustellung() -> void:
	var parcel := Deliveries.loads([_order(1, &"akkuschrauber"), _order(2, &"cuttermesser")])[0]
	assert_eq(Deliveries.rest_of(parcel, []), {})
	assert_eq(Deliveries.rest_of(parcel, [2]).orders, [2])
	assert_eq(Deliveries.rest_of(parcel, [1, 2]).orders, [1, 2])
	var crate := Deliveries.loads([_order(3, &"gpu_verdia", 2)])[1]
	assert_eq(Deliveries.rest_of(crate, []), {})
	assert_eq(Deliveries.rest_of(crate, [3]), crate, "das zweite Stück einer angekommenen Bestellung")
