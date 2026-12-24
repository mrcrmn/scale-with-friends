extends GutTest
## Gefühle für die adaptiven Trigger: gültige Werte für jede Einstellung, und die Kurve zeigt, was man spürt.


func _ids() -> Array:
	return TriggerModes.LIST.map(func(m: Array) -> StringName: return m[0])


func test_sieben_modi_mit_text() -> void:
	assert_eq(_ids(), [&"off", &"resist", &"weapon", &"slope", &"vibrate", &"zones", &"throttle"])
	for m in TriggerModes.LIST:
		assert_ne(m[2], "", m[1])
		assert_ne(m[3], "", m[1])


func test_jede_einstellung_ist_gueltig() -> void:
	for id: StringName in _ids():
		for s in 11:
			for p in 9:
				var e := TriggerModes.effect(id, s / 10.0, p / 10.0)
				for v: float in e.values:
					assert_between(v, 0.0, 1.0, "%s %d %d" % [id, s, p])
				if e.kind in [TriggerModes.Kind.WEAPON, TriggerModes.Kind.SLOPE]:
					assert_gt(e.values[1], e.values[0], "Ende hinter dem Anfang")
				if e.kind == TriggerModes.Kind.ZONES:
					assert_eq(e.values.size(), TriggerModes.COUNT)


func test_ohne_staerke_ist_er_aus() -> void:
	for id: StringName in _ids():
		assert_eq(TriggerModes.effect(id, 0.0, 0.3).kind, TriggerModes.Kind.OFF, id)


func test_kurven() -> void:
	var f := TriggerModes.force
	assert_eq(f.call(&"resist", 0.7, 0.2, 0.1), 0.0)
	assert_eq(f.call(&"resist", 0.7, 0.2, 0.9), 0.7)
	assert_eq(f.call(&"weapon", 0.7, 0.3, 0.4), 0.7)
	assert_eq(f.call(&"weapon", 0.7, 0.3, 0.8), 0.0, "durchgebrochen")
	assert_gt(f.call(&"slope", 0.7, 0.1, 0.9), f.call(&"slope", 0.7, 0.1, 0.4))
	assert_lt(f.call(&"throttle", 0.7, 0.7, 0.5), 0.2, "vor der Kante leicht")
	assert_eq(f.call(&"throttle", 0.7, 0.7, 0.75), 0.7, "die Kante")
	var notches := range(10).filter(func(i: int) -> bool: return f.call(&"zones", 0.7, 0.0, i / 10.0 + 0.05) > 0.0)
	assert_eq(notches, [1, 4, 7])


func test_ohne_modul_passiert_nichts() -> void:
	assert_false(TriggerFeel.loaded(), "headless wird es nie geladen")
	assert_false(TriggerFeel.put(true, TriggerModes.effect(&"resist", 0.5, 0.2)))
	assert_eq(TriggerFeel.report(true), "")
	TriggerFeel.off()
