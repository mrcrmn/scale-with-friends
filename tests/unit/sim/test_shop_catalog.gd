extends GutTest
## Angebote im Shop: Standorte, Bestand und Preis bei Knappheit, Aufkauf, Spielstand.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")


func _sim() -> GameSim:
	return GameSim.new(Fixture.config_with_hall())


func test_grosshandel_ersetzt_das_garagenangebot_erst_nach_der_miete() -> void:
	var s := _sim()
	assert_almost_eq(float(s.shop.find(&"gpu_verdia", s.sites).price), 2800.0, 0.01)
	assert_eq(s.shop.visible(s.sites).size(), 4)
	s.sites.rent(&"hall")
	assert_almost_eq(float(s.shop.find(&"gpu_verdia", s.sites).price), 2550.0, 0.01)
	assert_eq(s.shop.visible(s.sites).size(), 4, "jeder Gegenstand steht nur einmal da")
	assert_eq(s.shop.find(&"gibt_es_nicht", s.sites), {})


func test_knappheit_trifft_nur_gpus() -> void:
	var c := _sim().shop
	c.limit_gpus(0.5)
	assert_eq(c.stock().values(), [1, 2, -1, -1, 12], "GPU abgerundet halbiert, Server und Unbegrenztes bleiben")
	c.reprice(1.5)
	assert_almost_eq(float(c.offers[0].price), 4200.0, 0.01)
	assert_almost_eq(float(c.offers[1].price), 4200.0, 0.01, "Server zum alten Preis")
	c.refill(1.0)
	c.reprice(1.0)
	assert_eq(c.stock().values(), [3, 2, -1, -1, 24])
	assert_almost_eq(float(c.offers[0].price), 2800.0, 0.01)


func test_aufkauf_rundet_auf_und_meldet_die_stueckzahl() -> void:
	var c := _sim().shop
	assert_eq(c.buy_out_gpus(0.5), 2 + 12)
	assert_eq(c.buy_out_gpus(1.0), 1 + 12)
	assert_eq(c.buy_out_gpus(1.0), 0, "leere Regale")


func test_bestand_ueberlebt_den_spielstand() -> void:
	var c := _sim().shop
	c.buy_out_gpus(1.0)
	var back := _sim().shop
	back.load_stock(c.stock())
	assert_eq(back.stock(), c.stock())
	back.load_stock([7])
	assert_eq(back.stock().values(), [7, 2, -1, -1, 0], "kürzere alte Listen lassen den Rest stehen")
