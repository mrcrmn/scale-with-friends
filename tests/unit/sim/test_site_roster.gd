extends GutTest
## Standorte: Mietvertrag, eigenes Stromnetz und Klima je Standort.


func _roster() -> SiteRoster:
	var r := SiteRoster.new()
	r.add({"id": &"garage", "name": "Garage", "tier": 1, "circuits": 3}, true)
	r.add({"id": &"hall", "name": "Hall", "tier": 2, "rent_month": 7200.0, "deposit": 1000.0,
		"unlock": &"seed", "circuits": 6, "circuit_kw": 32.0, "site_kw": 250.0, "k_walls": 2.0}, false)
	return r


func test_garage_is_main_and_rented() -> void:
	var r := _roster()
	assert_eq(r.resolve(&""), &"garage")
	assert_true(r.is_rented(&"garage"))
	assert_false(r.is_rented(&"hall"))
	assert_eq(r.max_tier(), 1)


func test_each_site_has_own_grid_and_cooling() -> void:
	var r := _roster()
	assert_eq(r.grid_of(&"hall").circuits.size(), 6)
	assert_eq(r.grid_of(&"").circuits.size(), 3)
	assert_almost_eq(r.cooling_of(&"hall").k_walls, 2.0, 0.001)
	assert_almost_eq(r.cooling_of(&"garage").k_walls, Cooling.K_WALLS, 0.001)


func test_rent_needs_seed_round() -> void:
	var r := _roster()
	assert_ne(r.rent_problem(&"hall", {"seed": false}), "")
	assert_eq(r.rent_problem(&"hall", {"seed": true}), "")
	assert_true(r.rent(&"hall"))
	assert_false(r.rent(&"hall"), "zweimal mieten geht nicht")
	assert_eq(r.max_tier(), 2)
	assert_almost_eq(r.rent_per_hour(), 10.0, 0.001, "7200 € / 720 h")


func test_save_roundtrip() -> void:
	var r := _roster()
	r.rent(&"hall")
	r.cooling_of(&"hall").temp = 33.0
	r.grid_of(&"hall").circuits[2].tripped = true
	var r2 := _roster()
	r2.load_dict(JSON.parse_string(JSON.stringify(r.to_dict())))
	assert_true(r2.is_rented(&"hall"))
	assert_almost_eq(r2.cooling_of(&"hall").temp, 33.0, 0.01)
	assert_true(r2.grid_of(&"hall").circuits[2].tripped)
	assert_true(r2.is_rented(&"garage"), "Hauptstandort bleibt gemietet")


func test_bigger_room_cools_better() -> void:
	var garage := Cooling.new()
	var hall := Cooling.new()
	hall.k_walls = 2.0
	hall.heat_capacity = 3.0
	assert_lt(hall.equilibrium(20.0, 20.0), garage.equilibrium(20.0, 20.0))
