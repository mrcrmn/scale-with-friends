extends GutTest
## Tests für den Orchestrator der Simulation.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")


func _sim() -> GameSim:
	return GameSim.new(Fixture.config())


## Server mit einer GPU eingebaut und eingesteckt
func _running_sim() -> GameSim:
	return Fixture.with_server(_sim())


func test_bestellen_kostet_geld_und_kommt_an() -> void:
	var s := _sim()
	var r := s.order(&"gpu_verdia")
	assert_true(r.ok)
	assert_almost_eq(s.ledger.cash, 12000.0 - 2800.0, 0.01)
	s.step(3.1)
	var types := Fixture.types(s.take_events())
	assert_has(types, &"order_arrived")
	assert_true(s.collect_order(r.order.id).ok)


func test_der_bote_uebergibt_und_meldet_es_einmal() -> void:
	var s := _sim()
	s.orders.courier = true
	var r := s.order(&"gpu_verdia")
	s.take_events()
	s.step(2.9)
	assert_eq(Fixture.types(s.take_events()).filter(func(t: StringName) -> bool: return t == &"order_due").size(), 1)
	assert_false(s.collect_order(r.order.id).ok, "liegt noch im Van")
	assert_true(s.order_delivered(r.order.id).ok)
	var e := s.take_events().filter(func(x: Dictionary) -> bool: return x.type == &"order_arrived")
	assert_eq(e.size(), 1)
	assert_true(e[0].handed, "steht schon an der Tür")
	assert_false(s.order_delivered(r.order.id).ok)
	assert_true(s.collect_order(r.order.id).ok)


func test_zu_teuer() -> void:
	var s := _sim()
	for i in 4:
		assert_true(s.order(&"server_racklord_2u").ok)
	var r := s.order(&"server_racklord_2u")
	assert_false(r.ok, "12.000 € plus 8.000 € Kredit reichen für keine fünf Server")


func test_gpu_nur_in_server_mit_freiem_platz() -> void:
	var s := _running_sim()
	for i in 3:
		assert_true(s.add_gpu(10 + i, 1, &"gpu_verdia", 50.0).ok)
	assert_false(s.add_gpu(20, 1, &"gpu_verdia", 50.0).ok)
	assert_false(s.add_gpu(21, 99, &"gpu_verdia", 50.0).ok)
	assert_false(s.add_gpu(22, 1, &"server_racklord_2u", 50.0).ok)


func test_training_bis_release() -> void:
	var s := _running_sim()
	assert_false(s.release_model().ok)
	assert_true(s.start_training(&"v0_mini").ok)
	assert_false(s.start_training(&"v0_mini").ok, "nur ein Training gleichzeitig")
	s.set_door(true)
	s.step(20.0)
	assert_gt(s.ce_training, 0.0)
	assert_true(s.training.can_release())
	var r := s.release_model()
	assert_true(r.ok)
	assert_true(s.market.released)
	s.step(0.1)
	var types := Fixture.types(s.take_events())
	assert_has(types, &"checkpoint")
	assert_has(types, &"model_released")
	assert_has(types, &"candidate_available")
	assert_true(s.hire(&"studienfreund").ok)


func test_ausgesteckt_rechnet_nichts() -> void:
	var s := _sim()
	s.add_server(1, &"server_racklord_2u")
	s.add_gpu(2, 1, &"gpu_verdia", 80.0)
	s.start_training(&"v0_mini")
	s.step(2.0)
	assert_eq(s.ce_total, 0.0)
	s.plug(1, 0)
	s.step(0.5)
	assert_gt(s.ce_total, 0.0)


func test_ueberlast_wirft_sicherung() -> void:
	var s := _sim()
	s.add_server(1, &"server_racklord_2u", 0)
	s.add_server(2, &"server_racklord_2u", 0)
	s.add_server(3, &"server_racklord_2u", 0)
	for i in 4:
		s.add_gpu(10 + i, 1, &"gpu_verdia", 80.0)
		s.add_gpu(20 + i, 2, &"gpu_verdia", 80.0)
		s.add_gpu(30 + i, 3, &"gpu_verdia", 80.0)
	s.start_training(&"v0_mini")
	s.step(1.0)
	var types := Fixture.types(s.take_events())
	assert_has(types, &"breaker_tripped")
	assert_eq(s.ce_total, 0.0)
	s.plug(2, 1)
	s.plug(3, 2)
	assert_true(s.reset_breaker(0).ok)
	s.step(0.5)
	assert_gt(s.ce_total, 0.0)


func test_geschlossene_garage_wird_warm() -> void:
	var closed := _running_sim()
	var open := _running_sim()
	for s: GameSim in [closed, open]:
		s.add_gpu(3, 1, &"gpu_verdia", 80.0)
		s.start_training(&"v0_mini")
	open.set_door(true)
	open.add_device(50, &"fan", 1)
	closed.step(6.0)
	open.step(6.0)
	assert_eq(open.cooling.fans, 1)
	assert_gt(closed.cooling.temp - closed.cooling.outside, 3.0, "zu ist es deutlich wärmer als draußen")
	assert_lt(open.cooling.temp, closed.cooling.temp - 2.0, "Tor und Ventilator kühlen")


func test_strom_und_gehalt_kosten_geld() -> void:
	var s := _running_sim()
	s.start_training(&"v0_mini")
	s.step(10.0)
	assert_lt(s.ledger.cash, 12000.0)
	assert_gt(s.stats().opex_day, 0.0)


func test_statistik_hat_alle_felder() -> void:
	var st := _running_sim().stats()
	for k in ["cash", "mrr", "users", "ce", "temp", "power_kw", "runway_days", "training", "offer"]:
		assert_has(st, k)


func test_speichern_und_laden() -> void:
	var s := _running_sim()
	s.start_training(&"v0_mini")
	s.add_device(50, &"fan", 1)
	s.order(&"gpu_verdia")
	s.step(30.0)
	s.release_model()
	s.step(5.0)
	var json: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict()))
	var t := _sim()
	t.load_dict(json)
	assert_almost_eq(t.time_h, s.time_h, 0.0001)
	assert_almost_eq(t.ledger.cash, s.ledger.cash, 0.01)
	assert_almost_eq(t.market.users, s.market.users, 0.01)
	assert_eq(t.training.reached, s.training.reached)
	s.step(2.0)
	t.step(2.0)
	assert_almost_eq(t.market.users, s.market.users, 0.5, "läuft nach dem Laden gleich weiter")
