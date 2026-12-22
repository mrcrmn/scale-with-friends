extends GutTest
## Training auf günstige Stunden legen.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")


func test_tariff_windows() -> void:
	assert_true(TrainingHours.allows(TrainingHours.ANY, 19.0))
	assert_false(TrainingHours.allows(TrainingHours.OFFPEAK, 19.0))
	assert_true(TrainingHours.allows(TrainingHours.OFFPEAK, 12.0))
	assert_false(TrainingHours.allows(TrainingHours.CHEAP, 12.0))
	assert_true(TrainingHours.allows(TrainingHours.CHEAP, 3.0))
	assert_between(TrainingHours.share(TrainingHours.CHEAP), 0.25, 0.5)
	assert_between(TrainingHours.share(TrainingHours.OFFPEAK), 0.7, 0.9)
	assert_lt(TrainingHours.mean_price(TrainingHours.CHEAP), TrainingHours.mean_price(TrainingHours.OFFPEAK))
	assert_lt(TrainingHours.mean_price(TrainingHours.OFFPEAK), TrainingHours.mean_price(TrainingHours.ANY))


func test_own_power_opens_the_window() -> void:
	var h := TrainingHours.new()
	h.mode = TrainingHours.CHEAP
	h.step(0.0, 12.0, 100.0, 0.0, true)
	assert_false(h.open)
	h.step(1.0, 13.0, 5.0, 60.0, false)
	assert_false(h.open, "in der Pause braucht die Firma wenig; es zählt der Verbrauch beim Training")
	h.step(2.0, 14.0, 5.0, 95.0, false)
	assert_true(h.open)


func test_no_flapping() -> void:
	var h := TrainingHours.new()
	h.mode = TrainingHours.CHEAP
	var flips := 0
	var was := true
	for i in 200:
		h.step(i * 0.01, 12.0, 100.0, 95.0 if i % 2 == 0 else 85.0, was)
		flips += 1 if h.open != was else 0
		was = h.open
	assert_lte(flips, 5, "höchstens alle halbe Stunde ein Wechsel")


func test_training_waits_in_the_simulation() -> void:
	var s := GameSim.new(Fixture.config())
	Fixture.with_server(s)
	s.set_allocation(0.0, 1.0, 0.0)
	assert_true(s.start_training(&"v0_mini").ok)
	s.clock.hours = 12.0
	s.step(0.2)
	var before := s.training.progress_ce_h
	assert_gt(before, 0.0)
	assert_true(AppCommands.apply(s, AppCommands.set_training_hours(TrainingHours.CHEAP)).ok)
	s.step(2.0)
	assert_almost_eq(s.training.progress_ce_h, before, before * 0.1, "mittags Pause")
	assert_eq(s.ce_training, 0.0)
	s.step(10.0)
	assert_gt(s.training.progress_ce_h, before * 2.0, "nachts geht es weiter")
