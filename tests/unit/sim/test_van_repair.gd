extends GutTest
## Reparatur des Vans in der Simulation: kostet Bargeld, nie Kredit, und zählt nicht als laufender Betrieb.


func test_reparatur_nur_mit_bargeld() -> void:
	var s := GameSim.new({"seed": 3, "cash": 300.0, "credit": 8000.0, "events_enabled": false})
	assert_true(s.pay_repair(220).ok)
	assert_eq(s.ledger.cash, 80.0)
	assert_eq(s.ledger.entries.back().category, &"van")
	assert_false(s.ledger.entries.back().category in Ledger.OPEX, "Burn und Runway merken davon nichts")
	var r := s.pay_repair(220)
	assert_false(r.ok, "Kreditrahmen zählt nicht")
	assert_ne(r.reason, "")
	assert_eq(s.ledger.cash, 80.0)
	assert_true(AppViews.CATEGORIES.has(&"van"), "die Bank-App kennt die Buchung")
