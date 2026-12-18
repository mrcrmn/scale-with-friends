extends GutTest
## Tests für das Team.

const FREUND := {"id": &"studienfreund", "name": "Jonas", "role": &"researcher", "skill": 3, "salary": 3600.0, "motivation": 0.9}


func test_einstellen_nur_einmal() -> void:
	var s := Staff.new()
	assert_true(s.hire(FREUND))
	assert_false(s.hire(FREUND))
	assert_eq(s.size(), 1)
	assert_true(s.fire(&"studienfreund"))
	assert_eq(s.size(), 0)


func test_forscher_beschleunigen_training() -> void:
	var s := Staff.new()
	assert_eq(s.training_multiplier(), 1.0)
	s.hire(FREUND)
	assert_almost_eq(s.training_multiplier(), 1.0 + 0.06 * 3 * 0.9, 0.0001)
	assert_gt(s.quality_bonus(), 0.0)


func test_gehalt_pro_stunde() -> void:
	var s := Staff.new()
	s.hire(FREUND)
	assert_almost_eq(s.salary_per_hour(), 5.0, 0.0001)


func test_ohne_gehalt_sinkt_motivation() -> void:
	var s := Staff.new()
	s.hire(FREUND)
	s.step(5.0, false)
	assert_lt(float(s.members[0].motivation), 0.9)
	s.step(100.0, true)
	assert_almost_eq(float(s.members[0].motivation), Staff.CONTENT_MOTIVATION, 0.001)


func test_forschungspunkte() -> void:
	var s := Staff.new()
	assert_almost_eq(s.research_rate(&"", 10.0), 1.0, 0.001, "auch ohne Team bringt Rechenzeit Punkte")


func test_fachgebiet_zaehlt_doppelt() -> void:
	var s := Staff.new()
	s.hire({"id": &"a", "role": &"researcher", "skill": 2, "motivation": 1.0, "specialty": &"data"})
	var normal := s.research_rate(&"architecture", 0.0)
	assert_almost_eq(normal, 1.0, 0.001)
	assert_almost_eq(s.research_rate(&"data", 0.0), normal * Staff.SPECIALTY_FACTOR, 0.001)
	assert_almost_eq(s.research_rate(&"", 0.0), normal, 0.001, "ohne Ziel kein Bonus")
