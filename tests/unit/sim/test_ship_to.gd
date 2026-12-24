extends GutTest
## Lieferziel: Was wohin darf, was ohne Wunsch gilt, und dass der Host es genauso sieht.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")
const G := ShipTo.GARAGE
const H := ShipTo.HALL
const D := ShipTo.DATACENTER

var garage := {"id": G, "rented": true, "racks": 1}
var hall := {"id": H, "rented": true, "racks": 4}
var center := {"id": D, "rented": true, "racks": 0}
var paket := {"kind": &"paket", "site": &""}
var grosshandel := {"kind": &"paket", "site": H}


func test_karten_und_server_nur_wo_racks_stehen() -> void:
	var all := [garage, hall, center]
	assert_eq(ShipTo.options(&"gpu", all), [G, H] as Array[StringName])
	assert_eq(ShipTo.options(&"server", all), [G, H] as Array[StringName])
	assert_eq(ShipTo.options(&"ac", all), [G, H, D] as Array[StringName], "Kühlgeräte laufen überall")
	var fremd := {"id": H, "rented": false, "racks": 4}
	assert_eq(ShipTo.options(&"gpu", [garage, fremd]), [G] as Array[StringName], "nur eigene Standorte")


func test_wunsch_gilt_auch_fuer_ware_vom_grosshandel() -> void:
	assert_eq(ShipTo.target(paket, &"gpu", [garage, hall], H), H)
	assert_eq(ShipTo.target(grosshandel, &"gpu", [garage, hall], G), G)


func test_ohne_wunsch_bleibt_es_wie_bisher() -> void:
	assert_eq(ShipTo.target(paket, &"gpu", [garage, hall]), &"")
	assert_eq(ShipTo.target(grosshandel, &"gpu", [garage, hall]), H)


func test_wunschort_ohne_rack_weicht_in_die_halle_aus() -> void:
	assert_eq(ShipTo.target(paket, &"gpu", [garage, hall, center], D), H)
	assert_eq(ShipTo.target(paket, &"fan", [garage, hall, center], D), D)
	assert_eq(ShipTo.target(paket, &"gpu", [garage], H), G, "nicht gemietet")


func test_festes_ziel_bleibt_fest() -> void:
	assert_eq(ShipTo.target({"kind": TurnkeyFloor.KIND, "site": D}, TurnkeyFloor.KIND, [garage, hall, center], G), D)
	assert_eq(ShipTo.target({"kind": &"abholung", "site": &""}, &"server", [garage, hall], H), &"")
	assert_eq(ShipTo.target(paket, &"tool", [garage, hall], H), &"", "Werkzeug kommt zur Garage")


## Mit gemieteter Halle; die Fixture-Halle hat Racks.
func _sim() -> GameSim:
	var s := GameSim.new(Fixture.config_with_hall())
	s.funding.seed_done = true
	s.ledger.cash = 1000000.0
	assert_true(s.rent_site(H).ok, "Halle gemietet")
	return s


func test_host_liefert_an_den_gewuenschten_standort() -> void:
	var s := _sim()
	assert_eq(StringName(AppCommands.apply(s, AppCommands.order(&"gpu_verdia", 1, H)).order.site), H)
	assert_eq(StringName(AppCommands.apply(s, AppCommands.order(&"gpu_verdia", 1, G)).order.site), G)
	assert_eq(StringName(AppCommands.apply(s, {"cmd": "order", "item": "gpu_verdia", "to": "mond"}).order.site), H, "Unsinn landet nie im Nirgendwo")


func test_ersatz_kommt_dorthin_wo_die_ware_war() -> void:
	var s := _sim()
	var o: Dictionary = s.order(&"gpu_verdia", 1, G).order
	o.status = OrderBook.ERHALTEN
	o.damaged = true
	assert_eq(StringName(s.return_order(o.id).order.site), G)
	o = s.order(&"gpu_verdia", 1, H).order
	o.status = OrderBook.ERHALTEN
	o.wrong = true
	assert_eq(StringName(s.return_order(o.id).order.site), H)


func test_shop_und_lieferungen_nennen_das_ziel() -> void:
	var s := _sim()
	var snap := AppSnapshot.build(s)
	for it: Dictionary in AppViews.shop(snap, H):
		if it.id == &"gpu_verdia":
			assert_eq(it.to, H)
			assert_string_contains(it.delivery_text, "to the hall")
	var o: Dictionary = s.order(&"gpu_verdia", 1, H).order
	o.status = OrderBook.ANGEKOMMEN
	assert_eq(AppViews.order_row(o, 0.0, {}).status_text, "At the hall door")
	o.site = &""   # Bestellung aus einem älteren Spielstand
	assert_eq(AppViews.order_row(o, 0.0, {}).status_text, "At the front door")
