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
