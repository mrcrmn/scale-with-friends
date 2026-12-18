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
