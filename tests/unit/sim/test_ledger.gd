extends GutTest
## Tests für das Konto (Ledger).


func test_ausgabe_nur_mit_deckung() -> void:
	var l := Ledger.new(1000.0, 500.0)
	assert_true(l.spend(1400.0, &"einkauf", "GPU", 0.0), "Kredit zählt mit")
	assert_almost_eq(l.cash, -400.0, 0.001)
	assert_almost_eq(l.credit_used(), 400.0, 0.001)
	assert_false(l.spend(200.0, &"einkauf", "Kabel", 0.0), "über dem Kreditrahmen geht nichts")


func test_kleinbuchungen_werden_pro_stunde_zusammengefasst() -> void:
	var l := Ledger.new()
	for i in 10:
		l.book(-1.0, &"strom", "Strom", 3.0 + i * 0.05)
	assert_eq(l.entries.size(), 1)
	assert_almost_eq(float(l.entries[0].amount), -10.0, 0.001)


func test_burn_und_runway() -> void:
	var l := Ledger.new(10000.0, 0.0)
	for h in 24:
		l.book(-50.0, &"gehalt", "Gehälter", h + 0.5)
		l.book(20.0, &"abo", "Abo", h + 0.5)
	assert_almost_eq(l.burn_per_day(24.0), 720.0, 0.01)
	assert_almost_eq(l.runway_days(24.0), l.cash / 720.0, 0.01)


func test_ohne_burn_unendlich() -> void:
	var l := Ledger.new()
	l.book(100.0, &"api", "API", 1.0)
	assert_eq(l.runway_days(2.0), INF)


func test_zinsen_nur_im_minus() -> void:
	var l := Ledger.new(100.0, 8000.0)
	l.step(24.0, 1.0)
	assert_almost_eq(l.cash, 100.0, 0.0001)
	l.book(-1100.0, &"einkauf", "Server", 1.0)
	l.step(24.0, 25.0)
	assert_lt(l.cash, -1000.0, "Kreditzinsen werden gebucht")


func test_speichern_und_laden() -> void:
	var l := Ledger.new(5000.0, 2000.0)
	l.book(-300.0, &"einkauf", "Lüfter", 2.0)
	var l2 := Ledger.new()
	l2.load_dict(JSON.parse_string(JSON.stringify(l.to_dict())))
	assert_almost_eq(l2.cash, 4700.0, 0.001)
	assert_almost_eq(l2.credit_limit, 2000.0, 0.001)
