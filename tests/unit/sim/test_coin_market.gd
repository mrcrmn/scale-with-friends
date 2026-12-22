extends GutTest
## Blobcoin: Kurs, Ertrag, Buchung in der Simulation und Speichern

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")


func _sim() -> GameSim:
	return Fixture.with_server(GameSim.new(Fixture.config()))


func test_price_stays_in_bounds_and_returns_to_normal() -> void:
	var c := CoinMarket.new(3)
	var sum := 0.0
	var lo := 99.0
	var hi := 0.0
	for i in 5000:
		c.step(1.0)
		sum += c.factor()
		lo = minf(lo, c.factor())
		hi = maxf(hi, c.factor())
	assert_between(sum / 5000.0, 0.85, 1.25, "im Mittel nahe am Normalkurs")
	assert_gt(lo, 0.3)
	assert_lt(hi, 3.1)
	assert_lt(lo, 0.7, "der Kurs schwankt spürbar")
	assert_gt(hi, 1.5)
	assert_eq(c.history.size(), CoinMarket.HISTORY_H)


func test_income_grows_slower_than_compute() -> void:
	var c := CoinMarket.new()
	assert_eq(c.income_per_hour(0.0), 0.0)
	assert_gt(c.income_per_hour(200.0), c.income_per_hour(100.0))
	assert_lt(c.income_per_hour(2000.0), 20.0 * c.income_per_hour(100.0))


func test_price_does_not_depend_on_step_size() -> void:
	var a := CoinMarket.new(5)
	var b := CoinMarket.new(5)
	for i in 10:
		a.step(1.0)
	for i in 40:
		b.step(0.25)
	assert_almost_eq(a.price(), b.price(), 0.001)


func test_mining_earns_cash_and_loads_the_cards() -> void:
	var s := _sim()
	s.step(0.1)
	var resting := s.pool.utilization
	s.set_allocation(0.0, 0.0, 0.0, 1.0)
	s.step(0.1)
	assert_almost_eq(s.ce_mining, s.ce_total, 0.001)
	assert_gt(s.stats().coin.income_h, 0.0)
	assert_gt(s.pool.utilization, resting, "Mining zieht Strom")
	assert_true(s.ledger.INCOME.has(&"mining"))


func test_no_mining_by_default() -> void:
	var s := _sim()
	s.step(1.0)
	assert_eq(s.ce_mining, 0.0)
	assert_eq(s.stats().coin.income_h, 0.0)
	assert_almost_eq(s.ce_idle, s.ce_total, 0.001, "ohne Modell und Training liegt alles brach")


func test_mining_does_not_touch_the_shared_dice() -> void:
	var a := _sim()
	var b := _sim()
	b.set_allocation(0.5, 0.5, 0.0, 0.0)
	b.coin.step(50.0)
	a.step(1.0)
	b.step(1.0)
	assert_eq(a.rng.state, b.rng.state)


func test_save_and_load() -> void:
	var s := _sim()
	s.set_allocation(0.2, 0.2, 0.2, 0.4)
	for i in 30:
		s.step(1.0)
	var t := GameSim.new(Fixture.config())
	t.load_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	assert_almost_eq(t.coin.price(), s.coin.price(), 0.001)
	assert_almost_eq(float(t.pool.alloc[&"mining"]), 0.4, 0.001)


func test_old_saves_start_without_mining() -> void:
	var s := _sim()
	var d := s.to_dict()
	d.erase("coin")
	(d.pool.alloc as Dictionary).erase(&"mining")
	var t := GameSim.new(Fixture.config())
	t.load_dict(d)
	assert_eq(float(t.pool.alloc[&"mining"]), 0.0)
	assert_almost_eq(t.coin.price(), CoinMarket.BASE_PRICE, 0.001)
