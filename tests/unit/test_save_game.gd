extends GutTest
## Spielstand: Feed, Inventar und Simulation überstehen den Weg durch den JSON-Text.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")
const NAME := "gut_test_save"


func after_all() -> void:
	SaveGame.remove(NAME)
	SaveGame.remove("_gut_hidden")
	for i in 4:
		SaveGame.remove("gutprune_%d" % i)


func test_neuer_name_ist_gueltig() -> void:
	var n := SaveGame.new_name()
	assert_true(n.begins_with(SaveGame.AUTO_PREFIX))
	assert_eq(SaveGame.clean_name(n), n)


func test_pruefstaende_tauchen_nicht_auf() -> void:
	assert_true(SaveGame.write("_gut_hidden", {"summary": {"day": 3, "cash": 50.0}}))
	assert_false("_gut_hidden" in SaveGame.list())
	# Kurzinfo fürs Menü
	var s := SaveGame.summary("_gut_hidden")
	assert_eq(s.day, 3)
	assert_almost_eq(s.cash, 50.0, 0.001)
	assert_gt(s.saved_at, 0.0)
	assert_eq(SaveGame.summary("gibt_es_nicht"), {})


func test_aufraeumen_behaelt_die_neuesten() -> void:
	for i in 4:
		SaveGame.write("gutprune_%d" % i, {})
	SaveGame.prune(2, "gutprune_")
	var left := Array(SaveGame.list()).filter(func(n: String) -> bool: return n.begins_with("gutprune_"))
	assert_eq(left.size(), 2)


func _sim() -> GameSim:
	var s := GameSim.new(Fixture.config())
	s.add_server(1, &"server_racklord_2u", 0)
	s.add_gpu(2, 1, &"gpu_verdia", 80.0)
	s.add_device(7, &"fan", 1)
	s.order(&"gpu_verdia")
	s.set_allocation(0.0, 1.0, 0.0)
	s.start_training(&"v0_mini")
	for i in 30:
		s.step(0.5)
	return s


func test_typen_bleiben_erhalten() -> void:
	var d := {
		"version": 1, "name": &"kiste", "n": 5, "f": 2.5, "xf": Transform3D(Basis(), Vector3(1, 2, 3)),
		"by_uid": {3: {"kind": &"gpu"}}, "list": [Vector3.UP, null, "x"],
	}
	var back := SaveGame.decode(SaveGame.encode(d))
	assert_eq(back, d)
	assert_typeof(back.name, TYPE_STRING_NAME)
	assert_typeof(back.n, TYPE_INT)
	assert_true((back.by_uid as Dictionary).has(3))


func test_kaputter_text_gibt_leeres_dict() -> void:
	assert_eq(SaveGame.decode("nicht json"), {})
	assert_eq(SaveGame.decode("{\"a\": 1}"), {})


func test_name_ohne_pfad() -> void:
	assert_eq(SaveGame.clean_name("../../etc/passwd"), "etcpasswd")
	assert_eq(SaveGame.clean_name("  "), "autosave")
	assert_eq(SaveGame.clean_name("Garage_2-b"), "Garage_2-b")


func test_sim_rundreise_ueber_datei() -> void:
	var s := _sim()
	assert_true(SaveGame.write(NAME, {"sim": s.to_dict()}))
	assert_true(SaveGame.exists(NAME))
	assert_true(NAME in SaveGame.list())
	var loaded := SaveGame.read(NAME)
	var t := GameSim.new(Fixture.config())
	t.load_dict(loaded.sim)
	# JSON hält 15 gültige Stellen; verglichen wird deshalb der Text
	assert_eq(SaveGame.encode(t.to_dict()), SaveGame.encode(s.to_dict()))
	assert_almost_eq(t.ledger.cash, s.ledger.cash, 0.001)
	# Geladene Geräte kennen sofort ihren Strom (kein Flackern bis zum nächsten Schritt)
	assert_true(bool(t.devices[7].powered))
	# Und laufen danach gleich weiter
	s.step(1.0)
	t.step(1.0)
	assert_almost_eq(t.ledger.cash, s.ledger.cash, 0.000001)
	assert_almost_eq(t.time_h, s.time_h, 0.0001)


func test_feed_rundreise() -> void:
	var f := PhoneFeed.new()
	f.push_events([{"type": &"breaker_tripped", "circuit": 1, "t": 2.0}])
	f.push_events([{"type": &"candidate_available", "candidate": {"name": "Jonas", "salary": 1500.0}, "t": 3.0}])
	var g := PhoneFeed.new()
	g.load_dict(SaveGame.decode(SaveGame.encode({"version": 1, "feed": f.to_dict()})).feed)
	assert_eq(g.items, f.items)
	assert_eq(g.threads, f.threads)
	assert_typeof(g.items[0].app, TYPE_STRING_NAME)
	# Neue Meldungen bekommen weiter eindeutige Nummern
	var n := g.push_events([{"type": &"overdrawn", "t": 4.0}])
	assert_gt(int(n[0].id), int(f.items[-1].id))


func test_inventar_rundreise() -> void:
	var inv := Inventory.new()
	inv.add(ItemInstance.new(ItemDB.get_item(&"akkuschrauber"), 11))
	inv.add(ItemInstance.new(ItemDB.get_item(&"cuttermesser"), 12))
	inv.selected = 1
	var other := Inventory.new()
	watch_signals(other)
	other.load_dict(SaveGame.decode(SaveGame.encode({"version": 1, "inv": inv.to_dict()})).inv)
	assert_signal_emitted(other, "changed")
	assert_eq(other.selected, 1)
	assert_eq(other.hotbar.size(), Inventory.HOTBAR_SIZE)
	assert_eq(other.hotbar[0].uid, 11)
	assert_eq(other.hotbar[1].data.id, &"cuttermesser")
	assert_null(other.hotbar[2])
