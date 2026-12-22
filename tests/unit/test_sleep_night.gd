extends GutTest
## Der Zeitsprung einer Nacht: Verschlafen ergibt dasselbe wie eine Nacht, die normal gelaufen ist, der
## Wecker hält im richtigen Takt an, und der Bericht am Morgen stimmt mit dem Konto überein.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")
const TICK_H := Game.TICK * 24.0 / 1200.0

var _before: GameSim
var _feed: PhoneFeed
var _running: bool


func before_each() -> void:
	_before = Game.sim
	_feed = Game.feed
	_running = Game.running


func after_each() -> void:
	Game.sim = _before
	Game.feed = _feed
	Game.running = _running


## Firma am Abend: ein Modell ist draußen und bringt Umsatz, das nächste trainiert, Ware ist unterwegs.
func _evening(seed := 5) -> GameSim:
	var c := SimConfig.from_site(SimConfig.load_site(), seed)
	c.start_hour = 9.0
	var s := GameSim.new(c)
	s.ledger.cash = 40000.0
	var servers := s.hardware.keys().filter(func(id: StringName) -> bool: return s.hardware[id].kind == &"server")
	var gpus := s.hardware.keys().filter(func(id: StringName) -> bool: return s.hardware[id].kind == &"gpu")
	assert_true(s.add_server(1, servers[0], 0).ok)
	assert_true(s.add_gpu(2, 1, gpus[0], 85.0).ok)
	s.set_door(true)
	assert_true(s.start_training(&"v0_mini").ok)
	s.rush_training(1.0)
	s.step(0.5)
	assert_true(s.release_model().ok)
	s.set_allocation(0.5, 0.5, 0.0)
	while s.clock.hours < 20.0:
		s.step(TICK_H)
	assert_true(s.start_training(&"v0_mini").ok, "nächster Lauf")
	assert_true(s.order(&"cuttermesser").ok)
	s.take_events()
	return s


## Dieselbe Nacht zweimal, aus demselben Spielstand.
func _twins(seed := 5) -> Array[GameSim]:
	var saved := _evening(seed).to_dict()
	var out: Array[GameSim] = []
	for i in 2:
		var s := GameSim.new(SimConfig.from_site(SimConfig.load_site(), seed))
		s.load_dict(saved.duplicate(true))
		out.append(s)
	return out


func _state(s: GameSim) -> String:
	return var_to_str(s.to_dict())


func test_geschlafen_ist_wie_normal_gelaufen() -> void:
	var pair := _twins()
	var awake := pair[0]
	var asleep := pair[1]
	# Normal: Takt für Takt, wie Game._process es über 9 Minuten macht
	var lapse := SleepLapse.new(awake.clock.hours)
	var from := awake.time_h
	var heard := []
	while awake.time_h - from < lapse.hours - 0.0001:
		awake.step(Game.TICK * awake.clock.rate())
		heard.append_array(Fixture.types(awake.take_events()))
	# Geschlafen: der Zeitraffer mit krummen Bildzeiten
	Game.sim = asleep
	Game.feed = PhoneFeed.new()
	var told := []
	var listen := func(e: Dictionary) -> void: told.append(e.type)
	Game.sim_event.connect(listen)
	var i := 0
	while not lapse.is_over():
		i += 1
		lapse.step(1.0 / 60.0 if i % 7 else 0.11)
		Game.skip(lapse.ticks_due(asleep.time_h - from, TICK_H))
	Game.sim_event.disconnect(listen)
	assert_almost_eq(asleep.clock.hours, 7.0, 0.006)
	assert_eq(asleep.clock.day, 2)
	assert_almost_eq(asleep.ledger.cash, awake.ledger.cash, 0.001, "Umsatz und Stromkosten")
	assert_almost_eq(asleep.training.progress_ce_h, awake.training.progress_ce_h, 0.0001, "Training")
	assert_eq(told, heard, "dieselben Meldungen in derselben Reihenfolge")
	assert_has(told, &"order_arrived", "die Lieferung kam über Nacht")
	assert_has(told, &"new_day")
	assert_eq(_state(asleep), _state(awake), "alles andere auch")


func test_spiegel_rechnet_nicht_vor() -> void:
	Game.sim = _evening()
	var t := Game.sim.time_h
	Game.mirror = true
	assert_eq(Game.skip(50), 0)
	Game.mirror = false
	assert_eq(Game.sim.time_h, t, "Gäste bekommen die Nacht vom Host")


func test_wecker_haelt_im_selben_takt_an() -> void:
	Game.sim = _evening()
	Game.feed = PhoneFeed.new()
	Game.skip(40)
	assert_true(Game.sim.force_event(&"blackout").ok)
	var alarm := []
	var stop := func(events: Array) -> bool:
		alarm.append_array(events.filter(SleepRoster.wakes))
		return not alarm.is_empty()
	assert_eq(Game.skip(500, stop), 1, "gleich nach dem Takt mit dem Ausfall")
	assert_eq(alarm.size(), 1)
	assert_true(alarm[0].blackout)


func test_bericht_passt_zum_konto() -> void:
	Game.sim = _evening()
	Game.feed = PhoneFeed.new()
	Game.feed.add({"t": 0.0, "app": PhoneFeed.BANK, "title": "von gestern", "body": "", "level": PhoneFeed.ALERT, "read": false, "thread": ""})
	var cash := Game.sim.ledger.cash
	var base := SleepReport.begin(Game.sim, Game.feed)
	Game.skip(2200)
	var r := SleepReport.finish(Game.sim, Game.feed, base)
	assert_eq(r.reason, SleepReport.MORNING)
	assert_almost_eq(r.hours, 11.0, 0.01)
	assert_gt(r.income, 0.0)
	assert_gt(r.costs, 0.0)
	assert_almost_eq(cash + r.income - r.costs, Game.sim.ledger.cash, 0.001)
	assert_gt(r.training.to, r.training.from)
	assert_eq(r.training.name, Game.sim.training.display_name)
	assert_gt(r.news.items.size(), 0)
	assert_false(r.news.items.any(func(n: Dictionary) -> bool: return n.title == "von gestern"))
	assert_lte(r.news.items.size(), SleepReport.NEWS)
	assert_eq(bytes_to_var(var_to_bytes(r)), r, "geht so über das Netz")


func test_bericht_ohne_training_und_mit_neuem_lauf() -> void:
	var run := {"id": &"v0_mini", "minor": 0, "name": "Mini", "at": 0.4, "done": false}
	assert_eq(SleepReport._training(run, {}), {})
	assert_eq(SleepReport._training({}, run).from, 0.0)
	var done := run.duplicate()
	done.done = true
	done.at = 1.0
	assert_true(SleepReport._training(run, done).done)
	assert_eq(SleepReport._training(done, done), {}, "war abends schon fertig")
