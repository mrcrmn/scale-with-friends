extends GutTest
## Konkurrenten: Ankündigung, Lieferung, Marktschock, Preiskampf, Sicherheits-Lab,
## Milliardärs-Lab, Vergleichswerte, Speichern.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")


static func hype(extra := {}) -> Dictionary:
	var d := {"id": &"closedai", "display_name": "ClosedAI", "strategy": &"hype", "model_name": "Omen",
		"start_version": 4, "start_quality": 92.0, "sub_price": 20.0, "api_price": 5.0, "min_sub_price": 8.0,
		"price_cut": 0.25, "brand": 1.0, "first_h": 10.0, "release_every_h": 40.0, "release_jitter_h": 0.0,
		"gain_min": 3.0, "gain_max": 3.0, "announce_every_h": 20.0, "promise": 15.0, "drama_chance": 0.0,
		"drama_delay_h": 24.0}
	d.merge(extra, true)
	return d


static func cheap(extra := {}) -> Dictionary:
	var d := {"id": &"cheapseek", "display_name": "CheapSeek", "strategy": &"cheap", "model_name": "Thrift",
		"start_version": 2, "start_quality": 70.0, "sub_price": 3.0, "api_price": 0.4, "min_sub_price": 0.99,
		"price_cut": 0.35, "brand": 0.2, "brand_gain": 0.15, "first_h": 100.0, "release_every_h": 140.0,
		"release_jitter_h": 0.0, "gain_min": 4.0, "gain_max": 4.0, "catch_up_min": -2.0, "catch_up_max": -2.0}
	d.merge(extra, true)
	return d


static func safety(extra := {}) -> Dictionary:
	var d := {"id": &"misanthropic", "display_name": "Misanthropic", "strategy": &"safety", "model_name": "Ode",
		"start_version": 3, "start_quality": 90.0, "sub_price": 20.0, "api_price": 6.0, "min_sub_price": 10.0,
		"price_cut": 0.15, "brand": 0.6, "brand_gain": 0.05, "gpu_buyout": 0.3, "first_h": 20.0,
		"release_every_h": 40.0, "release_jitter_h": 0.0, "gain_min": 5.0, "gain_max": 5.0,
		"announce_every_h": 10.0, "drama_chance": 0.0, "drama_delay_h": 30.0}
	d.merge(extra, true)
	return d


static func edgy(extra := {}) -> Dictionary:
	var d := {"id": &"grokk", "display_name": "Grokk Industries", "strategy": &"edgy", "model_name": "Grokk",
		"start_version": 2, "start_quality": 84.0, "sub_price": 16.0, "api_price": 3.0, "min_sub_price": 8.0,
		"price_cut": 0.2, "brand": 0.5, "brand_loss": 0.25, "gpu_buyout": 1.0, "first_h": 10.0,
		"release_every_h": 50.0, "release_jitter_h": 0.0, "gain_min": 6.0, "gain_max": 6.0,
		"announce_every_h": 5.0, "promise": 25.0, "drama_chance": 0.0}
	d.merge(extra, true)
	return d


func _run(rm: RivalMarket, from_h: float, to_h: float) -> Array:
	var out: Array = []
	var t := from_h
	while t < to_h:
		t += 0.5
		out.append_array(rm.step(t))
	return out


func test_ohne_konkurrenz_gelten_die_festen_bezugswerte() -> void:
	var rm := RivalMarket.new([], 1)
	assert_eq(rm.ref_quality(), InferenceMarket.REF_QUALITY)
	assert_eq(rm.ref_sub_price(), InferenceMarket.REF_SUB_PRICE)
	assert_eq(rm.ref_api_price(), InferenceMarket.REF_API_PRICE)
	assert_eq(rm.step(500.0).size(), 0)


func test_zu_beginn_gleichen_die_bezugswerte_den_konstanten() -> void:
	var rm := RivalMarket.new([hype(), cheap()], 3)
	assert_almost_eq(rm.ref_quality(), InferenceMarket.REF_QUALITY, 0.001)
	assert_almost_eq(rm.ref_sub_price(), InferenceMarket.REF_SUB_PRICE, 0.001)
	assert_almost_eq(rm.ref_api_price(), InferenceMarket.REF_API_PRICE, 0.001)


func test_hype_kuendigt_an_und_liefert_weniger_als_versprochen() -> void:
	var rm := RivalMarket.new([hype()], 1)
	var evs := _run(rm, 0.0, 10.0)
	assert_eq(Fixture.types(evs), [&"rival_announced"])
	assert_eq(String(evs[0].model), "Omen 5")
	assert_almost_eq(float(evs[0].promised), 107.0, 0.001)
	assert_ne(rm.public({}).rivals[0].announced, "")
	evs = _run(rm, 10.0, 30.0)
	assert_eq(Fixture.types(evs), [&"rival_hype"], "Zwischen Ankündigung und Lieferung nur Hype")
	evs = _run(rm, 30.0, 50.0)
	assert_true(Fixture.types(evs).has(&"rival_released"))
	var rel: Dictionary = evs[Fixture.types(evs).find(&"rival_released")]
	assert_almost_eq(float(rel.quality), 95.0, 0.001)
	assert_lt(float(rel.quality), float(rel.promised))
	assert_false(bool(rel.shock))
	assert_eq(int(rm.find(&"closedai").version), 5)
	assert_gt(rm.ref_quality(), InferenceMarket.REF_QUALITY, "Neue Spitze verschiebt die Bezugsqualität")


func test_vorstandsdrama_verschiebt_die_lieferung() -> void:
	var rm := RivalMarket.new([hype({"drama_chance": 1.0})], 1)
	_run(rm, 0.0, 10.0)
	var due := float(rm.find(&"closedai").deliver_h)
	var evs := _run(rm, 10.0, 30.0)
	assert_eq(Fixture.types(evs), [&"rival_drama"])
	assert_almost_eq(float(rm.find(&"closedai").deliver_h), due + 24.0, 0.001)
	evs = _run(rm, 30.0, 50.0)
	assert_eq(Fixture.types(evs), [&"rival_hype"], "Höchstens ein Drama je Ankündigung")


func test_billiganbieter_loest_marktschock_und_preiskampf_aus() -> void:
	var rm := RivalMarket.new([hype({"first_h": 1000.0}), cheap()], 1)
	var sub_before := rm.ref_sub_price()
	var evs := _run(rm, 0.0, 100.0)
	assert_eq(Fixture.types(evs), [&"rival_released"])
	assert_true(bool(evs[0].shock))
	assert_almost_eq(float(evs[0].quality), 90.0, 0.001, "Holt bis knapp an die Spitze auf")
	var cs := rm.find(&"cheapseek")
	assert_almost_eq(float(cs.sub), 1.95, 0.001)
	assert_almost_eq(float(cs.brand), 0.35, 0.001)
	evs = _run(rm, 100.0, 100.0 + RivalMarket.REACT_H)
	assert_eq(Fixture.types(evs), [&"rival_price_cut"], "Der Platzhirsch zieht nach")
	assert_almost_eq(float(rm.find(&"closedai").sub), 15.0, 0.001)
	assert_lt(rm.ref_sub_price(), sub_before, "Preiskampf senkt den Marktpreis")


func test_sicherheits_lab_verweigert_und_liefert_ohne_ankuendigung() -> void:
	var rm := RivalMarket.new([safety()], 1)
	var evs := _run(rm, 0.0, 20.0)
	assert_eq(Fixture.types(evs), [&"rival_refusal", &"rival_refusal", &"rival_released"],
		"Verweigerungen nach 5 und 15 h, Release nach 20 h ohne Ankündigung")
	var rel: Dictionary = evs[2]
	assert_eq(String(rel.model), "Ode 4")
	assert_almost_eq(float(rel.quality), 95.0, 0.001)
	assert_eq(int(rel.pages), int(RivalMarket.CARD_PAGES))
	assert_almost_eq(float(rel.gpu_buyout), 0.3, 0.001)
	assert_eq(rm.public({}).rivals[0].announced, "", "Ein Sicherheits-Lab kündigt nichts an")
	evs = _run(rm, 20.0, 60.0)
	var second := evs.filter(func(e: Dictionary) -> bool: return e.type == &"rival_released")
	assert_eq(second.size(), 1)
	assert_gt(int(second[0].pages), int(rel.pages), "Jede System Card wird länger")


func test_sicherheits_lab_pausiert_hoechstens_einmal_je_release() -> void:
	var rm := RivalMarket.new([safety({"drama_chance": 1.0, "announce_every_h": 1000.0})], 1)
	var evs := _run(rm, 0.0, 20.0)
	assert_eq(Fixture.types(evs), [&"rival_safety_pause"])
	assert_almost_eq(float(evs[0].delay_h), 30.0, 0.001)
	assert_eq(int(rm.find(&"misanthropic").version), 3)
	evs = _run(rm, 20.0, 50.0)
	assert_eq(Fixture.types(evs), [&"rival_released"], "Nach der Pause wird geliefert")


func test_milliardaers_lab_postet_liefert_irgendwann_und_sorgt_fuer_skandale() -> void:
	var rm := RivalMarket.new([edgy(), safety({"first_h": 1000.0, "announce_every_h": 1000.0})], 2)
	var evs := _run(rm, 0.0, 10.0)
	assert_eq(Fixture.types(evs), [&"rival_post"])
	assert_true(bool(evs[0].fresh), "Die erste Kurznachricht ist die Ankündigung")
	assert_eq(String(evs[0].model), "Grokk 3")
	assert_almost_eq(float(evs[0].promised), 109.0, 0.001)
	var due := float(rm.find(&"grokk").deliver_h)
	assert_between(due, 10.0 + 50.0 * RivalMarket.EDGY_DUE_MIN, 10.0 + 50.0 * RivalMarket.EDGY_DUE_MAX)
	assert_eq(rm.public({}).rivals[0].announced, "Grokk 3")
	# Skandal beim nächsten Post: Bekanntheit sinkt, das Sicherheits-Lab profitiert
	rm.find(&"grokk").drama_chance = 1.0
	evs = _run(rm, 10.0, 15.0)
	assert_eq(Fixture.types(evs), [&"rival_scandal"])
	assert_almost_eq(float(rm.find(&"grokk").brand), 0.375, 0.001)
	assert_almost_eq(float(rm.find(&"misanthropic").brand), 0.65, 0.001)
	rm.find(&"grokk").drama_chance = 0.0
	evs = _run(rm, 15.0, due)
	var rel := evs.filter(func(e: Dictionary) -> bool: return e.type == &"rival_released")
	assert_eq(rel.size(), 1)
	assert_almost_eq(float(rel[0].quality), 90.0, 0.001, "Liefert weniger als versprochen")
	assert_almost_eq(float(rel[0].gpu_buyout), 1.0, 0.001)
	assert_almost_eq(float(rm.find(&"grokk").brand), 0.4375, 0.001, "Bekanntheit erholt sich zur Hälfte")
	assert_eq(rm.public({}).rivals[0].announced, "")


func test_alle_neuen_meldungen_haben_texte() -> void:
	var rm := RivalMarket.new([edgy({"drama_chance": 0.5}), safety({"drama_chance": 0.5})], 4)
	var feed := PhoneFeed.new()
	var seen := {}
	for e: Dictionary in _run(rm, 0.0, 400.0):
		seen[e.type] = true
		var n := feed.from_event(e)
		assert_false(n.is_empty(), String(e.type))
		assert_ne(String(n.get("title", "")), "", String(e.type))
		assert_false(String(n.get("title", "")).contains("%"), "Platzhalter ersetzt: %s" % n.get("title", ""))
		assert_false(String(n.get("body", "")).contains("%s"), "Platzhalter ersetzt: %s" % n.get("body", ""))
	for t: StringName in [&"rival_refusal", &"rival_safety_pause", &"rival_released", &"rival_post", &"rival_scandal"]:
		assert_true(seen.has(t), String(t))


func test_preise_fallen_nicht_unter_die_untergrenze() -> void:
	var rm := RivalMarket.new([cheap({"release_every_h": 10.0, "first_h": 1.0})], 1)
	_run(rm, 0.0, 200.0)
	assert_almost_eq(float(rm.find(&"cheapseek").sub), 0.99, 0.001)


func test_marktanteile_ergeben_zusammen_eins() -> void:
	var rm := RivalMarket.new([hype(), cheap()], 1)
	var p := rm.public({"released": true, "quality": 55.0, "sub": 10.0, "api": 2.0, "users": 2000.0})
	var sum := float(p.share)
	for r: Dictionary in p.rivals:
		sum += float(r.share)
	assert_almost_eq(sum, 1.0, 0.0001)
	assert_gt(float(p.share), 0.0)
	assert_lt(float(p.share), float(p.rivals[0].share), "Das Garagen-Lab startet klein")
	var none := rm.public({"released": false})
	assert_eq(float(none.share), 0.0)


func test_speichern_und_laden() -> void:
	var a := RivalMarket.new([hype(), cheap()], 5)
	_run(a, 0.0, 120.0)
	var b := RivalMarket.new([hype(), cheap()], 5)
	b.load_dict(JSON.parse_string(JSON.stringify(a.to_dict())))
	for id: StringName in [&"closedai", &"cheapseek"]:
		for k: String in RivalMarket.SAVED:
			assert_almost_eq(float(b.find(id)[k]), float(a.find(id)[k]), 0.0001, "%s.%s" % [id, k])
	assert_eq(Fixture.types(_run(a, 120.0, 300.0)), Fixture.types(_run(b, 120.0, 300.0)), "Gleicher Verlauf nach dem Laden")


# --- Einbindung in die Simulation -------------------------------------------------------

func _sim(rivals: Array) -> GameSim:
	var c := Fixture.config()
	c.rivals = rivals
	return GameSim.new(c)


func test_simulation_meldet_konkurrenz_ereignisse_und_kauft_gpus_auf() -> void:
	var sim := _sim([hype({"first_h": 0.5, "release_every_h": 2.0})])
	sim.step(3.0)
	var evs := Fixture.types(sim.take_events())
	assert_true(evs.has(&"rival_announced"))
	assert_true(evs.has(&"rival_released"))
	assert_true(evs.has(&"rival_gpu_buyout"))
	assert_eq(int(sim.shop.offers[0].stock), 1, "Von 3 GPUs bleibt eine übrig")
	assert_eq(int(sim.shop.offers[1].stock), 2, "Server bleiben unangetastet")
	assert_almost_eq(sim.market.ref_quality, sim.rivals.ref_quality(), 0.0001)
	assert_gt(sim.market.ref_quality, InferenceMarket.REF_QUALITY)


func test_marktschock_kostet_nutzer() -> void:
	var sim := _sim([hype({"first_h": 1000.0}), cheap({"first_h": 2.0})])
	sim.market.released = true
	sim.market.users = 1000.0
	sim.market.devs = 100.0
	sim.step(2.5)
	assert_true(Fixture.types(sim.take_events()).has(&"rival_released"))
	assert_lt(sim.market.users, 1000.0 * (1.0 - InferenceMarket.SHOCK_USERS) + 50.0)
	assert_lt(sim.market.devs, 100.0 * (1.0 - InferenceMarket.SHOCK_DEVS) + 5.0)


func test_milliardaers_release_kauft_alle_gpus_auf() -> void:
	var sim := _sim([edgy({"first_h": 0.5, "release_every_h": 2.0})])
	sim.step(5.0)
	var evs := sim.take_events()
	var buy := evs.filter(func(e: Dictionary) -> bool: return e.type == &"rival_gpu_buyout")
	assert_eq(buy.size(), 1)
	assert_true(bool(buy[0].all))
	assert_eq(int(sim.shop.offers[0].stock), 0, "Alle GPUs weg")
	assert_eq(int(sim.shop.offers[1].stock), 2, "Server bleiben unangetastet")


func test_simulation_speichert_die_konkurrenz() -> void:
	var a := _sim([hype(), cheap()])
	a.step(60.0)
	var b := _sim([hype(), cheap()])
	b.load_dict(JSON.parse_string(JSON.stringify(a.to_dict())))
	assert_eq(int(b.rivals.find(&"closedai").version), int(a.rivals.find(&"closedai").version))
	assert_almost_eq(b.market.ref_quality, a.market.ref_quality, 0.0001)


func test_echte_daten_laden() -> void:
	var rivals := SimConfig.rivals()
	assert_eq(rivals.size(), 4)
	var ids := rivals.map(func(r: Dictionary) -> StringName: return r.id)
	for id: StringName in [&"closedai", &"cheapseek", &"misanthropic", &"grokk"]:
		assert_true(ids.has(id), String(id))
	for r: Dictionary in rivals:
		assert_ne(String(r.display_name), "")
		assert_ne(String(r.model_name), "")
