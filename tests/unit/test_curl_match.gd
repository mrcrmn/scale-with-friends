extends GutTest
## Partie „Rolling Release“: Reihenfolge, Sprints, Wertung, Koop, Aussteigen, Zeitlimit, spätes Beitreten.


func _match(peers: Array, mode := CurlMatch.VERSUS) -> CurlMatch:
	var m := CurlMatch.new()
	m.choose(mode)
	for p: int in peers:
		m.join(p)
	assert_true(m.start(11))
	return m


func _roll(m: CurlMatch) -> void:
	var n := 0
	while (m.rolling or m.pause > 0.0) and n < 9000:
		m.step(1.0 / 60.0)
		n += 1


func _lay(m: CurlMatch, far := 13.0, x := 0.0) -> bool:
	return m.push(m.current(), m.shot + 1, {"x": 0.0, "angle": CurlBot.aim_at(Vector2(x, far), 0.0, ChairSheet.power_for(far), m.pull_of(m.shot + 1)), "power": ChairSheet.power_for(far)})


func test_allein_kommt_ein_bot() -> void:
	var m := _match([1])
	assert_eq(m.state.players, [1, -1] as Array[int])
	assert_eq([m.side_of(1), m.side_of(-1), m.side_of(5)], [0, 1, -1])
	assert_eq(_match([1, 7, 9]).state.players.size(), 4)
	assert_eq(_match([1, 7]).humans().size(), 2)


func test_koop_braucht_keinen_bot() -> void:
	var m := _match([1], CurlMatch.COOP)
	assert_eq(m.state.players, [1] as Array[int])
	assert_eq(m.sheet.chairs.size(), CurlMatch.LEGACY_SPOTS.size(), "Altstühle stehen im Weg")


func test_schubs_wird_geprueft() -> void:
	var m := _match([1, 7])
	var good := {"x": 0.0, "angle": 0.0, "power": 0.5}
	assert_false(m.push(7, 1, good), "nicht dran")
	assert_false(m.push(1, 2, good), "falsche Nummer")
	for bad: Dictionary in [{"power": NAN}, {"power": 3.0}, {"angle": 1.0}, {"x": 5.0}, {"x": "links"}]:
		assert_false(m.push(1, 1, good.merged(bad, true)), str(bad))
	assert_false(m.push(1, 1, "quatsch"))
	assert_true(m.push(1, 1, good))
	assert_false(m.push(1, 2, good), "rollt noch")


## Zwei Sprints mit je sechs Stühlen; den zweiten beginnt die andere Seite.
func test_ganze_partie_zu_zweit() -> void:
	var m := _match([1, 7])
	var order := []
	var heavy := []
	while m.playing() and order.size() < 40:
		order.append(m.current())
		heavy.append(m.heavy_next())
		assert_true(_lay(m, 13.0 if m.current() == 1 else 4.0))
		_roll(m)
	assert_eq(order, [1, 7, 1, 7, 1, 7, 7, 1, 7, 1, 7, 1])
	assert_eq(heavy, [false, false, false, false, true, true, false, false, false, false, true, true])
	assert_true(m.over())
	assert_eq(m.state.winners, [1] as Array[int])
	assert_eq(m.losers(), [7] as Array[int])
	assert_gt(m.state.score(1), 5)
	assert_eq(m.state.score(7), 0)
	assert_true(m.start(3), "Revanche")
	assert_eq(m.current(), 7, "jetzt beginnt der andere")


func test_zu_viert_wechseln_sich_die_seiten_ab() -> void:
	var m := _match([1, 7, 8, 9])
	var sides := []
	var who := {}
	while m.playing() and sides.size() < 40:
		sides.append(m.side_of(m.current()))
		who[m.current()] = int(who.get(m.current(), 0)) + 1
		_lay(m, 8.0)
		_roll(m)
	assert_eq(sides, [0, 1, 0, 1, 0, 1, 1, 0, 1, 0, 1, 0])
	for p: int in who:
		assert_between(who[p], 2, 4, "jeder kommt ähnlich oft dran")
	assert_eq(m.state.winners.size(), 4, "Gleichstand: beide Seiten gewinnen")
	assert_eq(m.losers().size(), 0)


func test_koop_zaehlt_altstuehle_und_laesst_leute_dazu() -> void:
	var m := _match([1], CurlMatch.COOP)
	assert_true(m.push(1, 1, {"x": 0.0, "angle": CurlBot.aim_at(CurlMatch.LEGACY_SPOTS[3], 0.0, 0.95, m.pull_of(1)), "power": 0.95}))
	_roll(m)
	assert_gt(m.sheet.retired(), 0)
	assert_eq(m.score(0), m.sheet.points(0) + m.sheet.retired())
	assert_eq(m.verdict.bumped, m.sheet.retired())
	assert_true(m.join(7), "mittendrin mitmachen")
	assert_eq(m.current(), 1)
	_lay(m)
	_roll(m)
	assert_eq(m.current(), 7)
	m.leave(1)
	assert_true(m.playing())
	for k in 20:
		if m.playing():
			assert_eq(m.current(), 7)
			_lay(m)
			_roll(m)
	assert_true(m.over())
	assert_eq(m.thrown, CurlMatch.COOP_CHAIRS)
	assert_eq(m.losers().size(), 0)


func test_aussteigen() -> void:
	var m := _match([1, 7])
	_lay(m)
	m.leave(1)
	assert_true(m.over())
	assert_false(m.rolling)
	assert_eq(m.state.winners, [7] as Array[int])
	m = _match([1, 7, 8, 9])
	_lay(m)
	m.leave(1)
	assert_true(m.playing())
	assert_eq(m.state.players, [-1, 7, 8, 9] as Array[int])
	_roll(m)
	assert_eq(m.current(), 7)
	m = _match([1])
	m.leave(1)
	assert_eq(m.state.phase, MatchState.Phase.LOBBY)


## Steigt im Koop der Schieber aus, während sein Stuhl rollt, kommt genau der Nächste dran.
func test_aussteigen_mitten_im_rollen() -> void:
	var m := _match([1, 7, 8], CurlMatch.COOP)
	_lay(m)
	m.leave(1)
	assert_true(m.rolling)
	_roll(m)
	assert_eq(m.current(), 7)
	assert_eq(m.thrown, 1)


func test_zeitlimit_kostet_den_stuhl_und_zweimal_den_platz() -> void:
	var m := _match([1, 7])
	m.step(CurlMatch.TURN_SECONDS + 0.1)
	assert_eq(m.verdict.kind, &"time")
	assert_eq([m.current(), m.thrown], [7, 1])
	_roll(m)
	_lay(m)
	_roll(m)
	m.step(CurlMatch.TURN_SECONDS + 0.1)
	assert_true(m.over(), "zweimal verschlafen")
	assert_eq(m.state.winners, [7] as Array[int])


## Der Gast rechnet nur nach, was der Host schon gerechnet hat, und kommt genau dort an.
func test_gast_rechnet_dasselbe() -> void:
	var host := _match([1, 7], CurlMatch.VERSUS)
	var guest := CurlMatch.new()
	assert_true(guest.apply_dict(bytes_to_var(var_to_bytes(host.to_dict()))))
	for k in 3:
		_lay(host, 11.5)
		guest.play(host.shot, host._push)
		var n := 0
		while host.rolling:
			host.set_sweep(1.0 if n % 90 > 40 else 0.0)
			host.step(1.0 / 60.0)
			if n % 6 == 0 and host.rolling:
				guest.hear(host.progress())
			guest.follow(1.0 / 60.0)
			assert_lte(guest.sheet.steps, host.sheet.steps)
			n += 1
		var last: Dictionary = host.to_dict()
		guest.hear({"shot": host.shot, "steps": last.ran, "sweeps": last.sweeps})
		while guest.sheet.moving() and n < 9000:
			guest.follow(1.0 / 60.0)
			n += 1
		assert_true(guest.caught_up(last))
		assert_almost_eq(guest.sheet.distance_to(last.sheet), 0.0, 0.0001)
		guest.apply_dict(last)
		_roll(host)
		guest.apply_dict(host.to_dict())


func test_spaeter_beitritt_mitten_im_rollen() -> void:
	var host := _match([1, 7])
	_lay(host)
	host.set_sweep(0.7)
	for k in 200:
		host.step(1.0 / 60.0)
	var late := CurlMatch.new()
	assert_true(late.apply_dict(bytes_to_var(var_to_bytes(host.to_dict()))))
	assert_true(late.rolling)
	assert_eq(late.sheet.steps, host.sheet.steps)
	assert_almost_eq(late.sheet.live_chair().p, host.sheet.live_chair().p, Vector2.ONE * 0.001)
	assert_false(late.apply_dict({"match": 3}))


func test_bot_trifft_die_ringe_und_raeumt_ab() -> void:
	var good := 0
	for k in 6:
		var s := ChairSheet.new()
		var bot := CurlBot.new(s, 0, 0.8 if k % 2 == 0 else -0.6, false, 0.7, k + 1)
		var n := 0
		while not bot.think(400) and n < 200:
			n += 1
		assert_true(bot.done)
		s.push(0, bot.x, bot.angle, bot.power, 0.8 if k % 2 == 0 else -0.6)
		s.settle()
		good += 1 if s.points(0) > 0 else 0
	assert_gte(good, 5)
	var s := ChairSheet.new()
	s.put(1, ChairSheet.HOUSE)
	var bot := CurlBot.new(s, 0, 0.5, false, 1.0, 1)
	while not bot.think(2000):
		pass
	s.push(0, bot.x, bot.angle, bot.power, 0.5)
	s.settle()
	assert_gt(s.points(0) - s.points(1), -1, "der fremde Stuhl steht nicht mehr allein in der Mitte")


func test_bot_wischt_nur_wenn_es_hilft() -> void:
	var s := ChairSheet.new()
	s.push(0, 0.0, 0.0, ChairSheet.power_for(11.5), 0.0)
	assert_true(CurlBot.should_sweep(s, ChairSheet.HOUSE), "zu kurz")
	s = ChairSheet.new()
	s.push(0, 0.0, 0.0, ChairSheet.power_for(13.6), 0.0)
	assert_false(CurlBot.should_sweep(s, ChairSheet.HOUSE), "zu weit")


func test_rekordtafel() -> void:
	var b := TownBoard.new(60)
	assert_eq(b.submit("Marco & Kai", 0, 1), &"")
	assert_eq(b.submit("Marco & Kai", 12, 1), &"record")
	assert_eq(b.submit("Doris", 9, 1), &"game")
	assert_eq(b.submit("Doris", 9, 2), &"day")
	assert_eq(b.submit("Doris", 99, 2), &"", "mehr geht nicht")
	var c := TownBoard.new(60)
	c.load_dict(JSON.parse_string(JSON.stringify(b.to_dict())))
	assert_eq(c.to_dict(), b.to_dict())
	c.load_dict("kaputt")
	assert_eq(c.top(), 0)
