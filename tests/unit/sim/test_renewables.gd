extends GutTest
## Sonne, Wind und Batterien: Ertrag, Staub, Bremse, Sturm, Speicher, Kauf und Spielstand.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")


func _env(hour := 12.0, sun := 1.0, wind := 0.5, need := 1000.0) -> Dictionary:
	return {"time_h": 0.0, "hour": hour, "sun": sun, "wind": wind, "price_kwh": 0.3, "need_kw": need}


func _rich() -> GameSim:
	var s := GameSim.new(Fixture.config())
	s.funding.series_a_done = true
	s.ledger.cash = 5000000.0
	return s


func _types(s: GameSim) -> Array:
	return s.take_events().map(func(e: Dictionary) -> StringName: return e.type)


# --- Sonne ---------------------------------------------------------------------------------------

func test_solar_follows_the_sun() -> void:
	var s := SolarSource.new()
	s.rows = 4
	s.step(0.01, _env(12.0, 1.0))
	assert_almost_eq(s.output_kw, 4 * s.data.row_kw, 1.0)
	s.step(0.01, _env(12.0, 0.5))
	assert_almost_eq(s.output_kw, 2 * s.data.row_kw, 1.0, "halbe Sonne, halber Strom")
	s.step(0.01, _env(23.0, 0.0))
	assert_eq(s.output_kw, 0.0, "nachts nichts")


func test_dust_settles_and_goes() -> void:
	var s := SolarSource.new()
	s.rows = 2
	for i in 200:
		s.step(1.0, _env())
	assert_almost_eq(s.mean_dust(), 1.0, 0.001)
	s.step(0.01, _env())
	assert_almost_eq(s.output_kw, 2 * s.data.row_kw * (1.0 - s.data.dust_loss), 1.0)
	for t in s.data.tables:
		assert_true(s.wipe(0, t))
	assert_eq(s.mean_dust(0), 0.0)
	assert_eq(s.mean_dust(1), 1.0, "die andere Reihe bleibt staubig")
	assert_false(s.wipe(2, 0), "diese Reihe steht noch nicht")
	assert_false(s.wipe(0, 99))
	s.rain = 1.0
	for i in 10:
		s.step(0.25, _env(12.0, 0.1))
	assert_eq(s.mean_dust(1), 0.0, "Regen wäscht ab")


func test_rows_are_built_one_after_the_other() -> void:
	var s := SolarSource.new()
	s.queue = 3
	assert_eq(s.build(s.data.row_hours * 0.5), 0)
	assert_almost_eq(s.progress, 0.5, 0.001)
	assert_eq(s.build(s.data.row_hours), 1)
	assert_eq(s.rows, 1)
	assert_almost_eq(s.progress, 0.5, 0.001)
	assert_eq(s.build(s.data.row_hours * 5.0), 2)
	assert_eq([s.rows, s.queue, s.progress], [3, 0, 0.0])


# --- Wind ----------------------------------------------------------------------------------------

func test_turbines_stand_until_someone_releases_them() -> void:
	var w := WindSource.new()
	w.leased[1] = true
	w.step(0.1, _env(12.0, 0.0, 1.0))
	assert_eq(w.output_kw, 0.0)
	assert_eq(w.state, &"locked")
	assert_eq(w.waiting(), [1] as Array[int])
	assert_gt(w.cost_h, 0.0, "Pacht läuft trotzdem")
	w.locked[1] = false
	w.step(0.1, _env(12.0, 0.0, 1.0))
	assert_almost_eq(w.output_kw, w.data.turbine_kw, 0.1)
	w.step(0.1, _env(12.0, 0.0, 0.05))
	assert_eq(w.output_kw, 0.0, "Flaute")


func test_curve_grows_with_the_wind() -> void:
	var last := 0.0
	for i in 11:
		var p := WindSource.curve(i * 0.1, 0.08, 0.7)
		assert_between(p, last, 1.0)
		last = p
	assert_eq(last, 1.0)


func test_storm_stops_and_may_jam_a_brake() -> void:
	var w := WindSource.new()
	w.leased.fill(true)
	w.locked.fill(false)
	w.storm = 1.0
	assert_eq(w.follow_storm(0.0), -1)
	w.step(0.1, _env(12.0, 0.0, 0.9))
	assert_eq([w.output_kw, w.state], [0.0, &"storm"])
	w.storm = 0.4
	w.follow_storm(0.0)
	assert_true(w.halted, "erst wenn der Sturm wirklich vorbei ist")
	w.storm = 0.0
	assert_eq(w.follow_storm(w.data.stuck_chance + 0.01), -1, "Glück gehabt")
	assert_false(w.halted)
	w.halted = true
	var stuck := w.follow_storm(w.data.stuck_chance * 0.99)
	assert_eq(stuck, 4)
	assert_true(w.locked[4])
	assert_eq(w.turning(), 4)


# --- Batterie ------------------------------------------------------------------------------------

func test_battery_carries_noon_into_the_evening() -> void:
	var b := BatterySource.new()
	b.units = 1
	b.grid_charge = false
	b.step(1.0, _env(12.0, 1.0, 0.0, -300.0))
	assert_almost_eq(b.output_kw, -300.0, 0.001, "lädt den Überschuss")
	assert_almost_eq(b.charge, 300.0 * b.data.efficiency, 0.001)
	b.step(1.0, _env(12.0, 1.0, 0.0, 200.0))
	assert_eq(b.output_kw, 0.0, "mittags ist Strom zu billig zum Entladen")
	b.step(1.0, _env(19.0, 0.0, 0.0, 200.0))
	assert_almost_eq(b.output_kw, 200.0, 0.001)
	b.step(1.0, _env(19.0, 0.0, 0.0, 200.0))
	assert_almost_eq(b.output_kw, 70.0, 0.001, "der Rest")
	assert_almost_eq(b.charge, 0.0, 0.001)


func test_battery_buys_cheap_night_power() -> void:
	var b := BatterySource.new()
	b.units = 2
	b.step(0.5, _env(3.0, 0.0, 0.0, 100.0))
	assert_almost_eq(b.output_kw, -b.capacity_kw(), 0.001)
	for i in 100:
		b.step(0.5, _env(3.0, 0.0, 0.0, 100.0))
	assert_almost_eq(b.level(), 1.0, 0.001)
	assert_eq(b.output_kw, 0.0, "voll ist voll")
	b.charge = 0.0
	b.grid_charge = false
	b.step(0.5, _env(3.0, 0.0, 0.0, 100.0))
	assert_eq(b.output_kw, 0.0)


# --- Kaufen und Vor-Ort-Handgriffe ---------------------------------------------------------------

func test_locked_until_series_a() -> void:
	var s := GameSim.new(Fixture.config())
	s.ledger.cash = 5000000.0
	assert_false(AppCommands.apply(s, AppCommands.renewables(Renewables.BUY_FIELD)).ok)
	s.funding.series_a_done = true
	assert_true(AppCommands.apply(s, AppCommands.renewables(Renewables.BUY_FIELD)).ok)
	assert_eq(s.sources.sources.size(), 1)
	assert_false(AppCommands.apply(s, AppCommands.renewables(Renewables.BUY_FIELD)).ok, "nur einmal")


func test_buy_and_build() -> void:
	var s := _rich()
	var d := RenewablesData.current()
	assert_false(Renewables.command(s, Renewables.ADD_ROWS, 1).ok, "erst das Feld")
	assert_false(Renewables.command(s, Renewables.ADD_BATTERY, 0).ok, "erst das Feld")
	assert_true(Renewables.command(s, Renewables.BUY_FIELD, 0).ok)
	assert_almost_eq(s.ledger.cash, 5000000.0 - d.field_price, 0.1)
	var f := Renewables.solar(s.sources)
	assert_eq(f.rows, d.old_rows)
	assert_gt(f.mean_dust(), 0.8, "die alten Reihen sind dreckig")
	assert_true(Renewables.command(s, Renewables.ADD_ROWS, 2).ok)
	assert_false(Renewables.command(s, Renewables.ADD_ROWS, d.rows).ok, "so viel Platz ist nicht")
	assert_true(Renewables.command(s, Renewables.ADD_BATTERY, 0).ok)
	s.take_events()
	s.step(d.row_hours * 2.0 + 0.1)
	assert_eq(f.rows, d.old_rows + 2)
	assert_eq(Renewables.battery(s.sources).units, 1)
	var seen := _types(s)
	assert_true(seen.has(&"green_row_done") and seen.has(&"green_battery_ready"))


func test_poor_companies_buy_nothing() -> void:
	var s := _rich()
	s.ledger.cash = 100.0
	s.ledger.credit_limit = 0.0
	for what: StringName in [Renewables.BUY_FIELD, Renewables.LEASE]:
		assert_false(Renewables.command(s, what, 0).ok)
	assert_eq(s.sources.sources.size(), 0, "nichts bleibt halb gekauft zurück")


func test_lease_release_and_give_back() -> void:
	var s := _rich()
	assert_false(Renewables.release_brake(s, 2).ok, "noch nicht gepachtet")
	assert_true(Renewables.command(s, Renewables.LEASE, 2).ok)
	assert_false(Renewables.command(s, Renewables.LEASE, 2).ok)
	assert_false(Renewables.command(s, Renewables.LEASE, 9).ok)
	assert_true(Renewables.release_brake(s, 2).ok)
	assert_false(Renewables.release_brake(s, 2).ok)
	assert_eq(Renewables.wind(s.sources).turning(), 1)
	s.step(0.1)
	assert_gt(s.sources.cost_h, 0.0)
	assert_true(Renewables.command(s, Renewables.END_LEASE, 2).ok)
	assert_null(Renewables.wind(s.sources))


func test_commands_are_checked() -> void:
	for raw: Variant in [{"cmd": "renewables"}, {"cmd": "renewables", "what": "steal", "n": 1},
			{"cmd": "renewables", "what": "lease", "n": "x"}, {"cmd": "set_training_hours", "mode": "never"}]:
		assert_true(AppCommands.sanitize(raw).is_empty(), str(raw))
	var c := AppCommands.sanitize(bytes_to_var(var_to_bytes(AppCommands.renewables(Renewables.LEASE, 3))))
	assert_eq([c.what, c.n], [&"lease", 3])


func test_state_survives_saving() -> void:
	var a := _rich()
	Renewables.command(a, Renewables.BUY_FIELD, 0)
	Renewables.command(a, Renewables.ADD_ROWS, 3)
	Renewables.command(a, Renewables.LEASE, 0)
	Renewables.command(a, Renewables.ADD_BATTERY, 0)
	Renewables.release_brake(a, 0)
	Renewables.wipe(a, 0, 5)
	a.training_hours.mode = TrainingHours.CHEAP
	a.step(7.0)
	var b := GameSim.new(Fixture.config())
	b.load_dict(SaveGame.decode(SaveGame.encode({"version": 1, "sim": a.to_dict()})).sim)
	assert_eq(b.sources.public().size(), 3)
	var x := Renewables.solar(a.sources)
	var y := Renewables.solar(b.sources)
	assert_eq([y.rows, y.queue], [x.rows, x.queue])
	assert_almost_eq(y.progress, x.progress, 0.001)
	assert_almost_eq(y.mean_dust(), x.mean_dust(), 0.005)
	assert_almost_eq(y.output_kw, x.output_kw, 0.001, "Anzeige springt beim Gast nicht auf null")
	assert_eq(Renewables.wind(b.sources).leased, Renewables.wind(a.sources).leased)
	assert_eq(Renewables.wind(b.sources).turning(), 1)
	assert_almost_eq(Renewables.battery(b.sources).charge, Renewables.battery(a.sources).charge, 0.01)
	assert_eq(b.training_hours.mode, TrainingHours.CHEAP)


func test_every_event_has_a_message() -> void:
	var feed := PhoneFeed.new()
	for e: Dictionary in [{"type": &"green_field_bought", "rows": 2}, {"type": &"green_rows_ordered", "count": 1, "hours": 4.0},
			{"type": &"green_row_done", "rows": 3, "left": 1, "kw": 450.0}, {"type": &"green_dusty", "loss": 0.25},
			{"type": &"green_leased", "turbine": 1}, {"type": &"green_started", "turbine": 1}, {"type": &"green_storm"},
			{"type": &"green_stuck", "turbine": 1}, {"type": &"green_battery_ordered", "hours": 6.0},
			{"type": &"green_battery_ready", "units": 1}, {"type": &"green_battery_ordered", "hours": 6.0, "place": Renewables.BATTERY_DC}]:
		assert_ne(String(feed.from_event(e).get("title", "")), "", str(e.type))


# --- Batterien am Rechenzentrum --------------------------------------------------------------------

func _with_datacenter() -> GameSim:
	var s := GameSim.new(SimConfig.from_site(SimConfig.load_site(), 1))
	s.funding.series_a_done = true
	s.ledger.cash = 5000000.0
	s.sites.rent(TurnkeyFloor.DATACENTER)
	return s


func test_datacenter_has_its_own_pads() -> void:
	var s := _rich()
	assert_false(Renewables.command(s, Renewables.ADD_BATTERY, 1).ok, "erst das Rechenzentrum")
	s = _with_datacenter()
	var d := RenewablesData.current()
	assert_false(Renewables.command(s, Renewables.ADD_BATTERY, 0).ok, "am Solarfeld weiterhin erst nach dem Kauf")
	for n in [-1, Renewables.BATTERIES.size()]:
		assert_false(Renewables.command(s, Renewables.ADD_BATTERY, n).ok, "Ort %d gibt es nicht" % n)
		assert_false(Renewables.command(s, Renewables.GRID_CHARGE, n * 2 + 1).ok)
	var cash := s.ledger.cash
	for i in d.dc_units:
		assert_true(Renewables.command(s, Renewables.ADD_BATTERY, 1).ok)
	assert_almost_eq(s.ledger.cash, cash - d.dc_units * d.unit_price, 0.1, "derselbe Preis wie am Solarfeld")
	assert_false(Renewables.command(s, Renewables.ADD_BATTERY, 1).ok, "alle Plätze belegt")
	assert_null(Renewables.battery(s.sources), "am Solarfeld steht nichts")
	s.take_events()
	s.step(d.unit_hours + 0.1)
	var b := Renewables.battery(s.sources, Renewables.BATTERY_DC)
	assert_eq([b.units, b.queue], [1, d.dc_units - 1])
	assert_eq([b.capacity_kw(), b.size_kwh()], [d.unit_kw, d.unit_kwh])
	var ready := s.take_events().filter(func(e: Dictionary) -> bool: return e.type == &"green_battery_ready")
	assert_eq(ready[0].units, d.units + 1, "Nummern gehen hinter dem Solarfeld weiter")


func test_both_places_switch_night_power_on_their_own() -> void:
	var s := _with_datacenter()
	for place in Renewables.BATTERIES:
		Renewables.ensure(s.sources, place)
	assert_true(Renewables.command(s, Renewables.GRID_CHARGE, 2).ok)
	assert_eq(Renewables.BATTERIES.map(func(p: StringName) -> bool: return Renewables.battery(s.sources, p).grid_charge), [true, false])
	assert_true(Renewables.command(s, Renewables.GRID_CHARGE, 0).ok)
	assert_true(Renewables.command(s, Renewables.GRID_CHARGE, 3).ok)
	assert_eq(Renewables.BATTERIES.map(func(p: StringName) -> bool: return Renewables.battery(s.sources, p).grid_charge), [false, true])


func test_datacenter_batteries_take_only_what_is_left_at_night() -> void:
	var b := BatteryDcSource.new()
	b.units = 4
	var env := _env(3.0, 0.0, 0.0, 700.0)
	env.spare_kw = 1500.0
	b.step(0.1, env)
	assert_almost_eq(b.output_kw, -800.0, 0.001)
	env.spare_kw = 0.0
	b.step(0.1, env)
	assert_eq(b.output_kw, 0.0, "nichts frei, nichts geladen")
	env.need_kw = -600.0
	b.step(0.1, env)
	assert_almost_eq(b.output_kw, -600.0, 0.001, "eigener Überschuss geht immer")
	env = _env(19.0, 0.0, 0.0, 900.0)
	b.charge = 1000.0
	b.step(0.1, env)
	assert_almost_eq(b.output_kw, 900.0, 0.001, "abends liefern sie wie die am Solarfeld")


## Acht volle Container zögen zusammen so viel, wie das ganze Umspannwerk hergibt
func test_night_charging_never_darkens_the_valley() -> void:
	var s := _with_datacenter()
	for place in Renewables.BATTERIES:
		(Renewables.ensure(s.sources, place) as BatterySource).units = 4
	for i in 480:                    # zwei Tage
		s.step(0.1)
		assert_eq(s.valley.dark, &"")
	var b := Renewables.battery(s.sources, Renewables.BATTERY_DC)
	assert_eq(s.valley.cuts, 0)
	assert_gt(b.units, 0)


func test_datacenter_batteries_survive_saving_and_old_saves_load() -> void:
	var a := _with_datacenter()
	for i in 2:
		Renewables.command(a, Renewables.ADD_BATTERY, 1)
	a.step(7.0)
	var x := Renewables.battery(a.sources, Renewables.BATTERY_DC)
	x.charge = 1234.0
	x.grid_charge = false
	var saved: Dictionary = SaveGame.decode(SaveGame.encode({"version": 1, "sim": a.to_dict()})).sim
	var b := GameSim.new(SimConfig.from_site(SimConfig.load_site(), 1))
	b.load_dict(saved)
	var y := Renewables.battery(b.sources, Renewables.BATTERY_DC)
	assert_true(y is BatteryDcSource)
	assert_eq([y.units, y.queue, y.grid_charge], [x.units, x.queue, false])
	assert_almost_eq(y.charge, 1234.0, 0.01)
	assert_almost_eq(y.progress, x.progress, 0.001)
	# Stand von früher: ein Eintrag „battery“, vom Rechenzentrum steht nichts darin
	var old := GameSim.new(SimConfig.from_site(SimConfig.load_site(), 1))
	old.load_dict({"sources": {"sources": [{"id": "battery", "kind": "battery", "units": 3, "queue": 1, "charge": 900.0}]}})
	assert_eq(Renewables.battery(old.sources).units, 3)
	assert_null(Renewables.battery(old.sources, Renewables.BATTERY_DC))
