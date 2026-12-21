extends GutTest
## Grafikkarten: Abstufung, Freischaltung und der Weg einer Karte durch Rack, Pool und Spielstand.

const SERVER := &"server_racklord_2u"
## Reihenfolge, in der die Karten im Spiel auftauchen
const STAGES := {
	&"start": [&"gpu_verdia"],
	&"released": [&"gpu_blitzbyte", &"gpu_hodler", &"gpu_verdia_lite"],
	&"seed": [&"gpu_verdia_tri"],
	&"hall": [&"gpu_monolith"],
	&"series_a": [&"gpu_leviathan"],
}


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
	assert_eq(rows.size(), 7)
	for a: StringName in rows:
		for b: StringName in rows:
			if a != b:
				var better := range(4).filter(func(i: int) -> bool: return rows[b][i] > rows[a][i])
				assert_gt(better.size(), 0, "%s hat gegenüber %s einen Vorteil" % [b, a])


func test_gebrauchte_sind_billig_und_riskant() -> void:
	var hw := _sim().hardware
	for id: StringName in [&"gpu_blitzbyte", &"gpu_hodler"]:
		assert_lt(ItemDB.get_item(id).price / float(hw[id].ce), 200.0, "billig je CE")
		assert_gt(float(hw[id].failure_rate), float(hw[&"gpu_verdia"].failure_rate) * 4.0, "fällt oft aus")
		assert_true(AppViews.specs(hw[id]).size() == 3, "Der Shop nennt die Ausfallrate")
	assert_eq(AppViews.specs(hw[&"gpu_verdia"]).size(), 2)


## Ein Garagenkreis trägt 2,3 kW: vier Schürferkarten sind zu viel, acht schmale in zwei Servern gehen.
func test_stromkreis_der_garage_macht_den_unterschied() -> void:
	var limit := 2.3
	assert_gt(_circuit_kw([&"gpu_hodler"], 4, 1), limit)
	assert_lt(_circuit_kw([&"gpu_hodler"], 3, 1), limit)
	assert_lt(_circuit_kw([&"gpu_verdia"], 4, 1), limit)
	assert_lt(_circuit_kw([&"gpu_verdia_lite"], 8, 2), limit)
	assert_lt(_circuit_kw([&"gpu_verdia_tri"], 2, 1), limit)
	assert_gt(_circuit_kw([&"gpu_verdia_tri"], 3, 1), limit)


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
