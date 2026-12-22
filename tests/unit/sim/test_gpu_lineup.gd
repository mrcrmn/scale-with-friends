extends GutTest
## Grafikkarten: Abstufung, Freischaltung und der Weg einer Karte durch Rack, Pool und Spielstand.

const SERVER := &"server_racklord_2u"
## Reihenfolge, in der die Karten im Spiel auftauchen
const STAGES := {
	&"start": [&"gpu_verdia"],
	&"released": [&"gpu_blitzbyte", &"gpu_hodler", &"gpu_verdia_lite", &"gpu_obelisk"],
	&"quantization": [&"gpu_intern"],
	&"fast_network": [&"gpu_ziggurat"],
	&"seed": [&"gpu_verdia_tri"],
	&"hall": [&"gpu_monolith"],
	&"series_a": [&"gpu_leviathan", &"gpu_golden_calf"],
}
const ENTERPRISE: Array[StringName] = [&"gpu_obelisk", &"gpu_intern", &"gpu_monolith", &"gpu_ziggurat", &"gpu_leviathan", &"gpu_golden_calf"]


func _sim() -> GameSim:
	return GameSim.new(SimConfig.from_site(SimConfig.load_site(), 1))


func _offered(sim: GameSim) -> Array:
	return sim.shop_offers().map(func(o: Dictionary) -> StringName: return o.id).filter(
		func(id: StringName) -> bool: return String(id).begins_with("gpu_"))


## Schaltet die Stufen der Reihe nach frei; gibt je Stufe die käuflichen Karten zurück.
func _stages(sim: GameSim) -> Dictionary:
	var out := {}
	for stage: StringName in STAGES:
		match stage:
			&"released": sim.market.released = true
			&"quantization", &"fast_network": sim.tech.done[stage] = true
			&"seed": sim.funding.seed_done = true
			&"hall": _rent_hall(sim)
			&"series_a": sim.funding.series_a_done = true
		out[stage] = _offered(sim)
	return out


func _rent_hall(sim: GameSim) -> void:
	sim.ledger.cash = 1000000.0
	sim.rent_site(&"hall")
	assert_true(sim.sites.is_rented(&"hall"))


func test_karten_kommen_nacheinander_in_den_shop() -> void:
	var seen: Array = []
	var got := _stages(_sim())
	for stage: StringName in STAGES:
		seen.append_array(STAGES[stage])
		assert_eq_deep(_sorted(got[stage]), _sorted(seen))


## Zu keinem Zeitpunkt ist eine Karte in allem mindestens so gut wie eine andere: Leistung, Preis je CE,
## CE je kW und Ausfallrate. Sonst gäbe es keinen Grund, die andere zu kaufen.
func test_keine_karte_schlaegt_eine_andere_in_allem() -> void:
	var sim := _sim()
	_stages(sim)
	var rows := {}
	for id: StringName in _offered(sim):
		var s: Dictionary = sim.hardware[id]
		var price := float(sim.find_offer(id).price)
		rows[id] = [float(s.ce), -price / float(s.ce), float(s.ce) / float(s.max_kw), -float(s.failure_rate)]
	assert_eq(rows.size(), _all().size())
	for a: StringName in rows:
		for b: StringName in rows:
			if a != b:
				var better := range(4).filter(func(i: int) -> bool: return rows[b][i] > rows[a][i])
				assert_gt(better.size(), 0, "%s hat gegenüber %s einen Vorteil" % [b, a])


## Das Goldene Kalb steht erst im Shop, wenn Series A und Halle da sind: In der Garage wirft es die Sicherung.
func test_goldenes_kalb_braucht_die_halle() -> void:
	var sim := _sim()
	sim.funding.seed_done = true
	sim.funding.series_a_done = true
	assert_does_not_have(_offered(sim), &"gpu_golden_calf")
	_rent_hall(sim)
	assert_has(_offered(sim), &"gpu_golden_calf")
	assert_gt(_circuit_kw([&"gpu_golden_calf"], 1, 1), 2.3)
	assert_lt(_circuit_kw([&"gpu_golden_calf"], 4, 1), float(sim.sites.grid_of(&"hall").circuit_kw))


## Der Shop trennt Consumer und Enterprise; die T40 aus den Standortdaten zählt zu den Consumer-Karten.
func test_shop_nennt_den_kaeuferkreis() -> void:
	var sim := _sim()
	_stages(sim)
	var seen := 0
	for c: Dictionary in AppViews.shop(AppSnapshot.build(sim)):
		if not String(c.id).begins_with("gpu_"):
			assert_eq(c.grade, "", c.id)
			continue
		seen += 1
		assert_eq(c.enterprise, ENTERPRISE.has(c.id), c.id)
		assert_eq(c.grade, "Enterprise" if ENTERPRISE.has(c.id) else "Consumer", c.id)
	assert_eq(seen, _all().size())


## Enterprise lohnt sich über Strom und Ausfälle, nicht über den Preis. Nur die ausgemusterte B14 ist
## billig, dafür säuft sie wie eine alte Karte.
func test_enterprise_ist_teuer_sparsam_und_zuverlaessig() -> void:
	var sim := _sim()
	_stages(sim)
	var t40: Dictionary = sim.hardware[&"gpu_verdia"]
	for id: StringName in ENTERPRISE:
		var s: Dictionary = sim.hardware[id]
		var offer := sim.find_offer(id)
		assert_gt(int(offer.stock), 0, "%s ist knapp" % id)
		assert_gte(float(offer.hours), 8.0, "%s braucht lange" % id)
		var per_ce := float(offer.price) / float(s.ce)
		if id == &"gpu_obelisk":
			assert_lt(per_ce, 255.0)
			assert_lt(float(s.ce) / float(s.max_kw), float(t40.ce) / float(t40.max_kw))
			assert_gt(float(s.failure_rate), float(t40.failure_rate))
			continue
		assert_gt(per_ce, 350.0, id)
		assert_gt(float(s.ce) / float(s.max_kw), 30.0, id)
		assert_lt(float(s.failure_rate), float(t40.failure_rate), id)


func test_gebrauchte_sind_billig_und_riskant() -> void:
	var hw := _sim().hardware
	for id: StringName in [&"gpu_blitzbyte", &"gpu_hodler"]:
		assert_lt(ItemDB.get_item(id).price / float(hw[id].ce), 200.0, "billig je CE")
		assert_gt(float(hw[id].failure_rate), float(hw[&"gpu_verdia"].failure_rate) * 4.0, "fällt oft aus")
	# Der Shop nennt die Ausfallrate jeder Karte, sonst sähe man Enterprise den Vorteil nicht an
	assert_has(AppViews.specs(hw[&"gpu_hodler"]), "7 % fail/day")
	assert_has(AppViews.specs(hw[&"gpu_verdia"]), "0.6 % fail/day")
	assert_has(AppViews.specs(hw[&"gpu_ziggurat"]), "0.15 % fail/day")


## Ein Garagenkreis trägt 2,3 kW: vier Schürferkarten sind zu viel, acht schmale in zwei Servern gehen.
func test_stromkreis_der_garage_macht_den_unterschied() -> void:
	var limit := 2.3
	assert_gt(_circuit_kw([&"gpu_hodler"], 4, 1), limit)
	assert_lt(_circuit_kw([&"gpu_hodler"], 3, 1), limit)
	assert_lt(_circuit_kw([&"gpu_verdia"], 4, 1), limit)
	assert_lt(_circuit_kw([&"gpu_verdia_lite"], 8, 2), limit)
	assert_lt(_circuit_kw([&"gpu_verdia_tri"], 2, 1), limit)
	assert_gt(_circuit_kw([&"gpu_verdia_tri"], 3, 1), limit)
	assert_lt(_circuit_kw([&"gpu_intern"], 7, 2), limit)
	assert_lt(_circuit_kw([&"gpu_obelisk"], 2, 1), limit)
	assert_gt(_circuit_kw([&"gpu_obelisk"], 3, 1), limit)


func _circuit_kw(ids: Array, n: int, servers: int) -> float:
	var sim := _sim()
	for s in servers:
		sim.add_server(100 + s, SERVER, 0, &"garage")
	for i in n:
		assert_true(sim.add_gpu(200 + i, 100 + floori(i / 4.0), ids[i % ids.size()], 100.0).ok)
	sim.pool.utilization = 1.0
	return float(sim.pool.demand_by_circuit(&"garage")[0])


## Einbauen, abgleichen, speichern, laden, mit dem Server umziehen: Leistung, Strom und Ausfallrate
## bleiben die der jeweiligen Karte.
func test_jede_karte_behaelt_ihre_werte() -> void:
	for id: StringName in _all():
		var data := ItemDB.get_item(id) as HardwareData
		var sim := _sim()
		var model := RackModel.new()
		model.place(10, SERVER, 1, 2, 1.0, 4)
		assert_true(model.install_gpu(10, 11, 1.0, false, id))
		var text := SaveGame.encode({"version": 1, "rack": model.to_dict()})
		var back := RackModel.new()
		back.from_dict(SaveGame.decode(text).rack)
		RackSimBridge.sync(back, sim)
		var g: Dictionary = sim.pool.gpus[11]
		assert_almost_eq(float(g.ce), data.compute_ce, 0.001, id)
		assert_almost_eq(float(g.max_kw), data.max_kw, 0.001, id)
		assert_almost_eq(float(g.idle_kw), data.idle_kw, 0.001, id)
		assert_almost_eq(float(g.failure_rate), data.base_failure_rate, 0.0001, id)
		assert_lt(data.idle_kw, data.max_kw)


func test_tausch_nimmt_die_schwaechste_oder_ausgefallene() -> void:
	var model := RackModel.new()
	model.place(10, SERVER, 1, 2, 1.0, 4)
	model.install_gpu(10, 1, 1.0, false, &"gpu_verdia")
	model.install_gpu(10, 2, 1.0, false, &"gpu_verdia_lite")
	model.install_gpu(10, 3, 1.0, false, &"gpu_verdia_tri")
	assert_eq(model.swap_candidate(10), 0, "Noch ein Platz frei: nichts tauschen")
	model.install_gpu(10, 4, 1.0, true, &"gpu_verdia")
	assert_eq(model.swap_candidate(10), 4, "Beschädigte T40 leistet weniger als die schmale")
	assert_eq(model.swap_candidate(10, [3]), 3, "Ausgefallene zuerst")
	assert_eq(model.swap_candidate(99), 0)
	assert_true(model.has_gpu(10, 3))
	assert_eq(StringName(model.remove_gpu(10, 3).hw), &"gpu_verdia_tri")
	assert_false(model.has_gpu(10, 3))
	assert_eq_deep(model.remove_gpu(10, 3), {})
	assert_eq(model.free_gpu_slots(10), 1)


func test_getauschte_karte_kommt_als_gegenstand_zurueck() -> void:
	var rack: Rack = autofree(Rack.new())
	rack.model.place(10, SERVER, 1, 2, 1.0, 4)
	rack.model.install_gpu(10, 11, 0.8, false, &"gpu_hodler")
	rack.model.install_gpu(10, 12, 0.1, true, &"gpu_verdia_tri")
	assert_null(rack.pull_gpu(10, 0), "Ohne Tausch passiert nichts")
	var it := rack.pull_gpu(10, 11)
	assert_eq(it.data.id, &"gpu_hodler")
	assert_eq(it.uid, 11)
	assert_almost_eq(it.condition, 0.8, 0.001)
	assert_false(it.extra.has("damaged"))
	assert_true(ItemInstance.from_dict(rack.pull_gpu(10, 12).to_dict()).extra.damaged, "Der Schaden bleibt an der Karte")


func test_minigame_zeigt_die_echte_karte() -> void:
	var overlay := MinigameOverlay.new(MinigameFactory.gpu(1.0, null, 1), MinigameFactory.GPU, "Test")
	overlay.card = ItemDB.get_item(&"gpu_monolith")
	add_child_autofree(overlay)
	assert_not_null(overlay._portrait)
	assert_not_null(overlay._portrait.get_node_or_null("Visual"))


func _all() -> Array:
	var out := []
	for stage: StringName in STAGES:
		out.append_array(STAGES[stage])
	return out


func _sorted(a: Array) -> Array:
	var out := a.map(func(x: Variant) -> String: return String(x))
	out.sort()
	return out
