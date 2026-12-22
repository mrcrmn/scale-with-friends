extends GutTest
## Tests für Bestellungen und Lieferungen.

const GPU := {"id": &"gpu_verdia", "name": "Verdia T40", "price": 2800.0, "kind": &"paket", "hours": 3.0, "stock": 5}


func _rng(s := 7) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


func test_erste_bestellungen_kommen_sicher() -> void:
	var b := OrderBook.new()
	var offer := GPU.duplicate()
	var o := b.place(offer, 1, 0.0, _rng())
	assert_eq(o.delay_h, 0.0)
	assert_false(o.damaged or o.wrong)
	assert_true(b.step(2.9).is_empty())
	var e := b.step(3.0)
	assert_eq(e[0].type, &"order_arrived")
	assert_true(b.mark_received(o.id))
	assert_false(b.mark_received(o.id), "zweimal abholen geht nicht")


func test_ohne_lagerbestand_dauert_es_laenger() -> void:
	var b := OrderBook.new()
	var offer := GPU.duplicate()
	offer.stock = 0
	var o := b.place(offer, 1, 0.0, _rng())
	assert_almost_eq(float(o.eta_h), 3.0 + OrderBook.BACKORDER_H, 0.001)


func test_verspaetung_wird_angekuendigt() -> void:
	var b := OrderBook.new()
	b.safe_left = 0
	var delayed := {}
	for s in 200:
		var o := b.place(GPU.duplicate(), 1, 0.0, _rng(s))
		if float(o.delay_h) > 0.0:
			delayed = o
			break
	assert_false(delayed.is_empty(), "bei 15 % kommt irgendwann eine Verspätung")
	var e := b.step(3.0)
	var types := e.map(func(x: Dictionary) -> StringName: return x.type)
	assert_has(types, &"order_delayed")
	assert_eq(delayed.status, OrderBook.UNTERWEGS)


func test_reklamation_bringt_ersatz() -> void:
	var b := OrderBook.new()
	b.safe_left = 0
	var bad := {}
	for s in 400:
		var o := b.place(GPU.duplicate(), 1, 0.0, _rng(s))
		if o.wrong or o.damaged:
			bad = o
			break
	assert_false(bad.is_empty())
	var r := b.send_back(bad.id, 5.0, GPU.duplicate())
	assert_false(r.is_empty())
	assert_eq(r.total, 0.0, "Ersatz ist kostenlos")
	assert_false(r.wrong or r.damaged)
	assert_true(b.send_back(bad.id, 5.0, GPU.duplicate()).is_empty(), "nur einmal reklamieren")


func test_speichern_und_laden() -> void:
	var b := OrderBook.new()
	b.place(GPU.duplicate(), 2, 1.0, _rng())
	var c := OrderBook.new()
	c.load_dict(JSON.parse_string(JSON.stringify(b.to_dict())))
	assert_eq(c.open_orders().size(), 1)
	assert_eq(c.get_order(1).item_id, &"gpu_verdia")


func test_bestellung_merkt_sich_den_standort() -> void:
	# Großhandel der Halle liefert an die Halle, nicht an die Garage
	var b := OrderBook.new()
	var offer := GPU.duplicate()
	offer.site = &"hall"
	assert_eq(b.place(offer, 1, 0.0, _rng()).site, &"hall")
	assert_eq(b.place(GPU.duplicate(), 1, 0.0, _rng()).site, &"", "ohne Standort: Garage")


# --- mit Paketbote in der Welt ---

func _types(events: Array[Dictionary]) -> Array:
	return events.map(func(e: Dictionary) -> StringName: return e.type)


func _with_courier() -> OrderBook:
	var b := OrderBook.new()
	b.courier = true
	return b


func test_bote_faehrt_kurz_vor_der_lieferzeit_los() -> void:
	var b := _with_courier()
	var o := b.place(GPU.duplicate(), 1, 0.0, null)
	assert_true(b.step(3.0 - OrderBook.LEAD_H - 0.05).is_empty(), "noch nicht")
	assert_false(b.is_due(o.id))
	var e := b.step(3.0 - OrderBook.LEAD_H + 0.01)
	assert_eq(_types(e), [&"order_due"])
	assert_eq(e[0].order.id, o.id)
	assert_true(b.is_due(o.id))
	assert_true(b.step(3.0).is_empty(), "nur einmal losgeschickt, und angekommen ist noch nichts")
	assert_eq(o.status, OrderBook.UNTERWEGS)


func test_erst_die_uebergabe_zaehlt_als_angekommen() -> void:
	var b := _with_courier()
	var o := b.place(GPU.duplicate(), 1, 0.0, null)
	b.step(2.9)
	assert_false(b.mark_received(o.id), "liegt noch im Van")
	assert_true(b.hand_over(o.id))
	assert_eq(o.status, OrderBook.ANGEKOMMEN)
	assert_false(b.hand_over(o.id), "zweimal abstellen geht nicht")
	assert_true(b.step(20.0).is_empty(), "und kommt auch später nicht noch einmal")
	assert_true(b.mark_received(o.id))


func test_kommt_der_bote_nie_gilt_die_ware_trotzdem_als_da() -> void:
	var b := _with_courier()
	var o := b.place(GPU.duplicate(), 1, 0.0, null)
	b.step(2.9)
	assert_true(b.step(3.0 + OrderBook.GRACE_H - 0.1).is_empty())
	assert_eq(_types(b.step(3.0 + OrderBook.GRACE_H + 0.1)), [&"order_arrived"])
	assert_false(b.hand_over(o.id), "dem Boten bleibt nichts mehr zu tun")


func test_ein_zeitsprung_verliert_keine_bestellung() -> void:
	var b := _with_courier()
	b.place(GPU.duplicate(), 1, 0.0, null)
	assert_eq(_types(b.step(50.0)), [&"order_due", &"order_arrived"], "alles in einem Schritt")


func test_verspaetung_kommt_vor_dem_boten() -> void:
	var b := _with_courier()
	var o := b.place(GPU.duplicate(), 1, 0.0, null)
	o.delay_h = 4.0
	assert_true(b.step(2.9).is_empty(), "wer sich verspätet, fährt noch nicht los")
	assert_eq(_types(b.step(3.0)), [&"order_delayed"])
	assert_true(b.step(6.0).is_empty())
	assert_eq(_types(b.step(7.0 - OrderBook.LEAD_H + 0.01)), [&"order_due"])


func test_abholung_braucht_keinen_boten() -> void:
	var b := _with_courier()
	var offer := GPU.duplicate()
	offer.kind = &"abholung"
	b.place(offer, 1, 0.0, null)
	assert_true(b.step(2.9).is_empty())
	assert_eq(_types(b.step(3.0)), [&"order_arrived"])


func test_laden_mitten_in_der_zustellung_schickt_den_boten_neu_los() -> void:
	var b := _with_courier()
	var o := b.place(GPU.duplicate(), 1, 0.0, null)
	b.step(2.9)
	var d: Dictionary = JSON.parse_string(JSON.stringify(b.to_dict()))
	assert_false(d.has("courier"), "der Schalter gehört der Welt, nicht dem Spielstand")
	var c := OrderBook.new()
	c.courier = true
	c.load_dict(d)
	assert_true(c.courier)
	assert_false(c.is_due(o.id))
	assert_eq(_types(c.step(3.05)), [&"order_due"])
	assert_true(c.hand_over(o.id))
	# Dasselbe ohne Verkehr: die Ware steht einfach da
	var plain := OrderBook.new()
	plain.load_dict(d)
	assert_eq(_types(plain.step(3.05)), [&"order_arrived"])


func test_schalter_aus_wie_immer() -> void:
	var b := OrderBook.new()
	b.place(GPU.duplicate(), 1, 0.0, null)
	assert_true(b.step(2.9).is_empty(), "kein order_due")
	assert_eq(_types(b.step(3.0)), [&"order_arrived"])
