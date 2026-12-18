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
