extends GutTest
## 301 mit einem bis vier Spielern: Züge, Überwerfen, Ende nach zehn Runden, Aussteigen, Netz.

const T20 := Vector2(0, 0.145)
const S20 := Vector2(0, 0.08)
const OFF := Vector2(0, 0.28)


func _game(peers: Array) -> DartMatch:
	var g := DartMatch.new()
	for p: int in peers:
		g.join(p)
	g.start()
	return g


func _throw(g: DartMatch, peer: int, at: Vector2) -> Dictionary:
	g.step(DartMatch.GAP)
	return g.throw(peer, at)


func _turn(g: DartMatch, peer: int, at: Vector2) -> void:
	for i in DartMatch.DARTS:
		_throw(g, peer, at)
	g.step(DartMatch.REST + 0.1)


func test_drei_pfeile_dann_der_naechste() -> void:
	var g := _game([1, 7])
	assert_eq(g.state.score(1), 301)
	assert_false(g.may_throw(7), "nicht dran")
	assert_eq(g.throw(7, T20), {})
	assert_eq(_throw(g, 1, T20).points, 60)
	assert_eq(g.throw(1, T20), {}, "zu schnell hintereinander")
	_throw(g, 1, T20)
	_throw(g, 1, S20)
	assert_eq(g.state.score(1), 161)
	assert_false(g.may_throw(1), "alle drei geworfen")
	assert_eq(g.darts_left(), 0)
	assert_eq(g.state.current(), 1, "erst eine kurze Pause zum Schauen")
	assert_true(g.step(DartMatch.REST))
	assert_eq(g.state.current(), 7)
	assert_eq(g.hits.size(), 0)
	assert_eq(g.darts_left(), 3)


func test_ueberwerfen_zaehlt_nicht_und_beendet_den_zug() -> void:
	var g := _game([1, 7])
	g.state.set_score(1, 50)
	g.before = 50
	_throw(g, 1, S20)
	assert_eq(g.state.score(1), 30)
	var f := _throw(g, 1, T20)
	assert_true(f.bust)
	assert_eq(g.state.score(1), 50, "zurück auf den Stand vor dem Zug")
	assert_false(g.may_throw(1))
	g.step(DartMatch.REST + 0.1)
	assert_eq(g.state.current(), 7)


func test_genau_null_gewinnt_sofort() -> void:
	var g := _game([1, 7])
	g.state.set_score(1, 40)
	g.before = 40
	assert_true(_throw(g, 1, DartBoard.spot(20, DartBoard.Ring.DOUBLE)).won)
	assert_eq(g.state.phase, MatchState.Phase.OVER)
	assert_eq(g.state.winners, [1] as Array[int])
	assert_eq(g.hits.size(), 1, "der letzte Pfeil bleibt stecken")


func test_nach_zehn_runden_gewinnt_der_niedrigste() -> void:
	var g := _game([1, 7, 9])
	for r in DartMatch.ROUNDS:
		for p: int in [1, 7, 9]:
			assert_eq(g.state.current(), p, "Runde %d" % (r + 1))
			_turn(g, p, {1: OFF, 7: DartBoard.spot(3), 9: DartBoard.spot(1)}[p])
	assert_eq(g.state.phase, MatchState.Phase.OVER)
	assert_eq(g.state.winners, [7] as Array[int])
	assert_eq(g.ranking(), [7, 9, 1] as Array[int])


func test_gleichstand_hat_zwei_sieger() -> void:
	var g := _game([1, 7])
	for r in DartMatch.ROUNDS:
		for p: int in [1, 7]:
			_turn(g, p, S20 if r == 0 else OFF)
	assert_eq(g.state.winners, [1, 7] as Array[int])


func test_zeit_um_und_zweimal_nichts_geworfen() -> void:
	var g := _game([1, 7])
	_throw(g, 1, S20)
	assert_true(g.step(MatchState.TURN_SECONDS + 1.0))
	assert_eq([g.state.current(), g.state.score(1)], [7, 281], "was steckt, zählt")
	assert_true(g.step(MatchState.TURN_SECONDS + 1.0))
	assert_true(g.state.has(7), "einmal verschlafen ist noch nicht raus")
	_turn(g, 1, OFF)
	assert_true(g.step(MatchState.TURN_SECONDS + 1.0))
	assert_false(g.state.has(7), "beim zweiten Mal schon")
	assert_eq(g.state.current(), 1)


func test_wer_geht_wird_uebersprungen() -> void:
	var g := _game([1, 7, 9])
	_throw(g, 1, T20)
	g.leave(1)
	assert_eq(g.state.current(), 7)
	assert_eq(g.hits.size(), 0, "seine Pfeile kommen aus der Scheibe")
	assert_true(g.may_throw(7))
	assert_eq(g.before, 301)
	g.leave(9)
	g.leave(7)
	assert_eq(g.state.phase, MatchState.Phase.OVER)


func test_letzter_der_letzten_runde_geht() -> void:
	var g := _game([1, 7])
	g.state.round_no = DartMatch.ROUNDS
	_turn(g, 1, S20)
	g.leave(7)
	assert_eq(g.state.phase, MatchState.Phase.OVER)
	assert_eq(g.state.winners, [1] as Array[int])


func test_allein_ohne_zeitlimit() -> void:
	var g := _game([1])
	assert_false(g.step(500.0))
	assert_true(g.may_throw(1))
	for r in DartMatch.ROUNDS:
		_turn(g, 1, OFF)
	assert_eq(g.state.phase, MatchState.Phase.OVER)


func test_unsinn_aus_dem_netz() -> void:
	var g := _game([1])
	assert_eq(g.throw(1, Vector2(NAN, 0)), {})
	assert_eq(g.throw(1, Vector2(900, 0)).points, 0)
	assert_almost_eq(g.hits[0].length(), DartBoard.REACH, 0.001)


func test_stand_kommt_heil_beim_gast_an() -> void:
	var g := _game([1, 7])
	_throw(g, 1, T20)
	_throw(g, 1, S20)
	var copy := DartMatch.new()
	copy.apply_dict(bytes_to_var(var_to_bytes(g.to_dict())))
	assert_eq(copy.to_dict(), g.to_dict())
	assert_eq(copy.state.current(), 1)
	assert_eq(copy.state.score(1), 221)
	copy.apply_dict({})
	assert_eq(copy.state.phase, MatchState.Phase.LOBBY)


func test_revanche_beginnt_der_naechste() -> void:
	var g := _game([1, 7])
	g.state.set_score(1, 20)
	g.before = 20
	_throw(g, 1, S20)
	assert_true(g.start())
	assert_eq(g.state.current(), 7)
	assert_eq([g.state.score(1), g.state.score(7)], [301, 301])
	assert_eq(g.hits.size(), 0)
