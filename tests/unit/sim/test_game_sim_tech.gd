extends GutTest
## Tests für Forschung und Modellversionen in der GameSim.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")


func _sim() -> GameSim:
	var s := GameSim.new(Fixture.config())
	s.add_server(1, &"server_racklord_2u", 0)
	s.add_gpu(2, 1, &"gpu_verdia", 80.0)
	s.set_door(true)
	return s


## Trainiert die nächste Version von model_id bis 100 % und veröffentlicht sie.
func _ship(s: GameSim, model_id: StringName) -> void:
	s.set_allocation(0.0, 1.0, 0.0)
	assert_true(s.start_training(model_id).ok)
	var guard := 0
	while s.training != null and s.training.fraction() < 1.0 and guard < 400:
		s.step(1.0)
		guard += 1
	assert_true(s.release_model().ok)


func test_forschung_fliesst_ins_ziel() -> void:
	var s := _sim()
	s.set_allocation(0.0, 0.0, 1.0)
	s.step(1.0)
	var banked := s.staff.research_points
	assert_gt(banked, 0.0, "ohne Ziel sammeln sich Punkte")
	assert_true(s.set_research(&"fast_network").ok)
	assert_false(s.set_research(&"mixture_of_experts").ok, "Stufe 2 ist noch gesperrt")
	assert_false(s.set_research(&"quatsch").ok)
	var guard := 0
	while not s.tech.is_done(&"fast_network") and guard < 500:
		s.step(1.0)
		guard += 1
	assert_true(s.tech.is_done(&"fast_network"))
	var types := s.take_events().map(func(e: Dictionary) -> StringName: return e.type)
	assert_has(types, &"research_done")
	assert_almost_eq(s.modifier(&"ce"), 0.05, 0.0001)


func test_effekt_erhoeht_rechenleistung() -> void:
	var a := _sim()
	var b := _sim()
	b.tech.done[&"fast_network"] = true
	b._apply_tech()
	a.step(0.1)
	b.step(0.1)
	assert_almost_eq(b.ce_total, a.ce_total * 1.05, a.ce_total * 0.001)


func test_v1_erst_nach_v0() -> void:
	var s := _sim()
	var v1 := s.version_spec(&"v1_base")
	assert_false(v1.available)
	assert_eq(v1.lock, &"previous")
	assert_false(s.start_training(&"v1_base").ok)
	_ship(s, &"v0_mini")
	assert_true(s.version_spec(&"v1_base").available)


func test_minor_version_nach_release() -> void:
	var s := _sim()
	_ship(s, &"v0_mini")
	var spec := s.version_spec(&"v0_mini")
	assert_eq(spec.minor, 1)
	assert_eq(spec.label, "v0.1")
	assert_eq(spec.name, "v0.1 Mini")
	assert_almost_eq(float(spec.budget_ce_h), 340.0 * GameSim.MINOR_BUDGET, 0.01)
	assert_gt(float(spec.target_quality), 55.0)
	assert_gt(float(spec.base_quality), 0.0)
	assert_true(s.start_training(&"v0_mini").ok)
	assert_eq(s.training.display_name, "v0.1 Mini")
	assert_almost_eq(s.training.checkpoint_quality(0), float(spec.base_quality), 5.0,
		"ein Minor startet nah am Vorgänger, nicht bei null")


func test_v2_braucht_forschung_und_halle() -> void:
	var s := _sim()
	_ship(s, &"v0_mini")
	s.lineup[1] = {"minor": 0, "quality": 70.0}
	var v2 := s.version_spec(&"v2_pro")
	assert_eq(v2.lock, &"research")
	assert_has(v2.missing, "Mixture of Experts")
	for id: StringName in [&"bigger_attention", &"mixture_of_experts", &"scrape_everything", &"synthetic_data"]:
		s.tech.done[id] = true
	s._apply_tech()
	assert_eq(s.version_spec(&"v2_pro").lock, &"site")
	s.site_tier = 2
	assert_true(s.version_spec(&"v2_pro").available)


func test_forschung_senkt_trainingskosten() -> void:
	var s := _sim()
	var before := float(s.version_spec(&"v0_mini").budget_ce_h)
	s.tech.done[&"scrape_everything"] = true
	s._apply_tech()
	assert_almost_eq(float(s.version_spec(&"v0_mini").budget_ce_h), before * 0.9, 0.01)


func test_versionen_und_forschung_speichern() -> void:
	var s := _sim()
	_ship(s, &"v0_mini")
	s.tech.done[&"quantization"] = true
	s._apply_tech()
	s.set_research(&"fast_network")
	var json: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict()))
	var t := GameSim.new(Fixture.config())
	t.load_dict(json)
	assert_eq(t.version_spec(&"v0_mini").label, "v0.1")
	assert_true(t.tech.is_done(&"quantization"))
	assert_eq(t.tech.active, &"fast_network")
	assert_almost_eq(t.market.efficiency, s.market.efficiency, 0.0001)
