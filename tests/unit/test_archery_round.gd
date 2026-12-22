extends GutTest
## Bogenplatz: laufende Ziele, Ringe, Wertung, Ablauf der Partie und die Prüfung durch den Host.

const EYE := Vector3(0, 1.4, 0)

var game: ArcheryRound


func before_each() -> void:
	game = ArcheryRound.new()
	game.rng.seed = 3
	game.salt = 77


func _raw(i: int, off := Vector2.ZERO) -> Dictionary:
	var dir := ArcherBot.lead(EYE, i, game.salt, game.clock, game.tempo(), game.wind.at(game.clock))
	dir = dir.rotated(Vector3.UP, off.x).rotated(Vector3.RIGHT, off.y)
	return {"from": EYE, "dir": dir, "draw": 1.0, "clock": game.clock}


func _fire(peer: int, i: int) -> Dictionary:
	var shot := game.admit(peer, _raw(i))
	return {} if shot.is_empty() else game.shoot(shot)


func _run(seconds: float) -> void:
	for i in ceili(seconds / 0.05):
		game.step(0.05)


# --- Ziele ----------------------------------------------------------------------------------------

func test_ziele_haengen_nur_an_uhr_und_partie() -> void:
	for i in TargetWalk.count():
		assert_eq(TargetWalk.center(i, 5, 12.3), TargetWalk.center(i, 5, 12.3))
	assert_ne(TargetWalk.center(0, 5, 1.0), TargetWalk.center(0, 6, 1.0), "andere Partie, andere Wege")


func test_ziele_springen_nicht_und_bleiben_auf_ihrer_bahn() -> void:
	for i in TargetWalk.count():
		var last := TargetWalk.center(i, 9, 0.0)
		for k in 1200:
			var now := TargetWalk.center(i, 9, k * 0.05)
			assert_lt(now.distance_to(last), 0.75, "Ziel %d ruckt bei %.2f" % [i, k * 0.05])
			assert_almost_eq((now - TargetWalk.HOMES[i]).dot(TargetWalk.normal(i)), 0.0, 0.001)
			assert_lt(absf(TargetWalk.offset(i, 9, k * 0.05)), TargetWalk.LANE[i] + 0.001)
			last = now


func test_neue_kennzahl_und_dann_rennt_es() -> void:
	var stops := TargetWalk.PERIOD[1] - TargetWalk.DASH[1]
	assert_false(TargetWalk.running(1, stops - 0.1))
	assert_gt(TargetWalk.nerves(1, stops - 0.1), 0.5, "vorher zappelt es")
	assert_true(TargetWalk.running(1, stops + 0.1))
	assert_ne(TargetWalk.kpi(1, 9, stops - 0.1), TargetWalk.kpi(1, 9, stops + 0.1), "neues Schild")
	assert_eq(TargetWalk.kpi(1, 9, stops + 0.1), TargetWalk.kpi(1, 9, TargetWalk.PERIOD[1] + 0.1), "und das bleibt")


func test_ringe_und_punkte() -> void:
	for i in TargetWalk.count():
		var r := TargetWalk.RADIUS[i]
		assert_eq(TargetWalk.ring(i, 0.0), 5)
		assert_eq(TargetWalk.ring(i, r * 0.21), 4)
		assert_eq(TargetWalk.ring(i, r * 0.99), 1)
		assert_eq(TargetWalk.ring(i, r * 1.01), 0)
	assert_eq(TargetWalk.points(0, 5), 60)
	assert_eq(TargetWalk.points(1, 4), 80)
	assert_eq(TargetWalk.points(2, 5), 150)
	assert_eq(TargetWalk.points(TargetWalk.BUOY, 5), 300)


func test_daneben_ist_daneben() -> void:
	var shot := {"from": EYE, "dir": Vector3(0.9, 0.1, -1).normalized(), "draw": 1.0, "wind": Vector2.ZERO, "clock": 0.0}
	assert_eq(TargetWalk.trace(shot, 77, 1.0), {})


# --- Ablauf ---------------------------------------------------------------------------------------

func test_partie_mit_zwei_spielern() -> void:
	game.state.join(1)
	game.state.join(2)
	assert_true(game.start())
	watch_signals(game)
	var shots := 0
	for guard in 60:
		if not game.playing():
			break
		var hit := _fire(game.state.current(), 0)
		assert_eq(hit.get("points"), 60, "Mitte auf 12 m")
		shots += 1
		_run(1.0)
		if game.rest > 0.0:
			_run(3.0)
	assert_eq(shots, 18, "3 Runden, 2 Spieler, 3 Pfeile")
	assert_signal_emitted(game, "finished")
	assert_eq(game.state.scores, {1: 540, 2: 540})
	assert_eq(game.state.winners.size(), 2, "unentschieden")


func test_punkte_erst_wenn_der_pfeil_ankommt() -> void:
	game.state.join(1)
	game.start()
	_fire(1, 2)
	assert_eq(game.state.score(1), 0, "er fliegt noch")
	assert_eq(game.arrows, 2)
	_run(1.0)
	assert_eq(game.state.score(1), 150)
	assert_eq(game.stuck.size(), 1)


func test_nur_wer_dran_ist_schiesst() -> void:
	game.state.join(1)
	game.state.join(2)
	assert_ne(game.admit(2, _raw(0)), {}, "vor der Partie üben alle")
	game.start()
	assert_eq(game.admit(2, _raw(0)), {})
	assert_eq(game.admit(3, _raw(0)), {}, "macht nicht mit")
	assert_ne(game.admit(1, _raw(0)), {})


func test_ueben_zaehlt_nicht() -> void:
	game.state.join(1)
	assert_eq(_fire(1, 0).points, 60)
	_run(1.0)
	assert_eq(game.state.score(1), 0)
	assert_eq(game.arrows, ArcheryRound.ARROWS)


func test_zeit_um_naechster() -> void:
	game.state.join(1)
	game.state.join(2)
	game.start()
	_fire(1, 0)
	_run(26.0)
	assert_eq(game.state.current(), 2)
	assert_eq(game.arrows, 3)


func test_aussteigen_gibt_weiter_und_beendet() -> void:
	game.state.join(1)
	game.state.join(2)
	game.start()
	_fire(1, 0)
	game.leave(1)
	assert_eq(game.state.current(), 2)
	assert_eq(game.arrows, 3)
	game.leave(2)
	assert_eq(game.state.phase, MatchState.Phase.LOBBY, "niemand mehr da")


func test_letzter_der_runde_steigt_in_der_letzten_runde_aus() -> void:
	game.state.join(1)
	game.state.join(2)
	game.start()
	game.state.round_no = ArcheryRound.ROUNDS
	game.state.turn = 1
	game.leave(2)
	assert_eq(game.state.phase, MatchState.Phase.OVER)
	assert_eq(game.state.winners, [1] as Array[int])


# --- Der Host rechnet nach --------------------------------------------------------------------------

func test_host_nimmt_nur_plausible_schuesse() -> void:
	game.state.join(1)
	game.start()
	var good := _raw(0)
	assert_ne(game.admit(1, good), {})
	for bad: Dictionary in [{"from": Vector3(0, 1.4, -11)}, {"from": Vector3(0, 9, 0)}, {"from": Vector3(NAN, 1, 0)}, {"dir": Vector3.ZERO},
			{"dir": "links"}, {"draw": 0.05}, {"draw": INF}, {"clock": 40.0}, {"clock": null}]:
		assert_eq(game.admit(1, good.merged(bad, true)), {}, str(bad))
	assert_eq(game.admit(1, "Volltreffer"), {})
	assert_eq(game.admit(1, good.merged({"draw": 9.0}, true)).draw, 1.0, "mehr als voll gibt es nicht")


func test_gemeldete_punkte_zaehlen_nicht() -> void:
	game.state.join(1)
	game.start()
	var raw := _raw(0, Vector2(0.6, 0.3))
	raw.points = 9999
	raw.wind = Vector2(50, 0)
	assert_eq(game.shoot(game.admit(1, raw)).points, 0)


func test_zu_schnell_hintereinander() -> void:
	game.state.join(1)
	game.start()
	_fire(1, 0)
	assert_eq(game.admit(1, _raw(0)), {})
	_run(0.8)
	assert_ne(game.admit(1, _raw(0)), {})


func test_etwas_im_weg() -> void:
	game.state.join(1)
	game.start()
	var hit := game.shoot(game.admit(1, _raw(0)), {"t": 0.05, "on": &"blob", "i": 2, "at": Vector3.ONE})
	assert_eq(hit.on, &"blob")
	assert_eq(hit.points, 0)
	_run(1.0)
	var behind := game.shoot(game.admit(1, _raw(0)), {"t": 2.0, "on": &"world", "at": Vector3.ONE})
	assert_eq(behind.on, &"target", "dahinter stört nicht")


func test_klebende_pfeile_werden_begrenzt() -> void:
	for i in 40:
		game.keep({"id": i, "on": &"world", "at": Vector3.ZERO})
	assert_eq(game.stuck.size(), ArcheryRound.KEEP)
	assert_eq(game.stuck[-1].id, 39)
	game.keep({"id": 99, "on": &"water", "at": Vector3.ZERO})
	assert_eq(game.stuck[-1].id, 39, "im See klebt nichts")


func test_zustand_geht_ganz_uebers_netz() -> void:
	game.state.join(1)
	game.state.join(2)
	game.start()
	_fire(1, 0)
	_run(1.0)
	var other := ArcheryRound.new()
	other.apply_dict(bytes_to_var(var_to_bytes(game.to_dict())))
	assert_eq(other.to_dict(), game.to_dict())
	for i in TargetWalk.count():
		assert_eq(TargetWalk.center(i, other.salt, other.clock), TargetWalk.center(i, game.salt, game.clock))
	assert_eq(other.wind.at(3.0), game.wind.at(3.0))


# --- Rekorde ----------------------------------------------------------------------------------------

func test_rekorde() -> void:
	var b := ArcheryBoard.new()
	assert_eq(b.submit("Ada", 300, 1), &"record")
	assert_eq(b.submit("Bo", 200, 1), &"game")
	assert_eq(b.submit("Cy", 250, 2), &"day")
	assert_eq(b.submit("Di", 0, 2), &"")
	assert_eq(b.submit("Ed", 999999, 2), &"")
	for i in 9:
		b.submit("P%d" % i, 400 + i, 3)
	assert_eq(b.best.size(), ArcheryBoard.KEEP)
	assert_eq(b.best[0].score, 408)
	var c := ArcheryBoard.new()
	c.load_dict(JSON.parse_string(JSON.stringify(b.to_dict())))
	assert_eq(c.to_dict(), b.to_dict())
	c.load_dict("Unsinn")
	assert_eq(c.best.size(), 0)
