extends GutTest
## Kernkraftwerk auf Karte, Telefon und in den Feiern: Jeder Stand hat Text, Knopf und Meldung.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")

var sim: GameSim
var config: Dictionary
var feed: PhoneFeed


func before_each() -> void:
	var c := Fixture.config()
	c.cash = 20000000.0
	c.events_enabled = false
	c.sites = [{"id": TurnkeyFloor.DATACENTER, "name": "Data Center", "tier": 3, "rent_month": 100.0, "deposit": 1.0}]
	config = c
	sim = GameSim.new(c)
	feed = PhoneFeed.new()


func _card() -> Dictionary:
	return PlantView.card(AppSnapshot.build(sim).plant)


func _step(hours := 0.1) -> Array:
	sim.step(hours)
	return sim.take_events().filter(func(e: Dictionary) -> bool: return String(e.type).begins_with("plant_"))


func test_card_follows_the_whole_story() -> void:
	var c := _card()
	assert_eq([c.state, c.action], [PlantView.LOCKED, &""], "ohne Rechenzentrum nur ein Schild")
	sim.sites.rent(TurnkeyFloor.DATACENTER)
	c = _card()
	assert_eq([c.state, c.action, c.affordable], [PlantView.SALE, PlantDeal.BUY, true])
	PlantDeal.act(sim, PlantDeal.BUY)
	c = _card()
	assert_eq([c.state, c.action], [PlantSource.RUIN, PlantDeal.RESTORE])
	assert_true(c.has("build_text"), "vor dem Restaurieren steht da, wie lange es dauert")
	PlantDeal.act(sim, PlantDeal.RESTORE)
	_step(PlantDeal.data().build_h * 0.5)
	c = _card()
	assert_eq([c.state, c.action], [PlantSource.BUILDING, &""])
	assert_almost_eq(float(c.progress), 0.5, 0.05)
	_step(PlantDeal.data().build_h)
	assert_eq(_card().state, PlantSource.IDLE)
	PlantDeal.online(sim, 125.0, 2, 3)
	c = _card()
	assert_eq([c.state, c.action], [PlantSource.RUNNING, PlantDeal.STOP])
	assert_eq(c.record_text, "2:05 · ★★☆")
	PlantDeal.scram(sim, "Too hot")
	c = _card()
	assert_eq([c.state, c.action], [PlantSource.FAULT, &""])
	assert_ne(c.progress_text, "")


func test_too_expensive_is_shown_but_not_buyable() -> void:
	sim.sites.rent(TurnkeyFloor.DATACENTER)
	sim.ledger.cash = 1000.0
	var c := _card()
	assert_eq(c.action, PlantDeal.BUY)
	assert_eq(c.affordable, sim.ledger.available() >= PlantDeal.data().price)


## Die Stadt meldet sich genau einmal, auch über Speichern und Laden hinweg.
func test_offer_comes_once() -> void:
	assert_eq(_step(), [])
	sim.sites.rent(TurnkeyFloor.DATACENTER)
	assert_eq(_step().map(func(e: Dictionary) -> StringName: return e.type), [&"plant_offer"])
	assert_eq(_step(), [])
	var copy := GameSim.new(config)
	copy.load_dict(sim.to_dict())
	copy.step(0.1)
	assert_false(copy.take_events().any(func(e: Dictionary) -> bool: return e.type == &"plant_offer"))


func test_every_event_makes_news() -> void:
	var seen := {}
	sim.sites.rent(TurnkeyFloor.DATACENTER)
	var events := _step()
	PlantDeal.act(sim, PlantDeal.BUY)
	PlantDeal.act(sim, PlantDeal.RESTORE)
	events += _step(PlantDeal.data().build_h + 1.0)
	PlantDeal.scram(sim, "Too hot")
	events += _step(PlantDeal.data().trip_pause_h + 1.0)
	PlantDeal.online(sim, 90.0, 3, 1)
	events += _step()
	PlantDeal.act(sim, PlantDeal.STOP)
	events += _step()
	for e: Dictionary in events:
		var n := feed.from_event(e)
		assert_false(n.is_empty(), "%s: Meldung" % e.type)
		assert_false(String(n.title).contains("%") or String(n.body).contains("%s"), "%s: %s" % [e.type, n])
		seen[e.type] = true
	for type: StringName in [&"plant_offer", &"plant_bought", &"plant_building", &"plant_ready", &"plant_scram", &"plant_cooled", &"plant_online", &"plant_stopped"]:
		assert_true(seen.has(type), type)
	assert_eq(Milestones.headline({"type": &"plant_online", "kw": 10000.0}), "+" + Fmt.kw(10000.0))


# --- Anzeige und Stand übers Netz ----------------------------------------------------------

func test_view_runs_on_between_two_states() -> void:
	var l := StartupLogic.new()
	l.start()
	l.join(1)
	l.take(1, StartupLogic.DESK)
	l.orders.append({"id": 1, "valve": 0, "want": 1.0, "left": 9.0, "total": 9.0, "called": true, "still": 0.0})
	l.power = 0.5
	var v := ReactorView.new()
	v.snap(l)
	assert_almost_eq(v.power, 0.5, 0.001)
	l.power = 0.7
	v.follow(l, 0.1, false)
	assert_between(v.power, 0.5, 0.7, "zieht weich nach")
	assert_almost_eq(float(l.orders[0].left), 8.9, 0.001, "Restzeit läuft auch ohne neuen Stand")


## Ein verspätetes Paket aus dem beendeten Versuch darf das Ergebnis nicht wieder aufheben.
func test_late_state_does_not_revive_a_finished_run() -> void:
	var host := StartupLogic.new()
	host.start()
	host.join(1)
	host.take(1, StartupLogic.DESK)
	var old := host.to_state()
	host.red_button(1)
	var guest := StartupLogic.new()
	guest.apply_state(host.to_state())
	assert_false(guest.is_live())
	guest.apply_state(old)
	assert_false(guest.is_live(), "alter Stand abgelehnt")
	host.start()
	host.join(1)
	host.take(1, StartupLogic.DESK)
	guest.apply_state(host.to_state())
	assert_true(guest.is_live(), "neuer Versuch kommt an")
