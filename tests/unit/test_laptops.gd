extends GutTest
## Mehrere Laptops: Der nächste, der gerade dasteht, zählt; jeder kennt seinen Standort.


func _laptop(site: StringName, x: float) -> Laptop:
	var l := Laptop.new()
	l.site = site
	l.position.x = x
	add_child_autofree(l)
	return l


func test_der_naechste_der_dasteht() -> void:
	var garage := _laptop(&"garage", 0.0)
	var hall := _laptop(&"hall", 10.0)
	assert_eq(Laptop.nearest(get_tree(), Vector3(9, 0, 0)), hall)
	assert_eq(Laptop.nearest(get_tree(), Vector3(1, 0, 0)), garage)
	hall.set_shown(false)
	assert_eq(Laptop.nearest(get_tree(), Vector3(9, 0, 0)), garage, "der Schreibtisch steht noch nicht")
	assert_eq(hall.process_mode, Node.PROCESS_MODE_DISABLED, "ruht und steht niemandem im Weg")
	assert_eq(Laptop.at_site(get_tree(), &"hall"), hall)
	assert_false(Laptop.any_open(get_tree()))


func test_garagos_kennt_den_standort() -> void:
	assert_eq(_laptop(&"hall", 0.0).os.site, &"hall")


## Zum Einkaufen führt der Weg auch ans Terminal beim Händler, sonst nie.
func test_terminal_nur_zum_einkaufen() -> void:
	var garage := _laptop(&"garage", 0.0)
	var kiosk := _laptop(ShipTo.SHOP, 10.0)
	assert_eq(Laptop.nearest(get_tree(), Vector3(9, 0, 0)), garage)
	assert_eq(Laptop.nearest(get_tree(), Vector3(9, 0, 0), true), kiosk)
	assert_eq(Laptop.nearest(get_tree(), Vector3(1, 0, 0), true), garage)
