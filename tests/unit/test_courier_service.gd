extends GutTest
## Zustellung ohne Verkehr und Szene: was in den Spielstand gehört, was nach dem Laden dasteht und
## was ein Gast damit anfängt.


class FakeWorld extends Node:
	var placed: Array[Dictionary] = []
	var served := []
	var traffic := self

	func parcel_place(_site: StringName) -> Transform3D:
		return Transform3D()

	func free_place(place: Transform3D, _size: Vector3) -> Transform3D:
		return place

	func place_load(piece: Dictionary, _xf: Transform3D) -> void:
		placed.append(piece)

	func serve(id: int, open: bool, away: bool) -> void:
		served.append([id, open, away])


var world: FakeWorld
var service: CourierService


func before_each() -> void:
	world = autofree(FakeWorld.new())
	service = autofree(CourierService.new(world))


func _tour(orders: Array, handed: Array) -> CourierService.Tour:
	var t := CourierService.Tour.new()
	t.site = Garage.SITE
	t.loads = Deliveries.loads(orders)
	t.handed = handed
	service.tours[t.site] = t
	return t


func test_der_postvan_ist_im_fuhrpark() -> void:
	assert_gte(service._van, 0)


func test_gleichzeitig_faellige_bestellungen_teilen_sich_eine_fahrt() -> void:
	service.send({"id": 1, "item_id": &"cuttermesser"})
	service.send({"id": 2, "item_id": &"akkuschrauber", "site": Hall.SITE})
	service.send({"id": 3, "item_id": &"akkuschrauber", "site": Garage.SITE})
	assert_eq(service.tours.size(), 2, "je Standort eine")
	assert_eq(service.tours[Garage.SITE].orders.map(func(o: Dictionary) -> int: return o.id), [1, 3])


func test_nichts_ausgeliefert_nichts_im_stand() -> void:
	_tour([{"id": 1, "item_id": &"gpu_verdia", "qty": 3}, {"id": 2, "item_id": &"cuttermesser"}], [])
	assert_eq(service.to_save(), [], "das Bestellbuch schickt nach dem Laden eine neue Fahrt")


func test_angefangene_bestellung_steht_nach_dem_laden_vollstaendig_da() -> void:
	var t := _tour([{"id": 1, "item_id": &"gpu_verdia", "qty": 3}, {"id": 2, "item_id": &"cuttermesser"}], [1])
	t.loads.pop_front()                    # das erste Stück steht schon als Gegenstand in der Welt
	var saved: Array = str_to_var(var_to_str(service.to_save()))
	assert_eq(saved.size(), 2, "zwei Kartons; das Messer ist noch unterwegs")
	service.apply_save(saved)
	assert_eq(world.placed.map(func(e: Dictionary) -> StringName: return e.id), [&"karton_gpu", &"karton_gpu"])


func test_alte_und_fremde_staende() -> void:
	service.apply_save(null)
	service.apply_save([])
	service.apply_save([{"site": &"garage", "load": {"id": &"gibt_es_nicht", "orders": [1]}}])
	assert_eq(world.placed.size(), 0)


func test_gast_uebernimmt_den_stand_des_vans() -> void:
	service.apply_snapshot(null)
	service.apply_snapshot([{"site": &"garage"}, {"site": &"hall", "car": [9, true, false]}])
	assert_eq(world.served, [[9, true, false]])
	assert_eq(service.couriers.size(), 0)


func test_auch_grosse_bestellungen_brauchen_hoechstens_fuenf_gaenge() -> void:
	for pieces in range(1, 41):
		var left := pieces
		var walks := 0
		while left > 0:
			var n := CourierService.batch(left, walks)
			assert_between(n, 1, left)
			left -= n
			walks += 1
		assert_eq(walks, mini(pieces, CourierService.TRIPS), "%d Stücke" % pieces)
	assert_eq(CourierService.batch(3, 9), 3, "kam noch etwas dazu: alles auf einmal")
