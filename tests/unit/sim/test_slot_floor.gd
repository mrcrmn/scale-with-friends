extends GutTest
## Casino in der Simulation: Einsatz sofort weg, Gewinn erst, wenn die Walzen stehen,
## nur Bargeld, ein Dreh je Automat, eine Zeile je Stunde im Konto.


func _sim(cash := 1000.0) -> GameSim:
	return GameSim.new({"seed": 3, "cash": cash, "credit": 8000.0, "events_enabled": false})


func test_einsatz_und_gewinn() -> void:
	var s := _sim()
	var r := s.play_slots(0, 50)
	assert_true(r.ok)
	assert_eq(s.ledger.cash, 950.0, "Einsatz ist sofort weg")
	assert_eq(r.payout, SlotLogic.payout(r.stops))
	assert_false(s.play_slots(0, 50).ok, "Walzen drehen noch")
	assert_true(s.play_slots(1, 10).ok, "der Automat daneben ist frei")
	s.step_slots(SlotFloor.SPIN_SECONDS * 0.5)
	assert_eq(s.ledger.cash, 940.0, "Gewinn kommt nicht vor dem Stillstand")
	s.step_slots(SlotFloor.SPIN_SECONDS)
	assert_true(s.slots.is_free(0))
	var kinds := s.take_events().map(func(e: Dictionary) -> StringName: return e.type)
	assert_eq(kinds.count(&"slot_spin"), 2)


func test_kein_kredit_und_nur_erlaubte_einsaetze() -> void:
	var s := _sim(40.0)
	assert_false(s.play_slots(0, 50).ok, "Kreditrahmen zählt nicht")
	assert_false(s.play_slots(0, 11).ok)
	assert_false(s.play_slots(0, -10).ok)
	assert_false(s.play_slots(7, 10).ok)
	assert_eq(s.ledger.cash, 40.0)
	assert_true(s.play_slots(2, 10).ok)


func test_lange_reihe_bringt_etwa_99_prozent() -> void:
	var l := Ledger.new(10000000.0, 0.0)
	var f := SlotFloor.new()
	f.rng.seed = 11
	var n := 40000
	for i in n:
		f.play(0, 10, l, 0.0)
		f.step(10.0, l, 0.0)
	var back := 1.0 + (l.cash - 10000000.0) / (n * 10.0)
	assert_almost_eq(back, 0.99, 0.1)
	assert_eq(l.entries.size(), 1, "eine Zeile je Spielstunde")
	assert_eq(l.revenue_per_day(0.0), 0.0, "zählt nicht als Umsatz")


func test_speichern_mitten_im_dreh() -> void:
	var s := _sim()
	var r := s.play_slots(2, 200)
	var json: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict()))
	var t := _sim()
	t.load_dict(json)
	assert_eq(t.slots.stops[2], r.stops)
	assert_false(t.slots.is_free(2))
	t.step_slots(5.0)
	assert_eq(t.ledger.cash, 800.0 + 200.0 * r.payout, "der Gewinn geht nicht verloren")


func test_befehl_vom_gast_wird_geprueft() -> void:
	assert_eq(AppCommands.sanitize({"cmd": "play_slots", "machine": 1.0, "bet": 50.0}), AppCommands.play_slots(1, 50))
	assert_eq(AppCommands.sanitize({"cmd": "play_slots", "machine": "x", "bet": 50}), {})
	var s := _sim()
	assert_true(AppCommands.apply(s, {"cmd": "play_slots", "machine": 1, "bet": 50}).ok)
	assert_false(AppCommands.apply(s, {"cmd": "play_slots", "machine": 1, "bet": 1000000}).ok)
