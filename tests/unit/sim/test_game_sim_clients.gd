extends GutTest
## Firmenkunden in der GameSim: Anfragen nach der Seed-Runde, Vorrang bei der Inferenz, Series A.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")


func _sim() -> GameSim:
	var c := Fixture.config_with_hall()
	c.cash = 200000.0
	var s := GameSim.new(c)
	s.add_server(1, &"server_racklord_2u", 0)
	for i in 4:
		s.add_gpu(10 + i, 1, &"gpu_verdia", 80.0)
	s.market.release("Test v1", 70.0)
	s.lineup[1] = {"minor": 0, "quality": 70.0}
	return s


func _wait_for_lead(s: GameSim) -> Dictionary:
	for i in 200:
		s.step(0.5)
		if not s.clients.leads.is_empty():
			return s.clients.leads[0]
	return {}


func test_vor_der_seed_runde_keine_firmen() -> void:
	var s := _sim()
	s.step(48.0)
	assert_eq(s.clients.leads.size(), 0)
	assert_does_not_have(Fixture.types(s.take_events()), &"lead_new")


func test_nach_der_seed_runde_kommen_anfragen() -> void:
	var s := _sim()
	s.funding.seed_done = true
	var l := _wait_for_lead(s)
	assert_false(l.is_empty())
	assert_has(Fixture.types(s.take_events()), &"lead_new")


func test_vertrag_bringt_umsatz_und_belegt_inferenz() -> void:
	var s := _sim()
	s.funding.seed_done = true
	var l := _wait_for_lead(s)
	s.market.quality = 99.0
	var r := s.accept_lead(int(l.id))
	assert_true(r.ok)
	assert_has(Fixture.types(s.take_events()), &"contract_signed")
	s.step(1.0)
	var st := s.stats()
	assert_eq(int(st.clients), 1)
	assert_gte(float(st.ce_inference), float(l.ce) - 0.01, "der Vertrag bekommt seine Leistung")
	var firm := 0.0
	for e: Dictionary in s.ledger.entries:
		if e.category == &"firmen":
			firm += float(e.amount)
	assert_gt(firm, 0.0)
	assert_gte(float(st.mrr), float(l.price), "Vertragsumsatz zählt zur MRR")


func test_ohne_inferenz_bricht_das_sla() -> void:
	var s := _sim()
	s.funding.seed_done = true
	var l := _wait_for_lead(s)
	s.market.quality = 99.0
	s.accept_lead(int(l.id))
	s.take_events()
	s.set_allocation(0.0, 0.0, 1.0)
	s.step(EnterpriseBook.WINDOW_H + 1.0)
	assert_has(Fixture.types(s.take_events()), &"sla_breach")


func test_zu_schwaches_modell_kann_nicht_unterschreiben() -> void:
	var s := _sim()
	s.funding.seed_done = true
	var l := _wait_for_lead(s)
	s.market.quality = float(l.min_q) - 5.0
	assert_false(s.accept_lead(int(l.id)).ok)
	assert_true(s.decline_lead(int(l.id)).ok)
	assert_false(s.decline_lead(int(l.id)).ok)


func test_series_a_nach_zehn_firmen() -> void:
	var s := _sim()
	s.funding.seed_done = true
	s.rent_site(&"hall")
	s.take_events()
	assert_eq(s.funding.current_round(), &"series_a")
	for i in Funding.A_CLIENTS:
		s.clients.contracts.append({"id": 100 + i, "company": "Firma %d" % i, "ce": 0.0, "price": 9000.0,
			"sla": 0.95, "since": 0.0, "strikes": 0, "win_h": 0.0, "win_ok": 0.0, "uptime": 1.0, "service": 1.0})
	s.step(0.1)
	assert_has(Fixture.types(s.take_events()), &"series_a_offer")
	assert_eq(StringName(s.funding.offer.round), &"series_a")
	var cash := s.ledger.cash
	var r := s.accept_offer()
	assert_true(r.ok)
	assert_true(s.funding.series_a_done)
	assert_almost_eq(s.ledger.cash - cash, Funding.A_AMOUNT, 1.0)
	assert_has(Fixture.types(s.take_events()), &"series_a_closed")
	assert_eq(s.funding.current_round(), &"")
	assert_true(bool(s.milestone_flags()[&"series_a"]))


func test_series_a_braucht_alle_kriterien() -> void:
	var st := {"top_major": 1, "sites_rented": 2, "clients": 9, "mrr": 100000.0}
	assert_false(Funding.all_met(st, &"series_a"))
	st.clients = 10
	assert_true(Funding.all_met(st, &"series_a"))
	st.top_major = 0
	assert_false(Funding.all_met(st, &"series_a"))


func test_vertrieb_taucht_nach_der_seed_runde_auf() -> void:
	var s := GameSim.new(Fixture.config())
	s.candidates.append({"id": &"vertrieb", "name": "Mira", "role": &"sales", "skill": 3, "salary": 3800.0, "unlock": &"seed"})
	s.step(0.1)
	assert_false(s.available_candidates().any(func(c: Dictionary) -> bool: return c.id == &"vertrieb"))
	s.funding.seed_done = true
	s.step(0.1)
	assert_true(s.available_candidates().any(func(c: Dictionary) -> bool: return c.id == &"vertrieb"))


func test_firmen_werden_gespeichert() -> void:
	var s := _sim()
	s.funding.seed_done = true
	var l := _wait_for_lead(s)
	s.market.quality = 99.0
	s.accept_lead(int(l.id))
	var copy := GameSim.new(Fixture.config_with_hall())
	copy.load_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	assert_eq(copy.clients.paying(), 1)
	assert_eq(copy.stats().clients, 1)


## Balancing: Mit v1, der Halle und genug GPUs kommt die Series A in ein paar Spieltagen,
## wenn man jede passende Anfrage annimmt.
func test_series_a_in_wenigen_tagen_erreichbar() -> void:
	var s := _sim()
	s.funding.seed_done = true
	s.rent_site(&"hall")
	for k in 6:
		s.add_server(100 + k, &"server_racklord_2u", k, &"hall")
		for i in 4:
			s.add_gpu(200 + k * 10 + i, 100 + k, &"gpu_verdia", 80.0)
	s.take_events()
	var hours := -1.0
	for h in 400:
		s.step(1.0)
		for l: Dictionary in s.clients.leads.duplicate():
			if s.market.quality >= float(l.min_q) and s.clients.reserved_ce() + float(l.ce) < s.ce_total * 0.8:
				s.accept_lead(int(l.id))
		if s.take_events().any(func(e: Dictionary) -> bool: return e.type == &"series_a_offer"):
			hours = float(h + 1)
			break
	gut.p("Series A nach %.0f h, %d Firmen, MRR %.0f, %.0f CE" % [hours, s.clients.paying(), s.stats().mrr, s.ce_total])
	assert_between(hours, 48.0, 200.0, "zwei bis acht Spieltage nach der Seed-Runde")
