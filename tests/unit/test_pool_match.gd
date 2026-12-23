extends GutTest
## Partie: Reihenfolge, Seiten, Bots als Auffüller, Aussteigen, Zeitlimit, spätes Beitreten.

func _match(peers: Array) -> PoolMatch:
	var m := PoolMatch.new()
	for p: int in peers:
		m.join(p)
	m.start()
	return m


func _roll(m: PoolMatch) -> void:
	var n := 0
	while m.rolling and n < 5000:
		m.step(1.0 / 60.0, true)
		n += 1


func test_allein_kommt_ein_bot() -> void:
	var m := _match([1])
	assert_true(m.playing())
	assert_eq(m.match_state.players, [1, -1] as Array[int])
	assert_eq(m.current(), 1)
	assert_eq([m.side_of(1), m.side_of(-1), m.side_of(9)], [0, 1, -1])


func test_zu_dritt_fuellt_ein_bot_auf() -> void:
	var m := _match([1, 7, 9])
	assert_eq(m.match_state.players.size(), 4)
	assert_eq(m.side_players(0), [1, 9] as Array[int])
	assert_eq(m.side_players(1), [7, -1] as Array[int])
	assert_eq(_match([1, 7]).match_state.players.size(), 2)
	assert_eq(_match([1, 7, 8, 9]).humans().size(), 4)


func test_stoss_wird_geprueft() -> void:
	var m := _match([1, 7])
	assert_false(m.shoot(7, 1, 0.0, 0.5), "nicht dran")
	assert_false(m.shoot(1, 2, 0.0, 0.5), "falsche Nummer")
	assert_false(m.shoot(1, 1, NAN, 0.5))
	assert_false(m.shoot(1, 1, 0.0, 3.0))
	assert_false(m.shoot(1, 1, "x", 0.5))
	assert_true(m.shoot(1, 1, PI, 0.2))
	assert_false(m.shoot(1, 2, 0.0, 0.5), "rollt noch")
	_roll(m)
	assert_eq(m.verdict.kind, PoolRules.AIR)
	assert_eq(m.current(), 7, "nach dem Foul sind die anderen dran")
	assert_eq(m.table.pos[0], PoolTable.START, "Weiße auf dem Startpunkt")


func test_versenken_bleibt_dran_und_schwarz_gewinnt() -> void:
	var m := _match([1, 7])
	for i in range(2, 7):
		m.table.down[i] = 1
	var goal := PoolTable.pockets()[3]
	var way := goal.normalized()
	m.table.pos[7] = Vector2(-0.8, -0.3)
	m.table.pos[1] = goal - way * 0.3
	m.table.pos[0] = goal - way * 0.6
	assert_true(m.shoot(1, 1, way.angle(), 0.3))
	_roll(m)
	assert_eq(m.verdict.kind, PoolRules.GOOD)
	assert_eq(m.current(), 1)
	m.table.pos[7] = goal - way * 0.3
	m.table.pos[0] = goal - way * 0.6
	assert_true(m.shoot(1, 2, way.angle(), 0.3))
	_roll(m)
	assert_eq(m.verdict.kind, PoolRules.WON)
	assert_true(m.over())
	assert_eq(m.match_state.winners, [1] as Array[int])
	# Revanche: neuer Aufbau, der andere stößt an
	assert_true(m.start())
	assert_eq(m.current(), 7)
	assert_eq(m.table.down.count(1), 0)
	assert_eq(m.shot, 0)


func test_aussteigen() -> void:
	var two := _match([1, 7])
	two.leave(7)
	assert_true(two.over())
	assert_eq(two.match_state.winners, [1] as Array[int])
	var four := _match([1, 7, 8, 9])
	four.leave(1)
	assert_true(four.playing(), "zu viert übernimmt ein Bot")
	assert_eq(four.match_state.players, [-1, 7, 8, 9] as Array[int])
	assert_eq(four.current(), -1)
	var alone := _match([1])
	alone.leave(1)
	assert_eq(alone.match_state.phase, MatchState.Phase.LOBBY)
	assert_eq(alone.match_state.players, [] as Array[int], "ohne Menschen bleibt kein Bot sitzen")


func test_aussteigen_mitten_im_stoss() -> void:
	var m := _match([1, 7, 8, 9])
	m.shoot(1, 1, 0.0, 0.8)
	m.step(0.3, true)
	m.leave(1)
	assert_true(m.rolling)
	_roll(m)
	assert_false(m.rolling)
	assert_true(m.playing())


func test_zeitlimit() -> void:
	var m := _match([1, 7])
	m.step(PoolMatch.TURN_SECONDS + 0.1, true)
	assert_eq(m.verdict.kind, &"time")
	assert_eq(m.current(), 7)
	m.step(1.0, true)
	assert_true(m.shoot(7, 1, PI, 0.1))
	_roll(m)
	m.step(1.0, true)
	assert_eq(m.current(), 1)
	m.step(PoolMatch.TURN_SECONDS + 0.1, true)
	assert_true(m.over(), "zweimal verschlafen: raus")
	assert_eq(m.match_state.winners, [7] as Array[int])


func test_gast_wertet_nicht_selbst() -> void:
	var m := _match([1, 7])
	m.play(1, 0.0, 0.6)
	for i in 3000:
		m.step(1.0 / 60.0, false)
	assert_true(m.rolling, "wartet auf den Host")
	assert_true(m.table.at_rest())


func test_spaetes_beitreten_mitten_im_stoss() -> void:
	var host := _match([1, 7])
	host.shoot(1, 1, 0.02, 0.9)
	for i in 40:
		host.step(1.0 / 60.0, true)
	var late := PoolMatch.new()
	assert_true(late.apply_dict(bytes_to_var(var_to_bytes(host.to_dict()))))
	assert_true(late.rolling)
	assert_eq(late.table.pos, host.table.pos)
	assert_eq(late.table.vel, host.table.vel)
	late.table.settle()
	host.table.settle()
	assert_eq(late.table.pos, host.table.pos)
	assert_eq(late.table.down, host.table.down)


func test_kaputter_stand_wird_abgelehnt() -> void:
	var m := _match([1, 7])
	assert_false(m.apply_dict({}))
	assert_false(m.apply_dict(null))
	assert_false(m.apply_dict({"match": {}, "table": {"pos": 1}}))
	assert_true(m.playing())


func test_voll_ist_voll() -> void:
	var m := PoolMatch.new()
	for p in [1, 2, 3, 4]:
		assert_true(m.join(p))
	assert_false(m.join(5))
	assert_false(m.join(4))
	m.start()
	assert_false(m.join(6), "nicht mitten in der Partie")


func test_partien_werden_gezaehlt_nicht_durchgaenge() -> void:
	var m := _match([1, 2])
	var first := m.game_no
	for i in 6:
		m.shoot(m.current(), m.shot + 1, PI, 0.05)
		_roll(m)
		m.pause = 0.0
	assert_gt(m.match_state.round_no, 1, "mehrere Durchgänge")
	assert_eq(m.game_no, first, "immer noch dieselbe Partie")
	m.match_state.finish([1] as Array[int])
	assert_true(m.start())
	assert_eq(m.game_no, first + 1, "Revanche ist eine neue Partie")
	assert_eq(m.current(), 2, "der andere stößt an")
	var guest := PoolMatch.new()
	assert_true(guest.apply_dict(m.to_dict()))
	assert_eq(guest.game_no, m.game_no)


func test_spielart_waehlen() -> void:
	var m := PoolMatch.new()
	assert_false(m.choose(&"snooker"))
	assert_false(m.choose(7))
	for i in PoolTable.GAMES.size():
		var want := m.next_game()
		assert_true(m.choose(want))
		assert_eq(m.table.game, want)
	assert_eq(m.table.game, PoolTable.SHORT, "einmal herum")
	m.choose(PoolTable.NINE)
	m.join(1)
	m.join(7)
	m.start()
	assert_eq(m.table.count, 10, "der Anstoß behält die Spielart")
	assert_false(m.choose(PoolTable.EIGHT), "nicht mitten in der Partie")
	m.leave(7)
	assert_true(m.over())
	assert_true(m.choose(PoolTable.EIGHT), "vor der Revanche wieder")
	assert_eq(m.table.count, 16)


func _pot(m: PoolMatch, ball: int) -> void:
	var goal := PoolTable.pockets()[3]
	var way := goal.normalized()
	m.table.pos[ball] = goal - way * 0.3
	m.table.pos[0] = goal - way * 0.6
	assert_true(m.shoot(m.current(), m.shot + 1, way.angle(), 0.3))
	_roll(m)


func test_acht_ball_teilt_die_kugeln_zu() -> void:
	var m := PoolMatch.new()
	m.choose(PoolTable.EIGHT)
	m.join(1)
	m.join(7)
	m.start()
	for i in m.table.count:                   # nur noch ein paar, alle aus dem Weg
		m.table.down[i] = int(i > 0 and i not in [2, 8, 10, 11])
	m.table.pos[2] = Vector2(-0.8, -0.3)
	m.table.pos[8] = Vector2(-0.8, 0.3)
	m.table.pos[11] = Vector2(-0.8, 0.0)
	m.shot = 1                                # der Anstoß ist vorbei
	_pot(m, 10)
	assert_eq(m.verdict.kind, PoolRules.GOOD)
	assert_eq(m.table.solids, 1, "Spieler 1 hat die Halben, der andere die Vollen")
	assert_eq(m.current(), 1)
	var guest := PoolMatch.new()
	assert_true(guest.apply_dict(m.to_dict()))
	assert_eq([guest.table.game, guest.table.solids], [PoolTable.EIGHT, 1])
	_pot(m, 11)
	assert_false(m.over())
	_pot(m, 8)
	assert_true(m.over())
	assert_eq(m.match_state.winners, [1] as Array[int])
	m.start()
	assert_eq(m.table.solids, -1, "neue Partie, offener Tisch")


func test_neun_ball_holt_die_neun_zurueck() -> void:
	var m := PoolMatch.new()
	m.choose(PoolTable.NINE)
	m.join(1)
	m.join(7)
	m.start()
	m.table.pos[1] = Vector2(-0.8, -0.3)
	_pot(m, 9)
	assert_eq(m.verdict.kind, PoolRules.WRONG)
	assert_true(m.playing())
	assert_eq(m.table.down[9], 0, "liegt wieder da")
	assert_true(m.table.is_free(m.table.pos[9], 9))
	assert_eq(m.current(), 7)
