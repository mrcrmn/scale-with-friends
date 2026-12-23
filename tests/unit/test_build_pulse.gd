extends GutTest
## BuildPulse.listen(): Ein Gast antwortet dem Host, während er die Welt baut.

var _calls := 0


func _busy(ms: int) -> void:
	var to := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < to:
		BuildPulse.beat()


func test_answers_during_the_work_and_only_then() -> void:
	_calls = 0
	BuildPulse.listen(get_tree(), func() -> void: _calls += 1, _busy.bind(BuildPulse.ANSWER * 6))
	assert_between(_calls, 3, 6, "etwa alle ANSWER ms eine Antwort, nicht bei jedem Takt")
	var before := _calls
	_busy(BuildPulse.ANSWER * 2)
	assert_eq(_calls, before, "nach dem Aufbau ist Schluss")


func test_new_nodes_are_an_occasion_too() -> void:
	_calls = 0
	var work := func() -> void:
		OS.delay_msec(BuildPulse.ANSWER + 10)
		add_child_autofree(Node.new())
	BuildPulse.listen(get_tree(), func() -> void: _calls += 1, work)
	assert_eq(_calls, 1)
	OS.delay_msec(BuildPulse.ANSWER + 10)
	add_child_autofree(Node.new())
	assert_eq(_calls, 1, "danach hört niemand mehr zu")


func test_listening_does_not_paint() -> void:
	BuildPulse.listen(get_tree(), func() -> void: pass, func() -> void:
		assert_false(BuildPulse.running(), "ohne Ladebildschirm wird nichts gezeichnet"))
	assert_false(BuildPulse.running())
