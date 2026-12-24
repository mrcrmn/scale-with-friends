extends GutTest
## Läden zum Reingehen: aus dem Regal nehmen, zurücklegen, an der Kasse alles zusammen bezahlen.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")
const BLITZ := StoreShelf.BLITZBYTE


## Das echte Spiel mit allen Angeboten
func _game() -> GameSim:
	var s := GameSim.new(SimConfig.from_site(SimConfig.load_site(), 7))
	s.ledger.cash = 1000000.0
	return s


func _stock(s: GameSim, id: StringName) -> int:
	return int(s.store_offer(id).stock)


func test_kostet_weniger_und_man_hat_es_sofort() -> void:
	var s := _game()
	var before := s.ledger.cash
	assert_true(s.take_from_shelf(&"gpu_verdia", 11).ok)
	assert_true(s.take_from_shelf(&"gpu_verdia", 12).ok)
	s.market.released = true
	assert_true(s.take_from_shelf(&"gpu_hodler", 13).ok)
	assert_true(s.take_from_shelf(&"antistatik_armband", 14).ok)
	assert_eq(s.ledger.cash, before, "genommen ist noch nicht bezahlt")
	var bill := s.shelves.bill(BLITZ)
	assert_eq(int(bill.count), 3, "das Armband gehört in den Baumarkt")
	assert_eq(bill.lines.size(), 2, "gleiche Stücke stehen in einer Zeile")
	assert_almost_eq(float(bill.total), 2.0 * roundf(2800.0 * 0.85) + roundf(1250.0 * 0.85), 0.01)
	var r := s.pay_store(BLITZ)
	assert_true(r.ok)
	assert_eq(r.uids, [11, 12, 13] as Array[int])
	assert_almost_eq(before - s.ledger.cash, float(bill.total), 0.01)
	assert_eq(s.shelves.cart.keys(), [14], "bezahlt wird nur, was aus diesem Laden kommt")
	assert_eq(s.orders.orders.map(func(o: Dictionary) -> StringName: return o.status), [OrderBook.ERHALTEN, OrderBook.ERHALTEN], "steht in der Liste, kommt aber kein zweites Mal")
	s.step(0.5)
	assert_eq(s.take_events().filter(func(e: Dictionary) -> bool: return e.type == &"order_arrived").size(), 0)


## Regal und Bote teilen sich einen Bestand, und was jemand in der Hand hat, ist weg.
func test_ein_bestand_fuer_regal_und_bote() -> void:
	var s := _game()
	assert_eq(_stock(s, &"gpu_verdia"), 3)
	for uid in [1, 2, 3]:
		assert_true(s.take_from_shelf(&"gpu_verdia", uid).ok)
	assert_eq(int(s.find_offer(&"gpu_verdia").stock), 0)
	var r := s.take_from_shelf(&"gpu_verdia", 4)
	assert_false(r.ok)
	assert_string_contains(r.reason, "Sold out")
	assert_true(s.put_back(2))
	assert_false(s.put_back(2), "nur einmal")
	assert_eq(_stock(s, &"gpu_verdia"), 1)
	assert_true(s.take_from_shelf(&"gpu_verdia", 4).ok)


func test_dasselbe_stueck_nur_einmal() -> void:
	var s := _game()
	assert_true(s.take_from_shelf(&"gpu_verdia", 1).ok)
	assert_false(s.take_from_shelf(&"gpu_verdia", 1).ok)
	assert_eq(_stock(s, &"gpu_verdia"), 2)


## Über Nacht wird aufgefüllt. Kommt dann noch ein Stück zurück, liegt nicht mehr da als sonst.
func test_zurueck_ins_volle_regal() -> void:
	var s := _game()
	s.take_from_shelf(&"gpu_verdia", 1)
	s.shop.refill(1.0)
	assert_true(s.put_back(1))
	assert_eq(_stock(s, &"gpu_verdia"), 3)


func test_unbegrenztes_geht_nie_aus() -> void:
	var s := _game()
	for uid in range(1, 30):
		assert_true(s.take_from_shelf(&"antistatik_armband", uid).ok)
	assert_true(s.put_back(5))
	assert_eq(_stock(s, &"antistatik_armband"), -1)


## Reicht das Geld nicht, wird gar nichts gebucht und alles bleibt genommen.
func test_alles_oder_nichts() -> void:
	var s := _game()
	s.ledger.cash = 3000.0
	s.ledger.credit_limit = 0.0
	for uid in [1, 2, 3]:
		s.take_from_shelf(&"gpu_verdia", uid)
	var r := s.pay_store(BLITZ)
	assert_false(r.ok)
	assert_eq(s.ledger.cash, 3000.0)
	assert_eq(s.shelves.cart.size(), 3)
	assert_true(s.orders.orders.is_empty())
	s.put_back(2)
	s.put_back(3)
	assert_true(s.pay_store(BLITZ).ok)
	assert_false(s.pay_store(BLITZ).ok, "danach gibt es nichts mehr zu bezahlen")


## Es gilt der Preis vom Schild, auch wenn die Karten bis zur Kasse teurer werden.
func test_preis_gilt_ab_dem_griff() -> void:
	var s := _game()
	s.take_from_shelf(&"gpu_verdia", 1)
	s.shop.reprice(2.0)
	s.take_from_shelf(&"gpu_verdia", 2)
	assert_almost_eq(float(s.shelves.bill(BLITZ).total), 2380.0 + 4760.0, 0.01)


func test_schont_die_sicheren_bestellungen_des_einstiegs() -> void:
	var s := _game()
	var safe := s.orders.safe_left
	s.take_from_shelf(&"gpu_verdia", 1)
	s.pay_store(BLITZ)
	assert_eq(s.orders.safe_left, safe)


## Mit der Halle übernimmt der Großhandel die Lieferung, im Regal steht die Karte weiter.
func test_grosshandel_ersetzt_das_regal_nicht() -> void:
	var c := Fixture.config_with_hall()
	c.catalog[0].store = BLITZ
	var s := GameSim.new(c)
	s.funding.seed_done = true
	s.ledger.cash = 1000000.0
	assert_true(s.rent_site(&"hall").ok)
	assert_eq(StringName(s.find_offer(&"gpu_verdia").site), &"hall")
	assert_almost_eq(StoreShelf.price(s.store_offer(&"gpu_verdia")), 2380.0, 0.01)
	assert_eq(StringName(s.order(&"gpu_verdia").order.site), &"hall")


## Neue Karten stehen erst im Regal, wenn es sie auch im Laptop gibt.
func test_erst_freigeschaltet() -> void:
	var s := _game()
	assert_true(s.store_offer(&"gpu_verdia_tri").is_empty())
	assert_false(s.take_from_shelf(&"gpu_verdia_tri", 1).ok)
	s.funding.seed_done = true
	assert_false(s.store_offer(&"gpu_verdia_tri").is_empty())


## Je Warenklasse ein Laden. Rechenzentrumsware bleibt beim Boten, und alles aus dem Regal passt in den
## Laderaum des Vans.
func test_sortiment() -> void:
	const SELLS := {&"gpu": StoreShelf.BLITZBYTE, &"server": StoreShelf.RACKLORD, &"tool": StoreShelf.BLISS, &"rack": StoreShelf.BLISS,
		&"fan": StoreShelf.FROSTBYTE, &"ac": StoreShelf.FROSTBYTE}
	var room := VanBody.CARGO_MAX - VanBody.CARGO_MIN
	var s := _game()
	var n := {}
	for o: Dictionary in s.shop.offers:
		var store := StringName(o.get("store", &""))
		if store == &"":
			continue
		n[store] = int(n.get(store, 0)) + 1
		assert_true(StoreShelf.NAMES.has(store), "%s steht in einem unbekannten Laden" % o.name)
		assert_eq(store, SELLS.get(StringName(s.hardware[o.id].kind)), "%s steht im falschen Laden" % o.name)
		assert_false(bool(o.get("enterprise", false)), String(o.name))
		assert_eq(StringName(o.get("site", &"")), &"", "Großhandel steht in keinem Regal")
		var size := ItemDB.get_item(Deliveries.crate_for(o.id)).size
		assert_true(size.x < room.x and size.y < room.y and size.z < room.z, "%s ist zu groß: %s" % [o.name, size])
	assert_eq(n, {StoreShelf.BLISS: 9, StoreShelf.BLITZBYTE: 5, StoreShelf.RACKLORD: 3, StoreShelf.FROSTBYTE: 4})


## Der Gast sieht über den Spiegel, was genommen ist. Ein Spielstand legt es zurück.
func test_spiegel_und_spielstand() -> void:
	var s := _game()
	s.take_from_shelf(&"gpu_verdia", 7)
	var guest := _game()
	guest.load_dict(s.to_dict())
	assert_eq(int(guest.shelves.bill(BLITZ).count), 1)
	assert_eq(_stock(guest, &"gpu_verdia"), 2)
	guest.clear_carts()
	assert_eq(int(guest.shelves.bill(BLITZ).count), 0)
	assert_eq(_stock(guest, &"gpu_verdia"), 3)


func test_laptop_nennt_laden_und_ersparnis() -> void:
	var snap := AppSnapshot.build(_game())
	var row := func(id: StringName) -> Dictionary:
		return AppViews.shop(snap).filter(func(c: Dictionary) -> bool: return c.id == id)[0]
	var card: Dictionary = row.call(&"gpu_verdia")
	assert_eq(card.price, 2800.0)
	assert_eq(card.saves, 420.0)
	assert_eq(card.store, BLITZ)
	assert_string_contains(card.store_text, "Blitzbyte")
	assert_eq(row.call(&"rack_kit").store, StoreShelf.BLISS)
	assert_eq(row.call(&"lachgas").store, &"", "das gibt es nur beim Boten")
	assert_eq(row.call(&"lachgas").saves, 0.0)
