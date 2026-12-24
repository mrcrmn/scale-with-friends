extends GutTest
## Minijobs: Tagesgrenzen, Öffnungszeiten, Lohn je Spieler, Spielstand.

const HOMES := [{"lot": "a", "number": 3, "name": "A"}, {"lot": "b", "number": 5, "name": "B"}, {"lot": "c", "number": 7, "name": "C"}]

var board: GigBoard


func before_each() -> void:
	board = GigBoard.new()


func _tour(day: int, hours: float) -> bool:
	var ok := board.begin(GigBoard.PIZZA, HOMES, day, hours, (day - 1) * 24.0 + hours, "Marco")
	board.stop()
	return ok


func test_nur_zu_den_oeffnungszeiten() -> void:
	for h: Array in [[9.5, false], [10.0, true], [18.0, true], [23.9, true], [1.5, true], [2.0, false], [5.0, false]]:
		assert_eq(board.refusal(GigBoard.PIZZA, 3, h[0]) == "", h[1], "um %.1f Uhr" % h[0])


func test_vier_touren_am_tag_und_die_nacht_gehoert_dazu() -> void:
	for i in 4:
		assert_true(_tour(1, 12.0 + i))
	assert_false(_tour(1, 20.0), "die fünfte gibt es nicht")
	assert_false(_tour(2, 1.0), "nach Mitternacht ist noch derselbe Arbeitstag")
	assert_true(_tour(2, 10.0), "am nächsten Tag geht es weiter")
	assert_eq(board.tours_left(GigBoard.PIZZA, 2, 11.0), 3)


func test_eine_tour_auf_einmal() -> void:
	assert_true(board.begin(GigBoard.PIZZA, HOMES, 1, 12.0, 3.0, "Marco"))
	assert_false(board.begin(GigBoard.PIZZA, HOMES, 1, 12.0, 3.0, "Nina"))
	assert_eq(board.run.orders.size(), 3)
	assert_false(board.expired(3.0 + 9.0))
	assert_true(board.expired(3.0 + 10.5), "nach zehn Stunden essen die Kunden Müsli")


func test_ohne_adressen_zaehlt_die_tour_nicht() -> void:
	assert_false(board.begin(GigBoard.PIZZA, [], 1, 12.0, 3.0, "Marco"))
	assert_eq(board.tours_left(GigBoard.PIZZA, 1, 12.0), 4)


func test_mehr_als_vorgesehen_geht_an_einem_tag_nicht() -> void:
	assert_eq(board.find(GigBoard.PIZZA).most_per_day(), 1800)


func test_lohn_je_spieler() -> void:
	board.earn(GigBoard.PIZZA, 120.0, "Marco", 1, 12.0)
	board.earn(GigBoard.PIZZA, 150.0, "Nina", 1, 12.5)
	board.earn(GigBoard.PIZZA, 90.0, "Marco", 2, 1.0)
	assert_eq(board.earners(), [["Marco", 210.0], ["Nina", 150.0]])
	assert_eq(board.total(), 360.0)
	assert_eq(board.today(GigBoard.PIZZA, 1, 23.0).earned, 360.0)
	assert_eq(board.today(GigBoard.PIZZA, 2, 12.0).earned, 0.0)


func test_lohn_ist_kein_umsatz() -> void:
	var l := Ledger.new(1000.0)
	l.book(120.0, GigBoard.CATEGORY, "Slice as a Service", 5.0)
	l.book(130.0, GigBoard.CATEGORY, "Slice as a Service", 5.4)
	assert_eq(l.cash, 1250.0)
	assert_eq(l.revenue_per_day(5.5), 0.0, "zählt nicht für Burn und Runway")
	assert_eq(l.entries.size(), 1, "eine Zeile je Stunde")
	assert_true(AppViews.CATEGORIES.has(GigBoard.CATEGORY))


func test_spielstand_der_simulation() -> void:
	var sim := GameSim.new(SimConfig.from_site(SimConfig.load_site(), 1))
	sim.gigs.begin(GigBoard.PIZZA, HOMES, 1, 12.0, 3.0, "Marco")
	sim.gigs.run.hand_out(44, 3.2)
	sim.gigs.earn(GigBoard.PIZZA, 140.0, "Marco", 1, 12.0)
	var other := GameSim.new(SimConfig.from_site(SimConfig.load_site(), 1))
	other.load_dict(bytes_to_var(var_to_bytes(sim.to_dict())))
	assert_eq(other.gigs.to_dict(), sim.gigs.to_dict())
	assert_eq(other.gigs.run.in_stack(44).size(), other.gigs.run.orders.size())
	other.load_dict({})
	assert_null(other.gigs.run, "alte Spielstände kennen keine Jobs")
