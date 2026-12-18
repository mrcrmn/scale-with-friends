extends GutTest
## Tests für den Tech Tree: Voraussetzungen, Fortschritt, Effekte, Speichern.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")


func _tree() -> TechTree:
	return TechTree.new(Fixture.config().tech)


func test_stufe_zwei_braucht_stufe_eins() -> void:
	var t := _tree()
	assert_eq(t.prerequisite(&"mixture_of_experts"), &"bigger_attention")
	assert_eq(t.state(&"bigger_attention"), &"available")
	assert_eq(t.state(&"mixture_of_experts"), &"locked")
	assert_false(t.set_active(&"mixture_of_experts"))
	assert_false(t.set_active(&"gibt_es_nicht"))
	assert_true(t.set_active(&"bigger_attention"))
	assert_eq(t.state(&"bigger_attention"), &"active")
	assert_eq(t.active_branch(), &"architecture")


func test_punkte_fliessen_und_rest_bleibt() -> void:
	var t := _tree()
	t.set_active(&"bigger_attention")
	var r := t.invest(40.0)
	assert_eq(r.left, 0.0)
	assert_eq(r.done, &"")
	assert_almost_eq(t.fraction(&"bigger_attention"), 40.0 / 60.0, 0.001)
	r = t.invest(30.0)
	assert_almost_eq(float(r.left), 10.0, 0.001, "Überschuss bleibt für das nächste Thema")
	assert_eq(r.done, &"bigger_attention")
	assert_true(t.is_done(&"bigger_attention"))
	assert_eq(t.active, &"", "nach dem Abschluss ist kein Thema mehr aktiv")
	assert_eq(t.state(&"mixture_of_experts"), &"available")


func test_ohne_ziel_wird_nichts_verbraucht() -> void:
	var t := _tree()
	var r := t.invest(25.0)
	assert_almost_eq(float(r.left), 25.0, 0.001)


func test_effekte_addieren_sich() -> void:
	var t := _tree()
	for id: StringName in [&"bigger_attention", &"mixture_of_experts", &"scrape_everything"]:
		t.set_active(id)
		t.invest(1000.0)
	assert_almost_eq(t.modifier(&"quality"), 7.0, 0.001)
	assert_almost_eq(t.modifier(&"budget"), -0.2, 0.001)
	assert_eq(t.modifier(&"tokens"), 0.0)


func test_speichern_und_laden() -> void:
	var t := _tree()
	t.set_active(&"bigger_attention")
	t.invest(1000.0)
	t.set_active(&"quantization")
	t.invest(20.0)
	var json: Dictionary = JSON.parse_string(JSON.stringify(t.to_dict()))
	var u := _tree()
	u.load_dict(json)
	assert_true(u.is_done(&"bigger_attention"))
	assert_eq(u.active, &"quantization")
	assert_almost_eq(u.fraction(&"quantization"), 20.0 / 60.0, 0.001)
