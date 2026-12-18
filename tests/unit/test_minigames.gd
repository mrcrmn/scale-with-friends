extends GutTest
## Minigames werden mit simulierten Spielern durchgespielt (bot_input).

const DT := 1.0 / 60.0


func _tool(tier: int, speed: float, tolerance: float) -> ToolData:
	var t := ToolData.new()
	t.tool_kind = &"screwdriver"
	t.tier = tier
	t.speed_factor = speed
	t.tolerance_factor = tolerance
	return t


func _run(logic: MinigameLogic, skill: float, max_time := 120.0) -> MinigameResult:
	var t := 0.0
	while not logic.is_done() and t < max_time:
		logic.step(DT, logic.bot_input(skill))
		t += DT
	return logic.result()


func _server(seed_value: int, tool: ToolData, helpers := 0) -> ServerSlideLogic:
	var l := ServerSlideLogic.new()
	l.weight_kg = 28.0
	l.screw_count = 2
	l.helpers = helpers
	l.setup(seed_value, tool)
	return l


func _gpu(seed_value: int, esd := true) -> GpuInsertLogic:
	var l := GpuInsertLogic.new()
	l.esd_protected = esd
	l.setup(seed_value, null)
	return l


func _avg(scores: Array) -> float:
	var s := 0.0
	for x: float in scores:
		s += x
	return s / scores.size()


# --- Server einschieben ------------------------------------------------------

func test_server_sauber_gespielt_ist_gut() -> void:
	var scores := []
	for seed_value in 8:
		var l := _server(seed_value, ItemDB.get_item(&"akkuschrauber"))
		var r := _run(l, 1.0)
		assert_true(l.is_done(), "Seed %d fertig" % seed_value)
		scores.append(r.score)
	assert_gt(_avg(scores), 80.0, "sauberes Spiel: %s" % str(scores))


func test_server_planlos_gespielt_ist_schlecht() -> void:
	var scores := []
	for seed_value in 8:
		scores.append(_run(_server(seed_value, ItemDB.get_item(&"akkuschrauber")), 0.0).score)
	assert_lt(_avg(scores), 50.0, "planlos: %s" % str(scores))


func test_server_deterministisch() -> void:
	var a := _run(_server(42, ItemDB.get_item(&"akkuschrauber")), 0.6)
	var b := _run(_server(42, ItemDB.get_item(&"akkuschrauber")), 0.6)
	assert_eq(a.score, b.score)
	assert_eq(a.duration, b.duration)


func test_server_verkanten_kostet_punkte() -> void:
	var l := _server(1, ItemDB.get_item(&"akkuschrauber"))
	l.height = 1.5
	l.step(DT, MinigameLogic.input(Vector2.ZERO, 1.0))
	assert_eq(l.jams, 1)
	assert_true(l.notes.has("Jammed"))
	assert_gt(l.blocked, 0.0, "nach dem Verkanten kurz blockiert")


func test_server_ohne_akkuschrauber_nicht_verschraubt() -> void:
	var l := _server(3, null)
	var r := _run(l, 1.0)
	assert_true(l.is_done())
	assert_eq(l.screws_done, 0)
	assert_true(r.notes.has("Not screwed in without a drill"))
	assert_lt(r.score, 65.0)


func test_server_besseres_werkzeug_verzeiht_mehr() -> void:
	var cheap := []
	var pro := []
	for seed_value in 10:
		cheap.append(_run(_server(seed_value, _tool(0, 1.0, 1.0)), 0.5).score)
		pro.append(_run(_server(seed_value, _tool(2, 1.6, 1.8)), 0.5).score)
	assert_gt(_avg(pro), _avg(cheap), "Industrie %s vs. Baumarkt %s" % [str(pro), str(cheap)])


func test_server_zu_zweit_leichter() -> void:
	var solo := []
	var duo := []
	for seed_value in 10:
		solo.append(_run(_server(seed_value, _tool(0, 1.0, 1.0)), 0.4).score)
		duo.append(_run(_server(seed_value, _tool(0, 1.0, 1.0), 1), 0.4).score)
	assert_gt(_avg(duo), _avg(solo))


func test_server_schrauben_timing() -> void:
	var l := _server(5, ItemDB.get_item(&"akkuschrauber"))
	l.phase = ServerSlideLogic.Phase.SCREW
	l.ring = 0.5
	l._ring_dir = 0.0
	l.step(DT, MinigameLogic.input(Vector2.ZERO, 0.0, true))
	assert_eq(l.accuracies.size(), 1)
	assert_almost_eq(l.accuracies[0], 1.0, 0.01)
	# Daneben: Abgerutscht
	l.driving = 0.0
	l.ring = 0.05
	l.step(DT, MinigameLogic.input(Vector2.ZERO, 0.0, true))
	assert_eq(l.slips, 1)


func test_server_vorschaden_deckelt_ergebnis() -> void:
	var l := ServerSlideLogic.new()
	l.setup(7, ItemDB.get_item(&"akkuschrauber"), 0.25)
	var r := _run(l, 1.0)
	assert_lte(r.score, 55.0)


# --- GPU einsetzen ------------------------------------------------------------

func test_gpu_sauber_gespielt_ist_gut() -> void:
	var scores := []
	for seed_value in 8:
		var l := _gpu(seed_value)
		var r := _run(l, 1.0)
		assert_true(l.is_done())
		assert_false(r.damaged)
		scores.append(r.score)
	assert_gt(_avg(scores), 85.0, str(scores))


func test_gpu_planlos_ist_schlechter() -> void:
	var good := []
	var bad := []
	for seed_value in 8:
		good.append(_run(_gpu(seed_value), 1.0).score)
		bad.append(_run(_gpu(seed_value), 0.0).score)
	assert_lt(_avg(bad), _avg(good) - 15.0, "planlos %s" % str(bad))


func test_gpu_ohne_armband_abzug_und_schadensrisiko() -> void:
	var damaged := 0
	for seed_value in 40:
		var with_strap := _run(_gpu(seed_value, true), 1.0)
		var without := _run(_gpu(seed_value, false), 1.0)
		assert_lt(without.score, with_strap.score)
		assert_true(without.notes.has("Installed without a strap"))
		if without.damaged:
			damaged += 1
			assert_lte(without.score, 30.0)
	assert_between(damaged, 4, 26, "etwa 35 %% Schaden, war %d/40" % damaged)


func test_gpu_stecker_falsch_herum() -> void:
	var l := _gpu(2)
	l.phase = GpuInsertLogic.Phase.PLUG
	l.orientation = 2
	l.step(DT, MinigameLogic.input(Vector2.ZERO, 0.0, true))
	assert_eq(l.wrong_plugs, 1)
	assert_false(l.is_done())
	l.step(DT, MinigameLogic.input(Vector2.ZERO, 0.0, false, 1))
	l.step(DT, MinigameLogic.input(Vector2.ZERO, 0.0, false, 1))
	assert_eq(l.orientation, 0)
	l.step(DT, MinigameLogic.input(Vector2.ZERO, 0.0, true))
	assert_true(l.is_done())
	assert_lt(l.plug_score(), 100.0)


func test_gpu_slot_verfehlt() -> void:
	var l := _gpu(4)
	l.lower = 0.6
	l.offset = 1.0
	l.step(DT, MinigameLogic.input(Vector2.ZERO, 1.0))
	assert_eq(l.misses, 1)


func test_fortschritt_steigt() -> void:
	var l := _gpu(9)
	var last := -1.0
	while not l.is_done():
		l.step(DT, l.bot_input(1.0))
		assert_gte(l.progress(), last)
		last = l.progress()
	assert_eq(l.progress(), 1.0)
