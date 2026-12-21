extends GutTest
## Angebote mit Freischaltung und Lagerbestand im Spielstand.

const SimFixture := preload("res://tests/unit/sim/sim_fixture.gd")


func _sim() -> GameSim:
	var c := SimFixture.config()
	c.catalog.append({"id": &"gpu_neu", "name": "Neu", "price": 5000.0, "kind": &"paket", "hours": 3.0, "stock": 4, "unlock": &"seed"})
	return GameSim.new(c)


func test_angebot_erst_ab_meilenstein() -> void:
	var s := _sim()
	assert_true(s.find_offer(&"gpu_neu").is_empty())
	assert_false(s.order(&"gpu_neu").ok)
	s.funding.seed_done = true
	assert_eq(int(s.find_offer(&"gpu_neu").stock), 4)


func test_bestand_haengt_am_angebot_nicht_am_listenplatz() -> void:
	var s := _sim()
	s.find_offer(&"gpu_verdia").stock = 1
	var saved := JSON.parse_string(JSON.stringify(s.to_dict().stock)) as Dictionary
	var c := SimFixture.config()
	c.catalog.push_front({"id": &"ganz_neu", "name": "X", "price": 1.0, "kind": &"paket", "hours": 1.0, "stock": 9})
	var t := GameSim.new(c)
	t.shop.load_stock(saved)
	assert_eq(int(t.find_offer(&"gpu_verdia").stock), 1)
	assert_eq(int(t.find_offer(&"ganz_neu").stock), 9, "neue Ware behält ihren Anfangsbestand")


func test_alte_spielstaende_mit_liste_laden_weiter() -> void:
	var s := GameSim.new(SimFixture.config())
	s.shop.load_stock([2, 0])
	assert_eq(int(s.shop.offers[0].stock), 2)
	assert_eq(int(s.shop.offers[1].stock), 0)
