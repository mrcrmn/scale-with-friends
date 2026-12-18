extends GutTest
## Ereignislogik ohne Szene: Auslosung, Bedingungen, Abklingzeit, Wirkungen, Speichern.


func _defs() -> Array:
	return [
		{"id": &"heat", "name": "Heat", "weight": 1.0, "duration_min_h": 10.0, "duration_max_h": 10.0,
			"cooldown_h": 50.0, "requires": [], "effects": {&"power_price": 1.5, &"outside_temp": 8.0}},
		{"id": &"viral", "name": "Viral", "weight": 1.0, "duration_min_h": 5.0, "duration_max_h": 5.0,
			"cooldown_h": 50.0, "requires": [&"released"], "effects": {&"demand": 3.0}},
		{"id": &"boom", "name": "Boom", "weight": 1.0, "duration_min_h": 0.0, "duration_max_h": 0.0,
			"cooldown_h": 50.0, "once": true, "requires": [], "effects": {&"blackout": 1.0}},
	]


func _types(evs: Array) -> Array:
	return evs.map(func(e: Dictionary) -> StringName: return e.type)


func test_vor_der_seed_runde_passiert_nichts() -> void:
	var w := WorldEvents.new(_defs(), 3)
	for h in range(0, 300, 2):
		assert_eq(w.step(float(h), {}).size(), 0)
	assert_gt(w.next_h, 300.0, "Auslosung wandert mit")


func test_nach_der_seed_runde_kommt_etwas() -> void:
	var w := WorldEvents.new(_defs(), 3)
	var started := 0
	for h in range(0, 400, 1):
		for e: Dictionary in w.step(float(h), {&"seed": true}):
			if e.type == &"event_started":
				started += 1
				assert_gte(float(h), WorldEvents.GRACE_H, "Schonzeit")
	assert_gt(started, 2)


func test_bedingungen_und_abklingzeit() -> void:
	var w := WorldEvents.new(_defs(), 1)
	assert_false(w.eligible(&"viral", 0.0, {}), "braucht released")
	assert_true(w.eligible(&"viral", 0.0, {&"released": true}))
	w.start(&"heat", 100.0)
	assert_false(w.eligible(&"heat", 101.0, {}), "läuft schon")
	w.stop(&"heat")
	assert_false(w.eligible(&"heat", 120.0, {}), "Abklingzeit")
	assert_true(w.eligible(&"heat", 151.0, {}))
	w.start(&"boom", 0.0)
	assert_false(w.is_active(&"boom"), "sofortige Ereignisse laufen nicht weiter")
	assert_false(w.eligible(&"boom", 1000.0, {}), "nur einmal")


func test_wirkungen_und_ende() -> void:
	var w := WorldEvents.new(_defs(), 1)
	assert_eq(w.factor(&"power_price"), 1.0)
	assert_false(w.has(&"power_price"))
	var e := w.start(&"heat", 10.0)
	assert_eq(e.type, &"event_started")
	assert_almost_eq(float(e.duration_h), 10.0, 0.001)
	w.start(&"viral", 10.0)
	assert_almost_eq(w.factor(&"power_price"), 1.5, 0.001)
	assert_almost_eq(w.factor(&"demand"), 3.0, 0.001)
	assert_almost_eq(w.offset(&"outside_temp"), 8.0, 0.001)
	assert_true(w.has(&"outside_temp"))
	assert_eq(w.active_public().size(), 2)
	var evs := w.step(16.0, {})
	assert_eq(_types(evs), [&"event_ended"], "viral endet zuerst")
	assert_almost_eq(w.factor(&"demand"), 1.0, 0.001)
	evs = w.step(21.0, {})
	assert_eq(evs[0].id, &"heat")
	assert_eq(w.active.size(), 0)


func test_ausgeschaltet_kommt_nichts_aber_force_geht() -> void:
	var w := WorldEvents.new(_defs(), 2)
	w.enabled = false
	for h in range(0, 400, 4):
		assert_eq(w.step(float(h), {&"seed": true}).size(), 0)
	assert_eq(w.start(&"heat", 400.0).type, &"event_started")


func test_speichern_und_laden() -> void:
	var w := WorldEvents.new(_defs(), 5)
	w.start(&"heat", 80.0)
	w.next_h = 123.0
	var d := JSON.parse_string(JSON.stringify(w.to_dict())) as Dictionary
	var v := WorldEvents.new(_defs(), 9)
	v.load_dict(d)
	assert_true(v.is_active(&"heat"))
	assert_almost_eq(v.next_h, 123.0, 0.001)
	assert_true(v.last.has(&"heat"))
	assert_eq(v.rng.state, w.rng.state)


func test_echte_daten_laden() -> void:
	var evs := SimConfig.events()
	assert_eq(evs.size(), SimConfig.EVENTS.size())
	var ids := evs.map(func(e: Dictionary) -> StringName: return e.id)
	for id in [&"heat_wave", &"blackout", &"gpu_shortage", &"viral_moment", &"regulation",
			&"press_outage", &"investor_visit", &"conference", &"poaching"]:
		assert_has(ids, id)
	for e: Dictionary in evs:
		assert_ne(String(e.name), "", "Name für %s" % e.id)
		assert_ne(String(e.desc), "", "Text für %s" % e.id)
