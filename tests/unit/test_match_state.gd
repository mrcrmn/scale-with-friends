extends GutTest
## Gemeinsame Basis der Spiele: Mitmachen, Reihenfolge, Zeitlimit, Aussteigen, Revanche, Netz.


func _match(peers: Array, least := 1) -> MatchState:
	var m := MatchState.new(least)
	for p: int in peers:
		m.join(p)
	return m


func test_join_is_limited() -> void:
	var m := _match([1, 2, 3, 4])
	assert_false(m.join(5), "Tisch ist voll")
	assert_false(m.join(2), "schon dabei")
	m.leave(4)
	m.start()
	assert_false(m.join(5), "mitten in der Partie steigt niemand ein")


func test_turns_go_round() -> void:
	var m := _match([1, 7, 9])
	assert_eq(m.current(), 0, "vor dem Start ist niemand dran")
	assert_true(m.start(301))
	var seen: Array[int] = []
	for i in 4:
		seen.append(m.current())
		m.next_turn()
	assert_eq(seen, [1, 7, 9, 1] as Array[int])
	assert_eq(m.round_no, 2)
	assert_eq(m.score(9), 301)


func test_needs_enough_players() -> void:
	var m := _match([1], 2)
	assert_false(m.start())
	m.join(2)
	assert_true(m.start())


func test_time_runs_out_once() -> void:
	var m := _match([1, 2])
	m.start()
	assert_false(m.step(24.0))
	assert_true(m.step(2.0))
	assert_false(m.step(1.0), "abgelaufen wird nur einmal gemeldet")
	m.next_turn()
	assert_almost_eq(m.time_left, MatchState.TURN_SECONDS, 0.001)


func test_leaving_player_is_skipped() -> void:
	var m := _match([1, 2, 3])
	m.start()
	m.next_turn()
	m.leave(2)
	assert_eq(m.current(), 3, "der Nächste rückt nach")
	m.leave(1)
	assert_eq(m.current(), 3, "wer vorher dran war, verschiebt nichts")


func test_last_in_line_leaves_during_turn() -> void:
	var m := _match([1, 2, 3])
	m.start()
	m.next_turn()
	m.next_turn()
	m.leave(3)
	assert_eq(m.current(), 1)
	assert_eq(m.round_no, 2)


func test_too_few_players_end_the_match() -> void:
	var m := _match([1, 2], 2)
	m.start()
	m.leave(1)
	assert_eq(m.phase, MatchState.Phase.OVER)
	assert_eq(m.winners, [2] as Array[int])


func test_rematch_starts_with_the_next_player() -> void:
	var m := _match([1, 2, 3])
	m.start()
	m.finish(m.leaders())
	assert_true(m.start())
	assert_eq(m.current(), 2)
	m.finish(m.leaders())
	m.start()
	assert_eq(m.current(), 3)


func test_leaders() -> void:
	var m := _match([1, 2, 3])
	m.start()
	m.set_score(1, 40)
	m.set_score(2, 12)
	m.set_score(3, 40)
	assert_eq(m.leaders(), [1, 3] as Array[int])
	assert_eq(m.leaders(true), [2] as Array[int])


func test_state_travels() -> void:
	var a := _match([1, 88, 5])
	a.start(10)
	a.next_turn()
	a.add_score(88, 7)
	a.step(3.0)
	var b := MatchState.new()
	b.apply_dict(bytes_to_var(var_to_bytes(a.to_dict())))
	assert_eq(b.to_dict(), a.to_dict())
	assert_eq(b.current(), 88)
