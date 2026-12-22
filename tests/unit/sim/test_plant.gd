extends GutTest
## Kernkraftwerk in der Simulation: kaufen, restaurieren, ans Netz, Notabschaltung, Spielstand, Befehle.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")


func _sim(cash := 20000000.0, with_site := true) -> GameSim:
	var c := Fixture.config()
	c.cash = cash
	c.events_enabled = false
	c.sites = [{"id": TurnkeyFloor.DATACENTER, "name": "Data Center", "tier": 3, "rent_month": 100.0, "deposit": 1.0}]
	var s := GameSim.new(c)
	if with_site:
		s.sites.rent(TurnkeyFloor.DATACENTER)
	return s


func _wait(s: GameSim, hours: float) -> void:
	for i in ceili(hours / 0.5):
		s.step(0.5)


func _do(s: GameSim, what: StringName) -> Dictionary:
	return AppCommands.apply(s, AppCommands.plant(what))


## Restauriert und startbereit
func _idle() -> GameSim:
	var s := _sim()
	_do(s, PlantDeal.BUY)
	_do(s, PlantDeal.RESTORE)
	_wait(s, PlantDeal.data().build_h + 0.5)
	s.take_events()
	return s


func test_only_for_sale_with_a_data_center() -> void:
	var s := _sim(20000000.0, false)
	assert_false(_do(s, PlantDeal.BUY).ok)
	assert_null(PlantDeal.plant(s))
	s.sites.rent(TurnkeyFloor.DATACENTER)
	var before := s.ledger.cash
	assert_true(_do(s, PlantDeal.BUY).ok)
	assert_almost_eq(before - s.ledger.cash, PlantDeal.data().price, 0.01)
	assert_eq(PlantDeal.plant(s).state, PlantSource.RUIN)
	assert_false(_do(s, PlantDeal.BUY).ok, "nur einmal")


func test_no_money_no_plant() -> void:
	var s := _sim(1000.0)
	assert_eq(_do(s, PlantDeal.BUY).reason, "Not enough money")
	assert_eq(s.sources.sources.size(), 0)


func test_restoration_takes_days_and_reports() -> void:
	var s := _sim()
	assert_false(_do(s, PlantDeal.RESTORE).ok, "erst kaufen")
	_do(s, PlantDeal.BUY)
	assert_true(_do(s, PlantDeal.RESTORE).ok)
	assert_false(_do(s, PlantDeal.RESTORE).ok, "nicht doppelt bezahlen")
	var p := PlantDeal.plant(s)
	_wait(s, p.data.build_h * 0.5)
	assert_eq(p.state, PlantSource.BUILDING)
	assert_almost_eq(p.progress, 0.5, 0.02)
	assert_almost_eq(p.output_kw, 0.0, 0.001)
	s.take_events()
	_wait(s, p.data.build_h * 0.5 + 0.5)
	assert_eq(p.state, PlantSource.IDLE)
	assert_eq(Fixture.types(s.take_events()).count(&"plant_ready"), 1)


func test_running_plant_covers_everything() -> void:
	var s := _idle()
	assert_true(PlantDeal.online(s, 130.0, 3, 4))
	_wait(s, 1.0)
	assert_almost_eq(s.sources.own_kw, 10000.0, 0.01)
	assert_almost_eq(s.sources.bought_kw, 0.0, 0.01)
	assert_gt(s.sources.surplus_kw, 9000.0)
	assert_almost_eq(s.sources.cost_h, PlantDeal.data().cost_h, 0.001)


func test_first_start_pays_a_grant_only_once() -> void:
	var s := _idle()
	var before := s.ledger.cash
	PlantDeal.online(s, 130.0, 2, 1)
	assert_almost_eq(s.ledger.cash - before, PlantDeal.data().first_grant, 0.01)
	var e: Dictionary = s.take_events()[-1]
	assert_eq(e.type, &"plant_online")
	assert_true(e.first)
	assert_true(_do(s, PlantDeal.STOP).ok)
	before = s.ledger.cash
	assert_true(PlantDeal.online(s, 90.0, 3, 4))
	assert_almost_eq(s.ledger.cash, before, 0.01)
	assert_false((s.take_events()[-1] as Dictionary).first)
	var p := PlantDeal.plant(s)
	assert_almost_eq(p.best_s, 90.0, 0.01, "Bestzeit")
	assert_eq(p.stars, 3)


func test_scram_costs_time_but_nothing_else() -> void:
	var s := _idle()
	var before := s.ledger.cash
	assert_true(PlantDeal.scram(s, "Too much pressure"))
	assert_almost_eq(s.ledger.cash, before, 0.01)
	var p := PlantDeal.plant(s)
	assert_eq(p.state, PlantSource.FAULT)
	assert_ne(PlantDeal.start_problem(p.state), "")
	assert_false(PlantDeal.online(s, 1.0, 3, 1), "in der Pause geht nichts")
	_wait(s, p.data.trip_pause_h + 0.5)
	assert_eq(p.state, PlantSource.IDLE)
	assert_eq(PlantDeal.start_problem(p.state), "")
	assert_true(Fixture.types(s.take_events()).has(&"plant_cooled"))


func test_switching_the_source_off_means_starting_again() -> void:
	var s := _idle()
	PlantDeal.online(s, 130.0, 1, 1)
	PlantDeal.plant(s).enabled = false     # so schaltet die App jede Quelle ab
	_wait(s, 0.5)
	assert_eq(PlantDeal.plant(s).state, PlantSource.IDLE)
	assert_almost_eq(s.sources.own_kw, 0.0, 0.001)


func test_save_load_and_mirror() -> void:
	var s := _sim()
	_do(s, PlantDeal.BUY)
	_do(s, PlantDeal.RESTORE)
	_wait(s, 20.0)
	var b := _sim()
	b.load_dict(bytes_to_var(var_to_bytes(s.to_dict())))
	var p := PlantDeal.plant(b)
	assert_eq(p.state, PlantSource.BUILDING)
	assert_almost_eq(p.progress, PlantDeal.plant(s).progress, 0.001, "der Spiegel zeigt den Baufortschritt ohne eigenen Schritt")
	assert_almost_eq(float(PlantDeal.public(b).ready_h), PlantDeal.plant(s).ready_h, 0.001)
	_wait(b, PlantDeal.data().build_h - 19.0)
	assert_eq(p.state, PlantSource.IDLE)


func test_public_before_buying() -> void:
	var d := PlantDeal.public(_sim(5000000.0, false))
	assert_false(d.owned)
	assert_false(d.unlocked)
	assert_eq(d.state, &"")
	assert_gt(float(d.capacity_kw), 9999.0)


func test_foreign_commands_are_cleaned() -> void:
	assert_eq(AppCommands.sanitize({"cmd": &"plant", "what": &"explode"}), {})
	assert_eq(AppCommands.sanitize({"cmd": &"plant"}), {})
	assert_eq(AppCommands.sanitize({"cmd": &"plant", "what": "buy"}), AppCommands.plant(PlantDeal.BUY))
