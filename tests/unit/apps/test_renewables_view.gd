extends GutTest
## Karten für Sonne, Wind und Batterien und die Wahl der Trainingszeit: Texte aus dem Snapshot.


func _sim() -> GameSim:
	return GameSim.new(SimConfig.from_site(SimConfig.load_site(), 1))


func _view(sim: GameSim) -> Dictionary:
	return RenewablesView.build(AppSnapshot.build(sim))


func test_locked_before_series_a() -> void:
	assert_false(_view(_sim()).unlocked)


func test_everything_is_for_sale_after_series_a() -> void:
	var sim := _sim()
	sim.funding.series_a_done = true
	sim.ledger.cash = 30000.0
	var v := _view(sim)
	assert_true(v.unlocked)
	assert_false(v.solar.owned)
	assert_false(v.solar.affordable, "180 000 € hat hier niemand")
	assert_eq(v.wind.list.size(), 5)
	assert_true(v.wind.affordable)
	assert_false(v.battery.can_add, "erst das Feld, dann die Batterien")
	assert_ne(v.battery.lock_text, "")


func test_states_of_a_running_site() -> void:
	var sim := _sim()
	RenewablesDemo.start(sim, "site")
	var v := _view(sim)
	assert_eq(v.solar.rows, 4)
	assert_eq(v.solar.queue, 3)
	assert_string_contains(v.solar.build_text, "5")
	assert_true(v.solar.can_add)
	assert_eq(v.wind.list.map(func(t: Dictionary) -> bool: return t.mine), [true, true, true, false, false])
	assert_eq(v.wind.list[2].tone, &"warn", "Bremse ist noch fest")
	assert_ne(v.wind.hint, "")
	assert_eq(v.battery.units, 1)
	assert_ne(v.battery.build_text, "")


func test_full_field_offers_no_more_rows() -> void:
	var sim := _sim()
	RenewablesDemo.start(sim, "run")
	var v := _view(sim)
	assert_false(v.solar.can_add)
	assert_false(v.battery.can_add)
	assert_almost_eq(float(v.battery.level), 0.68, 0.05)


func test_datacenter_batteries_get_their_own_card() -> void:
	var sim := _sim()
	RenewablesDemo.start(sim, "run")
	assert_true(_view(sim).battery_dc.is_empty(), "ohne Rechenzentrum keine Karte")
	sim.sites.rent(TurnkeyFloor.DATACENTER)
	var v := _view(sim)
	assert_eq([v.battery.place, v.battery_dc.place], [0, 1])
	assert_true(v.battery_dc.can_add)
	assert_eq(v.battery_dc.lock_text, "")
	assert_eq(v.battery_dc.units, 0)
	assert_ne(v.battery_dc.title, v.battery.title)
	Renewables.command(sim, Renewables.ADD_BATTERY, v.battery_dc.place)
	assert_eq(_view(sim).battery_dc.queue, 1)
	assert_ne(_view(sim).battery_dc.build_text, "")


func test_dust_is_mentioned_only_when_it_matters() -> void:
	var sim := _sim()
	var s := Renewables.open_field(sim, 2)
	assert_ne(_view(sim).solar.dust_text, "")
	s.dust.fill(0.1)
	assert_eq(_view(sim).solar.dust_text, "")


func test_map_tells_the_state_of_both_sites() -> void:
	var sim := _sim()
	var p := RenewablesView.places(sim.sources)
	assert_eq([p.solar.tone, p.wind.tone], [&"neutral", &"neutral"], "verlassen")
	RenewablesDemo.start(sim, "site")
	p = RenewablesView.places(sim.sources)
	assert_eq([p.solar.tone, p.wind.tone], [&"info", &"warn"], "Baustelle, und eine Bremse ist fest")
	RenewablesDemo.start(sim, "run")
	p = RenewablesView.places(sim.sources)
	assert_eq([p.solar.tone, p.wind.tone], [&"ok", &"ok"], "Betrieb")
	Renewables.wind(sim.sources).halted = true
	assert_eq(RenewablesView.places(sim.sources).wind.tone, &"warn", "Sturm")


func test_training_hours_choice() -> void:
	var sim := _sim()
	var h := RenewablesView.training_hours(sim.stats())
	assert_eq(h.modes.size(), 3)
	assert_true(h.modes[0].active)
	assert_false(h.waiting)
	AppCommands.apply(sim, AppCommands.set_training_hours(TrainingHours.CHEAP))
	h = RenewablesView.training_hours(sim.stats())
	assert_true(h.modes[2].active)
	assert_ne(h.note, "")


func test_paused_training_says_when_it_goes_on() -> void:
	assert_eq(RenewablesView.opens_at({"hour": 18.0, "training_hours": {"mode": TrainingHours.ANY}}), "18:00")
	var at := RenewablesView.opens_at({"hour": 18.1, "training_hours": {"mode": TrainingHours.CHEAP}})
	assert_true(at.begins_with("22") or at.begins_with("23"), at)
