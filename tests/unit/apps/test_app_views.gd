extends GutTest
## Tests für Snapshot und Anzeige-Daten der Apps.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")


func _sim() -> GameSim:
	return GameSim.new(Fixture.config())


func _running_sim() -> GameSim:
	return Fixture.with_server(_sim())


func test_snapshot_ist_serialisierbar() -> void:
	var s := _running_sim()
	s.order(&"gpu_verdia")
	s.start_training(&"v0_mini")
	s.step(1.0)
	var snap := AppSnapshot.build(s)
	for key in ["stats", "catalog", "orders", "models", "training", "alloc", "circuits", "entries", "team", "candidates", "criteria"]:
		assert_true(snap.has(key), "Snapshot hat %s" % key)
	# Übers Netz geht nur, was var_to_bytes ohne Objekte schafft
	var back: Variant = bytes_to_var(var_to_bytes(snap))
	assert_eq(typeof(back), TYPE_DICTIONARY)
	assert_eq((back as Dictionary).catalog.size(), snap.catalog.size())


func test_snapshot_neueste_zuerst() -> void:
	var s := _sim()
	s.order(&"fan_frostbyte")
	s.order(&"gpu_verdia")
	var snap := AppSnapshot.build(s)
	assert_eq(snap.orders[0].item_id, &"gpu_verdia")
	assert_eq(snap.entries[0].category, &"einkauf")


func test_shop_karten() -> void:
	var snap := AppSnapshot.build(_sim())
	var cards := AppViews.shop(snap)
	assert_eq(cards.size(), 4)
	var gpu: Dictionary = cards.filter(func(c: Dictionary) -> bool: return c.id == &"gpu_verdia")[0]
	assert_eq(gpu.price_text, "€2,800")
	assert_true(gpu.affordable)
	assert_has(gpu.specs, "10 CE")
	assert_string_contains(gpu.delivery_text, "Delivery")
	var server: Dictionary = cards.filter(func(c: Dictionary) -> bool: return c.id == &"server_racklord_2u")[0]
	assert_eq(server.store, &"", "in diesen Testdaten steht er in keinem Laden")
	assert_has(server.specs, "4 GPU slots")
	assert_eq(server.stock_text, "2 left")


func test_shop_ausverkauft_und_zu_teuer() -> void:
	var s := _sim()
	s.order(&"gpu_verdia", 3)
	var snap := AppSnapshot.build(s)
	var gpu: Dictionary = AppViews.shop(snap).filter(func(c: Dictionary) -> bool: return c.id == &"gpu_verdia")[0]
	assert_string_contains(gpu.stock_text, "Out of stock")
	assert_eq(gpu.stock_level, AppViews.WARN)
	var q := AppViews.quote(snap, &"server_racklord_2u", 4)
	assert_false(q.ok)
	assert_eq(q.reason, "Not enough money")


func test_lieferungen() -> void:
	var s := _sim()
	s.order(&"gpu_verdia", 2)
	s.step(1.0)
	var d := AppViews.deliveries(AppSnapshot.build(s))
	assert_eq(d.open.size(), 1)
	assert_eq(d.open[0].title, "2× Verdia T40")
	assert_string_contains(d.open[0].status_text, "Arrives in")
	assert_between(float(d.open[0].progress), 0.2, 0.5)
	s.step(2.5)
	d = AppViews.deliveries(AppSnapshot.build(s))
	assert_true(d.open.is_empty() or d.open[0].status_text == "At the front door" or String(d.open[0].status_text).begins_with("Delayed"))


func test_compute_ohne_gpu() -> void:
	var c := AppViews.compute(AppSnapshot.build(_sim()))
	assert_eq(c.level, AppViews.WARN)
	assert_string_contains(c.note, "No GPUs")
	assert_false(c.training.active)
	assert_eq(c.training.models.size(), 3)
	assert_true(c.training.models[0].can_start)
	assert_false(c.training.models[1].can_start)
	assert_eq(c.training.models[1].lock_text, "Release v0 first")


func test_compute_zeigt_die_zugeteilte_leistung() -> void:
	# Ohne veröffentlichtes Modell nutzt die Inferenz nichts; der Regler zeigt trotzdem, was ihr gehört
	var snap := {"stats": {"ce": 200.0, "ce_nominal": 200.0, "gpus": 4, "ce_inference": 0.0},
		"alloc": {&"inference": 0.5, &"training": 0.25, &"research": 0.25, &"mining": 0.0}}
	var texts: Array = AppViews.compute(snap).rows.map(func(r: Dictionary) -> String: return r.ce_text)
	assert_eq(texts, ["100 CE", "50 CE", "50 CE", "0 CE"])


func test_compute_training() -> void:
	var s := _running_sim()
	s.set_allocation(0.0, 1.0, 0.0)
	assert_true(s.start_training(&"v0_mini").ok)
	s.step(2.0)
	var tr: Dictionary = AppViews.compute(AppSnapshot.build(s)).training
	assert_true(tr.active)
	assert_gt(float(tr.fraction), 0.0)
	assert_string_contains(tr.eta_text, "left")
	assert_false(tr.can_release)
	assert_eq(tr.checkpoints.size(), 4)
	assert_false(tr.models[0].can_start, "Während eines Laufs kein zweiter Start")


func test_pricing_ohne_modell() -> void:
	var p := AppViews.pricing(AppSnapshot.build(_sim()))
	assert_false(p.released)
	assert_eq(p.level, AppViews.WARN)
	assert_string_contains(p.margin_text, "/day")


func test_team_und_bank() -> void:
	var snap := AppSnapshot.build(_sim())
	var t := AppViews.team(snap)
	assert_true(t.members.is_empty())
	var b := AppViews.bank(snap)
	assert_eq(b.cash_text, "€12,000")
	assert_string_contains(b.credit_text, "€8,000")
	var p := AppViews.person({"id": &"x", "name": "Lea", "role": &"researcher", "skill": 1, "salary": 1200.0, "traits": [&"night_owl"]})
	assert_eq(p.role_text, "AI researcher")
	assert_eq(p.traits[0], "Night owl")
	assert_eq(p.salary_text, "€1,200/month")


func test_seed_kriterien() -> void:
	var sd := AppViews.seed_round(AppSnapshot.build(_sim()))
	assert_eq(sd.total, 4)
	assert_eq(sd.met, 0)
	assert_false(sd.done)
	assert_true(sd.offer.is_empty())


func test_status_und_startseite() -> void:
	var s := _running_sim()
	var st := AppViews.status(AppSnapshot.build(s))
	assert_eq(st.circuits.size(), 3)
	assert_eq(st.circuits[0].label, "Circuit 1")
	assert_eq(st.breaker_note, "")
	var h := AppViews.home(AppSnapshot.build(s))
	assert_eq(h.day_text, "Day 1")
	assert_eq(h.seed_text, "0/4")


func test_naechster_schritt() -> void:
	var c := Fixture.config()
	for id: StringName in [&"cuttermesser", &"akkuschrauber", &"antistatik_armband"]:
		c.catalog.append({"id": id, "name": String(id), "price": 20.0, "kind": &"paket", "hours": 1.0, "stock": -1})
		c.hardware[id] = {"kind": &"tool"}
	c.catalog.append({"id": &"rack_kit", "name": "Rack", "price": 380.0, "kind": &"paket", "hours": 1.5, "stock": -1})
	c.hardware[&"rack_kit"] = {"kind": &"rack"}
	var s := GameSim.new(c)
	var step := GoalSteps.next(AppSnapshot.build(s))
	assert_eq(step.step, 1)
	assert_eq(step.title, "Buy your tools")
	assert_eq(step.app, &"shop")
	s.order(&"cuttermesser")
	s.order(&"akkuschrauber")
	assert_eq(GoalSteps.next(AppSnapshot.build(s)).step, 1, "ein Werkzeug fehlt noch")
	s.order(&"antistatik_armband")
	assert_eq(GoalSteps.next(AppSnapshot.build(s)).title, "Buy a rack")
	s.order(&"rack_kit")
	assert_eq(GoalSteps.next(AppSnapshot.build(s)).step, 3, "Rack bestellt: als Nächstes der Server")
	s.order(&"server_racklord_2u")
	assert_eq(GoalSteps.next(AppSnapshot.build(s)).step, 4, "Server bestellt: als Nächstes die GPU")
	s.order(&"gpu_verdia")
	assert_eq(GoalSteps.next(AppSnapshot.build(s)).step, 5, "alles bestellt: einbauen")
	Fixture.with_server(s)
	step = GoalSteps.next(AppSnapshot.build(s))
	assert_eq(step.step, 6)
	assert_eq(step.app, &"models")
	s.start_training(&"v0_mini")
	assert_eq(GoalSteps.next(AppSnapshot.build(s)).step, 7)
	assert_false(step.done)


func test_aufbau_in_der_welt_zaehlt_wie_gekauft() -> void:
	var c := Fixture.config()
	c.catalog.append({"id": &"cuttermesser", "name": "Cutter", "price": 15.0, "kind": &"paket", "hours": 1.0, "stock": -1})
	c.hardware[&"cuttermesser"] = {"kind": &"tool"}
	var s := GameSim.new(c)
	s.setup = {"tools": 1, "rack": true}
	assert_eq(GoalSteps.next(AppSnapshot.build(s)).title, "Buy a server", "Startpaket oder alter Spielstand")
	s.setup = {}
	assert_eq(GameSim.new(c).to_dict().get("setup"), {}, "setup wird gespeichert")


func test_rack_und_markt() -> void:
	var s := _running_sim()
	s.add_device(9, &"fan", 1)
	s.step(0.5)
	var snap := AppSnapshot.build(s)
	var rack := AppViews.rack(snap)
	assert_eq(rack.servers.size(), 1)
	assert_eq(rack.servers[0].gpus.size(), 1)
	assert_eq(rack.servers[0].free, 3)
	assert_eq(rack.devices.size(), 1)
	assert_eq(rack.devices[0].label, "Fan")
	var m := AppViews.market(snap)
	assert_true(m.rows[-1].mine)
	assert_eq(m.rows[-1].quality_text, "—")
	assert_eq(typeof(bytes_to_var(var_to_bytes(snap))), TYPE_DICTIONARY)


func test_forschung() -> void:
	var s := _sim()
	var r := AppViews.research(AppSnapshot.build(s))
	assert_eq(r.branches.size(), TechTree.BRANCHES.size())
	assert_true(r.active.is_empty())
	assert_ne(r.hint, "")
	var arch: Dictionary = r.branches[0]
	assert_eq(arch.nodes[0].id, &"bigger_attention")
	assert_true(arch.nodes[0].can_pick)
	assert_false(arch.nodes[1].can_pick)
	assert_eq(arch.nodes[1].effects_text, "+4 quality · −10% training cost")
	s.set_research(&"bigger_attention")
	r = AppViews.research(AppSnapshot.build(s))
	assert_eq(r.active.name, "Bigger Attention")


func test_effekt_texte() -> void:
	assert_eq(AppViews.effect_texts({&"tokens": 0.25, &"heat": -0.2}), PackedStringArray(["+25% tokens per CE", "−20% heat"]))


func test_training_sicherung_und_evaluation() -> void:
	var s := _running_sim()
	s.set_allocation(0.0, 1.0, 0.0)
	var empty := AppViews.training(AppSnapshot.build(s))
	assert_eq(empty.save_modes.size(), 3, "Modus schon vor dem Start wählbar")
	s.start_training(&"v0_mini")
	while not s.training.can_release():
		s.step(1.0)
	var t := AppViews.training(AppSnapshot.build(s))
	assert_eq(t.save_modes.filter(func(m: Dictionary) -> bool: return m.active).size(), 1)
	assert_string_contains(t.saved_text, "Saved")
	assert_true(t.can_evaluate)
	assert_false(t.evaluated)
	assert_ne(t.release_warning, "")
	s.evaluate_model()
	s.step(0.2)
	t = AppViews.training(AppSnapshot.build(s))
	assert_true(t.evaluating)
	assert_false(t.can_release, "nicht während der Evaluation")
	assert_string_contains(t.eta_text, "evaluating")


func test_standorte() -> void:
	var c := Fixture.config_with_hall()
	c.cash = 5000.0
	var s := GameSim.new(c)
	var v := AppViews.sites(AppSnapshot.build(s))
	assert_eq(v.rows.size(), 2)
	assert_eq(v.rows[0].state, &"rented", "die Garage gehört uns von Anfang an")
	assert_eq(v.rows[1].state, &"locked")
	assert_false(v.rows[1].can_rent)
	s.funding.seed_done = true
	v = AppViews.sites(AppSnapshot.build(s))
	assert_eq(v.rows[1].state, &"available")
	assert_true(v.rows[1].can_rent)
	assert_false(v.rows[1].affordable, "Kaution 18000 bei 5000 Kasse und 8000 Kredit")
	s.ledger.cash = 50000.0
	assert_true(AppViews.sites(AppSnapshot.build(s)).rows[1].affordable)
	assert_true(s.rent_site(&"hall").ok)
	v = AppViews.sites(AppSnapshot.build(s))
	assert_eq(v.rows[1].state, &"rented")
	assert_false(v.rows[1].can_rent)
	assert_eq(v.rows[1].level, &"ok")
	assert_eq(typeof(bytes_to_var(var_to_bytes(AppSnapshot.build(s)))), TYPE_DICTIONARY)


func test_naechster_schritt_halle_firmen_series_a_und_v2() -> void:
	var st := {"released": true, "users": Funding.MIN_USERS, "mrr": Funding.MIN_MRR, "team": Funding.MIN_TEAM,
		"seed_done": true, "site_tier": 1, "top_major": 1}
	var snap := {"stats": st, "servers": [{"gpus": [{}]}], "training": {},
		"sites": [{"id": &"garage", "tier": 1, "rented": true, "gpus": 1}, {"id": &"hall", "tier": 2, "rented": false, "gpus": 0}]}
	var step := GoalSteps.next(snap)
	assert_eq(step.title, "Rent the business park hall")
	assert_eq(step.app, &"sites")
	assert_false(step.done)
	st.site_tier = 2
	snap.sites[1].rented = true
	step = GoalSteps.next(snap)
	assert_eq(step.title, "Move GPUs to the hall")
	assert_eq(step.place, &"hall")
	snap.sites[1].gpus = 4
	step = GoalSteps.next(snap)
	assert_eq(step.title, "Sign %d paying companies" % Funding.A_CLIENTS)
	assert_eq(step.app, &"clients")
	st.clients = Funding.A_CLIENTS
	step = GoalSteps.next(snap)
	assert_eq(step.title, "Close Series A")
	assert_string_contains(step.body, "MRR")
	st.offer = {"round": &"series_a"}
	assert_eq(GoalSteps.next(snap).body, "Read the offer and sign it.")
	st.series_a_done = true
	step = GoalSteps.next(snap)
	assert_eq(step.title, "Release a v2 model")
	st.top_major = 2
	step = GoalSteps.next(snap)
	assert_true(step.done)
	assert_eq(step.step, step.total)


## Nach v2 führen die Ziele weiter ins Rechenzentrum; ohne Rechenzentrum im Spiel bleibt es bei v2 (oben).
func test_ziele_fuehren_ins_rechenzentrum() -> void:
	var st := {"released": true, "users": Funding.MIN_USERS, "mrr": Funding.MIN_MRR, "team": Funding.MIN_TEAM,
		"seed_done": true, "site_tier": 2, "top_major": 2, "clients": Funding.A_CLIENTS, "series_a_done": true}
	var cooling := {"id": &"liquid_cooling", "state": &"available"}
	var dc := {"id": &"datacenter", "tier": 3, "rented": false, "building": false, "progress": 0.0}
	var snap := {"stats": st, "servers": [{"gpus": [{}]}], "training": {}, "tech": {"nodes": [cooling]}, "orders": [],
		"turnkey": {"spots": []}, "sites": [{"id": &"hall", "tier": 2, "rented": true, "gpus": 4}, dc]}
	assert_eq(GoalSteps.next(snap).id, &"cooling_tech")
	cooling.state = &"done"
	assert_eq(GoalSteps.next(snap).title, "Build a data center")
	dc.building = true
	dc.progress = 0.4
	var step := GoalSteps.next(snap)
	assert_true(step.wait, "während der Bauzeit hilft nur Warten")
	assert_almost_eq(float(step.progress), 0.4, 0.001)
	dc.building = false
	dc.rented = true
	assert_eq(GoalSteps.next(snap).app, &"shop")
	snap.orders = [{"site": &"datacenter", "status": OrderBook.UNTERWEGS}]
	assert_eq(GoalSteps.next(snap).id, &"row_wait")
	snap.orders = []
	snap.turnkey.spots = [{"site": &"datacenter", "state": TurnkeyFloor.CRATE}]
	step = GoalSteps.next(snap)
	assert_eq(step.place, &"datacenter")
	assert_eq(GoalGuide.plan(step, {}).target, GoalGuide.DATACENTER)
	snap.turnkey.spots[0].state = TurnkeyFloor.ON
	assert_eq(GoalSteps.next(snap).id, &"v4")
	st.top_major = 4
	assert_true(GoalSteps.next(snap).done)


func test_laufende_ereignisse_und_regulierung() -> void:
	var c := Fixture.config()
	c.events = SimConfig.events()
	c.events_enabled = false
	var s := GameSim.new(c)
	assert_true(AppViews.events(AppSnapshot.build(s)).is_empty())
	s.force_event(&"heat_wave")
	var snap := AppSnapshot.build(s)
	var ev := AppViews.events(snap)
	assert_eq(ev.size(), 1)
	assert_eq(ev[0].title, "Heat wave")
	assert_eq(ev[0].icon, "temperature")
	assert_eq(ev[0].tone, &"warn")
	assert_string_contains(ev[0].left_text, "left")
	assert_eq(AppViews.status(snap).events.size(), 1)


func test_nachbarschaft_in_der_standortkarte() -> void:
	var c := Fixture.config_with_hall()
	c.cash = 50000.0
	var s := GameSim.new(c)
	var g: Dictionary = AppViews.sites(AppSnapshot.build(s)).rows[0]
	assert_eq(g.neighbors, 0)
	assert_eq(g.mood_level, &"ok")
	assert_true(g.can_party)
	assert_true(g.party_affordable)
	assert_string_contains(g.party_text, "1,500")
	assert_eq(g.party_hint, "")
	s.force_footprint(3)
	g = AppViews.sites(AppSnapshot.build(s)).rows[0]
	assert_eq(g.mood_level, &"alert")
	assert_eq(g.mood_text, "Protest outside")
	assert_lt(float(g.acceptance), 0.5)
	assert_true(s.sponsor_party(&"garage").ok)
	g = AppViews.sites(AppSnapshot.build(s)).rows[0]
	assert_false(g.can_party, "Pause nach dem Fest")
	assert_string_contains(g.party_hint, "Next party in")
	assert_false(AppViews.sites(AppSnapshot.build(s)).rows[1].can_party, "nicht gemietet")
	var cats: Array = AppViews.CATEGORIES.keys()
	assert_has(cats, &"gemeinde")


func test_angekommene_lieferungen_je_ort() -> void:
	var snap := {"orders": [
		{"status": OrderBook.ANGEKOMMEN, "kind": &"abholung", "qty": 2, "name": "GPU"},
		{"status": OrderBook.ANGEKOMMEN, "kind": &"paket", "qty": 1, "name": "Fan", "site": &""},
		{"status": OrderBook.ANGEKOMMEN, "kind": &"paket", "qty": 1, "name": "AC", "site": &"hall"},
		{"status": OrderBook.ANGEKOMMEN, "kind": &"paket", "qty": 1, "name": "Fan 2", "site": &""},
		{"status": OrderBook.UNTERWEGS, "kind": &"paket", "qty": 1, "name": "Server"},
		{"status": OrderBook.ERHALTEN, "kind": &"abholung", "qty": 1, "name": "Alt"},
	]}
	var a := GoalSteps.arrived(snap)
	assert_eq(a.size(), 3)
	assert_eq(a[0].site, &"shop")
	assert_true(a[0].pickup)
	assert_eq(int(a[0].count), 2)
	assert_eq(a[1].site, &"garage")
	assert_eq(int(a[1].count), 2)
	assert_eq(a[2].site, &"hall")
	assert_true(GoalSteps.arrived({}).is_empty())


func test_clients_ansicht() -> void:
	var snap := {"stats": {"quality": 60.0, "time_h": 10.0, "ce": 40.0, "client_ce": 12.0, "client_mrr": 5000.0},
		"alloc": {&"inference": 0.5},
		"clients": {"enabled": true,
			"leads": [{"id": 3, "company": "Quantum Socks", "ce": 12.0, "price": 5000.0, "sla": 0.99, "min_q": 70.0, "expires": 20.0}],
			"contracts": [{"company": "Agile Accountants", "ce": 12.0, "price": 5000.0, "sla": 0.98, "strikes": 1,
				"uptime": 0.9, "service": 0.5}]}}
	var v := AppViews.clients(snap)
	assert_false(v.leads[0].fits, "Modell zu schwach")
	assert_eq(v.leads[0].sla_text, "99% uptime")
	assert_eq(v.contracts[0].level, AppViews.ALERT)
	assert_false(v.tight, "12 von 20 CE Inferenz")
	assert_eq(v.count_text, "1 / %d" % Funding.A_CLIENTS)
	snap.clients.enabled = false
	snap.clients.leads = []
	assert_string_contains(AppViews.clients(snap).hint, "seed")


func test_series_a_in_der_bank() -> void:
	var st := {"seed_done": true, "round": &"series_a", "offer": {"round": &"series_a", "investor": "B", "fund": "H",
		"amount": Funding.A_AMOUNT, "equity": 0.2, "conditions": []}}
	var sd := AppViews.seed_round({"stats": st, "criteria": Funding.criteria_a({"clients": 3})})
	assert_eq(sd.title, "Road to Series A")
	assert_eq(sd.offer.title, "Series A offer")
	assert_eq(sd.total, 4)
	assert_eq(sd.label, "Series A")
