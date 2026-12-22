extends GutTest
## Tests für die Seed-Runde.

const READY := {"released": true, "users": 1200.0, "mrr": 7500.0, "team": 1}


func test_kein_angebot_ohne_kriterien() -> void:
	var f := Funding.new()
	var s := READY.duplicate()
	s.team = 0
	assert_true(f.check(s, 10.0).is_empty())
	assert_false(Funding.all_met(s))


func test_angebot_und_annahme() -> void:
	var f := Funding.new()
	var e := f.check(READY, 10.0)
	assert_eq(e.type, &"seed_offer")
	# Bewertung: max(1,5 Mio., ARR × 40) = 7500 × 12 × 40 = 3,6 Mio., post-money 3,85 Mio.
	assert_almost_eq(float(e.offer.equity), 250000.0 / 3850000.0, 0.001)
	assert_true(f.check(READY, 11.0).is_empty(), "nur ein Angebot gleichzeitig")
	assert_eq(f.accept(), 250000.0)
	assert_true(f.seed_done)
	assert_lt(f.founder_equity, 1.0)
	assert_true(f.check(READY, 12.0).is_empty())


func test_absage_mit_pause() -> void:
	var f := Funding.new()
	f.check(READY, 10.0)
	f.decline(10.0)
	assert_true(f.check(READY, 15.0).is_empty())
	assert_false(f.check(READY, 22.5).is_empty())


func test_kriterien_fuer_die_anzeige() -> void:
	var c := Funding.criteria({"released": true, "users": 100.0})
	assert_eq(c.size(), 4)
	assert_true(c[0].done)
	assert_false(c[1].done)
	assert_eq(c[1].value, 100.0)


# --- Überbrückung ------------------------------------------------------------------

## Stundenweise mit leerer Kasse laufen, bis ein Angebot kommt (höchstens 48 h)
func _broke(f: Funding) -> Dictionary:
	for i in 48:
		var e := f.watch_cash(-100.0, 1.0)
		if not e.is_empty():
			return e
	return {}


func test_ueberbrueckung_erst_nach_langer_flaute() -> void:
	var f := Funding.new()
	assert_true(f.watch_cash(100.0, 1.0).is_empty())
	assert_true(f.watch_cash(5000.0, 10.0).is_empty(), "wieder flüssig: Uhr zurück auf null")
	assert_true(f.watch_cash(100.0, Funding.BRIDGE_AFTER_H - 0.5).is_empty())
	var e := f.watch_cash(100.0, 1.0)
	assert_eq(e.type, &"bridge_offer")
	assert_eq(f.accept(), Funding.BRIDGE_AMOUNT)
	assert_false(f.seed_done, "die Überbrückung ist keine Seed-Runde")
	assert_almost_eq(f.founder_equity, 1.0 - Funding.BRIDGE_EQUITY, 0.001)


func test_ueberbrueckung_ist_begrenzt() -> void:
	var f := Funding.new()
	for i in Funding.BRIDGE_MAX:
		assert_false(_broke(f).is_empty())
		f.accept()
	assert_true(_broke(f).is_empty(), "kein Dauerabo")
	f.offer = {"round": &"seed", "amount": 250000.0, "equity": 0.05}
	f.accept()
	assert_eq(float(_broke(f).offer.amount), Funding.BRIDGE_AMOUNT_STARTUP, "neue Phase, größerer Betrag")
	f.accept()
	f.series_a_done = true
	assert_true(_broke(f).is_empty(), "nach der Series A ist Schluss")


func test_ueberbrueckung_uebersteht_den_spielstand() -> void:
	var f := Funding.new()
	_broke(f)
	f.accept()
	var g := Funding.new()
	g.load_dict(f.to_dict())
	assert_eq(g.bridges, 1)


func test_ueberbrueckung_steht_der_richtigen_runde_nicht_im_weg() -> void:
	var f := Funding.new()
	assert_eq(_broke(f).type, &"bridge_offer")
	var ready := {"released": true, "users": 2000.0, "mrr": 9000.0, "team": 1}
	assert_eq(f.check(ready, 10.0).type, &"seed_offer", "ersetzt das offene Angebot der Tante")
	var g := Funding.new()
	_broke(g)
	g.decline(10.0)
	assert_true(g.watch_cash(-100.0, Funding.RETRY_H).is_empty(), "nach der Absage ist erst einmal Ruhe")
	assert_eq(g.check(ready, 10.5).type, &"seed_offer", "eine Absage an die Tante verzögert die Seed-Runde nicht")
