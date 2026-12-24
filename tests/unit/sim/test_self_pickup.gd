extends GutTest
## Selbst abholen: billiger, sofort da, nie falsch oder kaputt, aber nur, was im Regal liegt.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")


## Das echte Spiel mit allen Angeboten
func _game() -> GameSim:
	var s := GameSim.new(SimConfig.from_site(SimConfig.load_site(), 7))
	s.ledger.cash = 1000000.0
	return s


func test_kostet_weniger_und_ist_sofort_da() -> void:
	var s := _game()
	var before := s.ledger.cash
	var r := s.order(&"gpu_verdia", 2, ShipTo.SHOP)
	assert_true(r.ok)
	assert_eq(r.order.kind, SelfPickup.KIND)
	assert_eq(r.order.shop, SelfPickup.SHOP)
	assert_almost_eq(before - s.ledger.cash, 2.0 * roundf(2800.0 * (1.0 - SelfPickup.SHARE)), 0.01)
	assert_almost_eq(float(r.order.total), before - s.ledger.cash, 0.01, "die Bestellung zeigt, was bezahlt wurde")
	s.step(0.01)
	assert_eq(s.orders.get_order(r.order.id).status, OrderBook.ANGEKOMMEN)
	assert_eq(int(s.find_offer(&"gpu_verdia").stock), 1, "Tresen und Bote teilen sich das Regal")


func test_nie_falsch_kaputt_oder_verspaetet() -> void:
	var s := _game()
	s.orders.safe_left = 0
	for i in 200:
		var o: Dictionary = s.order(&"fan_frostbyte", 1, ShipTo.SHOP).order
		if o.wrong or o.damaged or o.delay_h > 0.0:
			fail_test("Bestellung %d ging schief" % i)
			return
	pass_test("200 Käufe ohne Panne")


func test_schont_die_sicheren_bestellungen_des_einstiegs() -> void:
	var s := _game()
	var safe := s.orders.safe_left
	s.order(&"gpu_verdia", 1, ShipTo.SHOP)
	assert_eq(s.orders.safe_left, safe)


func test_ausverkauft_heisst_ausverkauft() -> void:
	var s := _game()
	var before := s.ledger.cash
	var r := s.order(&"gpu_verdia", 4, ShipTo.SHOP)
	assert_false(r.ok, "nachbestellen kann nur der Bote")
	assert_string_contains(r.reason, "Sold out")
	assert_eq(s.ledger.cash, before)
	assert_true(s.order(&"gpu_verdia", 4).ok)


## Was es nur zum Abholen gibt (der billige DeskJockey), geht immer über den Tresen, zum Listenpreis.
func test_nur_zum_abholen() -> void:
	var s := _game()
	var before := s.ledger.cash
	var r := s.order(&"server_deskjockey_4u")
	assert_eq(r.order.kind, SelfPickup.KIND)
	assert_almost_eq(before - s.ledger.cash, float(s.find_offer(&"server_deskjockey_4u").price), 0.01)


## Mit der Halle übernimmt der Großhandel die Lieferung, am Tresen gibt es die Karte weiter.
func test_grosshandel_ersetzt_den_tresen_nicht() -> void:
	var s := GameSim.new(Fixture.config_with_hall())
	s.funding.seed_done = true
	s.ledger.cash = 1000000.0
	assert_true(s.rent_site(&"hall").ok)
	assert_eq(StringName(s.find_offer(&"gpu_verdia").site), &"hall")
	assert_almost_eq(float(s.order(&"gpu_verdia", 1, ShipTo.SHOP).order.total), 2380.0, 0.01)
	assert_eq(StringName(s.order(&"gpu_verdia").order.site), &"hall")


## Rechenzentrumsware bleibt beim Boten: Der Vorteil gehört dem Anfang.
func test_enterprise_gibt_es_nicht_am_tresen() -> void:
	assert_false(SelfPickup.carries({"kind": &"paket", "enterprise": true}))
	assert_false(SelfPickup.carries({"kind": &"paket", "site": &"hall"}))
	assert_false(SelfPickup.carries({"kind": TurnkeyFloor.KIND}))
	assert_true(SelfPickup.carries({"kind": &"paket"}))
	var s := _game()
	for o: Dictionary in s.shop.offers:
		if bool(o.get("enterprise", false)):
			assert_false(SelfPickup.carries(o), String(o.name))


## Alles vom Tresen passt in den Laderaum des Vans.
func test_passt_in_den_van() -> void:
	var room := VanBody.CARGO_MAX - VanBody.CARGO_MIN
	var n := 0
	for o: Dictionary in _game().shop.offers:
		if not SelfPickup.carries(o):
			continue
		n += 1
		var size := ItemDB.get_item(Deliveries.crate_for(o.id)).size
		assert_true(size.x < room.x and size.y < room.y and size.z < room.z, "%s ist zu groß: %s" % [o.name, size])
	assert_gt(n, 10)


## Der Gast schickt denselben Befehl wie für jeden anderen Ort.
func test_befehl_ueber_das_netz() -> void:
	var s := _game()
	var r := AppCommands.apply(s, {"cmd": "order", "item": "gpu_verdia", "qty": 1, "to": "shop"})
	assert_eq(r.order.kind, SelfPickup.KIND)


func test_shop_zeigt_preis_und_ersparnis() -> void:
	var snap := AppSnapshot.build(_game())
	var row := func(wish: StringName) -> Dictionary:
		return AppViews.shop(snap, wish).filter(func(c: Dictionary) -> bool: return c.id == &"gpu_verdia")[0]
	var bote: Dictionary = row.call(ShipTo.GARAGE)
	assert_eq(bote.price, 2800.0)
	assert_eq(bote.saves, 420.0)
	var tresen: Dictionary = row.call(ShipTo.SHOP)
	assert_true(tresen.pickup)
	assert_eq(tresen.price, 2380.0)
	assert_eq(tresen.max_qty, 3, "nicht mehr, als da ist")
	assert_string_contains(tresen.delivery_text, "Blitzbyte")
	assert_eq(AppViews.quote(snap, &"gpu_verdia", 2, ShipTo.SHOP).total, 4760.0)
