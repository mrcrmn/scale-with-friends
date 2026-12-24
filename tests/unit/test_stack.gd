extends GutTest
## „Full Stack“: Lagen, Schwerpunkt, Schwanken, Reihenfolge, Herzen, Rütteln, Halten, Bots, Netz.


func _match(peers: Array, mode := StackMatch.COOP, seeded := 5) -> StackMatch:
	var m := StackMatch.new()
	m.choose(mode)
	for p: int in peers:
		m.join(p)
	assert_true(m.start(seeded))
	return m


## Zeitpunkt, zu dem die Lage um want (m entlang der Schwungrichtung) neben der Mitte landet.
func _moment(m: StackMatch, want := 0.0) -> float:
	var line := StackMatch.axis(m.number + 1)
	var best := INF
	var at := 0.0
	for k in 500:
		var t := k * 0.01
		var d := absf(m.offset_at(t).dot(line) - want)
		if d < best:
			best = d
			at = t
	return at


func _drop(m: StackMatch, want := 0.0) -> Dictionary:
	m.step(m.pause, true)
	var at := _moment(m, want)
	while m.clock < at - 0.0001:
		m.step(minf(at - m.clock, 1.0 / 60.0), true)
	assert_true(m.drop(m.current(), m.number + 1, m.clock))
	return m.last


func test_lagen() -> void:
	assert_eq(StackLayer.all().size(), 10)
	var seen := {}
	for l in StackLayer.all():
		assert_between(l.radius, 0.28, 0.5, l.id)
		assert_between(l.height, 0.03, 0.14, l.id)
		assert_ne(l.title, "")
		assert_ne(l.note, "")
	for n in 400:
		seen[StackLayer.pick(3, n + 1).id] = true
		assert_eq(StackLayer.pick(3, n + 1), StackLayer.pick(3, n + 1))
	assert_eq(seen.size(), 10, "jede kommt vor")
	assert_eq(StackLayer.pick(9, 1).from_layer, 1)


func test_gerader_turm_steht_schiefer_faellt() -> void:
	var t := StackTower.new()
	var plain := StackLayer.of(&"pancake_front")
	for k in 30:
		assert_eq(t.drop(plain, Vector2.ZERO).kind, &"perfect")
	assert_lt(t.strain().ratio, 0.05)
	assert_almost_eq(t.height(), 30 * plain.height, 0.001)
	t.clear()
	var kind := &""
	var n := 0
	while kind != &"fall" and n < 30:          # Treppe nach einer Seite
		kind = t.drop(plain, Vector2(0.12, 0)).kind
		n += 1
	assert_between(n, 4, 9, "eine Treppe kippt nach ein paar Stufen")
	t.clear()
	for k in 18:                               # abwechselnd daneben hält länger
		assert_ne(t.drop(plain, Vector2(0.12 if k % 2 == 0 else -0.12, 0)).kind, &"fall", str(k))


func test_daneben_und_perfekt() -> void:
	var t := StackTower.new()
	var plain := StackLayer.of(&"pancake_front")
	t.drop(plain, Vector2.ZERO)
	assert_eq(t.drop(plain, Vector2(0.43, 0)).kind, &"miss")
	assert_eq(t.size(), 1)
	t.kick(0.03)
	var before := t.amp
	assert_eq(t.drop(plain, Vector2(0.04, 0.02)).kind, &"perfect")
	assert_eq(t.top(), Vector2.ZERO, "rastet ein")
	assert_lt(t.amp, before)
	t.kick(0.03)
	before = t.amp
	t.drop(StackLayer.of(&"syrup"), Vector2(0.1, 0))
	assert_lt(t.amp, before, "Sirup klebt")


func test_schwanken_legt_sich() -> void:
	var a := StackTower.new()
	var b := StackTower.new()
	for t: StackTower in [a, b]:
		for k in 8:
			t.drop(StackLayer.of(&"pancake_back"), Vector2(0.08, 0) if k % 2 else Vector2.ZERO)
		t.kick(0.04)
	for k in 60:
		a.step(1.0 / 60.0)
		b.step(1.0 / 60.0, true)
	assert_lt(b.amp, a.amp * 0.8, "festhalten beruhigt schneller")
	for k in 3000:
		a.step(1.0 / 60.0)
	assert_almost_eq(a.amp, a.rest_amp(), 0.0005)


func test_reihum_und_herzen_im_koop() -> void:
	var m := _match([1, 7])
	assert_eq(m.current(), 1)
	assert_eq(_drop(m).kind, &"perfect")
	assert_eq(m.current(), 7)
	assert_eq(_drop(m, 0.6).kind, &"miss")
	assert_eq(m.hearts_of(7), 2)
	assert_eq(m.hearts_of(1), 2, "gemeinsame Herzen")
	for k in 3:
		assert_eq(_drop(m).kind, &"perfect")
	assert_eq(m.hearts_of(1), 3, "drei Perfekte heilen")
	assert_true(m.join(9), "mittendrin mitmachen")
	for k in 3:
		_drop(m, 0.7)
	assert_true(m.over())
	assert_eq(m.score(), 4)
	assert_eq(m.losers().size(), 0)
	assert_eq(m.remains().layers.size(), 4, "der Turm bleibt stehen")


func test_duell_wer_ihn_umwirft_verliert() -> void:
	var m := _match([1, 7], StackMatch.VERSUS)
	var n := 0
	while m.playing() and n < 40:
		_drop(m, 0.15)
		n += 1
	assert_true(m.over())
	assert_eq(m.last.kind, &"fall")
	assert_eq(m.losers(), [m.last.by] as Array[int])
	assert_false(m.fallen.is_empty())
	assert_eq(m.remains(), {}, "umgefallen bleibt nichts stehen")
	m = _match([1, 7], StackMatch.VERSUS)
	while m.playing():
		_drop(m, 0.7 if m.current() == 7 else 0.0)
	assert_eq(m.losers(), [7] as Array[int], "zwei Herzen verloren")
	assert_eq(m.number, 4)


func test_ruetteln() -> void:
	var m := _match([1, 7], StackMatch.VERSUS)
	assert_false(m.shake(7), "noch kein Turm")
	for k in 4:
		_drop(m)
	m.step(m.pause, true)
	assert_false(m.shake(1), "wer dran ist, rüttelt nicht")
	assert_true(m.shake(7))
	assert_false(m.shake(7), "nur einmal")
	assert_true(m.playing())
	m = _match([1, 7], StackMatch.VERSUS)
	for k in 6:
		if m.playing():
			_drop(m, 0.115)
	while m.playing() and m.tower.falls().is_empty() and m.tower.strain(m.tower.amp + StackMatch.SHAKE).ratio < 1.0:
		_drop(m, 0.09)
	if m.playing():
		m.step(m.pause, true)
		var other: int = m.state.players[1] if m.current() == m.state.players[0] else m.state.players[0]
		assert_true(m.shake(other))
		assert_eq(m.losers(), [other] as Array[int], "wer ihn umrüttelt, verliert")


func test_teller_halten_kostet_kraft() -> void:
	var m := _match([1, 7])
	_drop(m)
	_drop(m)
	m.step(m.pause, true)
	m.hold(1, true)
	assert_false(m.holds(1), "wer dran ist, hält nicht")
	m.hold(7, true)
	assert_true(m.steady())
	var n := 0
	while m.steady() and n < 1000:
		m.step(1.0 / 60.0, true)
		n += 1
	assert_almost_eq(n / 60.0, StackMatch.STAMINA_S, 0.1)


func test_falsches_wird_abgelehnt() -> void:
	var m := _match([1, 7])
	assert_false(m.drop(7, 1, 0.5), "nicht dran")
	assert_false(m.drop(1, 2, 0.5), "falsche Nummer")
	for bad: Variant in [NAN, "x", null, 3]:
		assert_false(m.drop(1, 1, bad))
	m.step(0.5, true)
	assert_true(m.drop(1, 1, 9.0), "unmögliche Uhr: die des Hosts gilt")
	assert_almost_eq(m.last.from, StackMatch.axis(1) * m.last.from.dot(StackMatch.axis(1)), Vector2.ONE * 0.001)
	assert_false(m.drop(7, 2, 0.1), "erst nach der Pause")


func test_zeit_um_und_aussteigen() -> void:
	var m := _match([1, 7])
	m.step(StackMatch.TURN_SECONDS + 0.1, true)
	assert_eq(m.number, 1, "der Kran lässt von selbst los")
	assert_eq(m.current(), 7)
	m.leave(7)
	assert_true(m.playing())
	assert_eq(m.current(), 1)
	m.step(m.pause, true)
	m.step(StackMatch.TURN_SECONDS + 0.1, true)
	assert_eq(m.state.phase, MatchState.Phase.LOBBY, "zweimal verschlafen")
	m = _match([1, 7], StackMatch.VERSUS)
	m.leave(1)
	assert_eq(m.state.winners, [7] as Array[int])


func test_stand_fuer_spaete_gaeste() -> void:
	var m := _match([1, 7], StackMatch.VERSUS)
	for k in 5:
		_drop(m, 0.05 * k)
	m.step(m.pause + 0.7, true)
	var late := StackMatch.new()
	assert_true(late.apply_dict(bytes_to_var(var_to_bytes(m.to_dict()))))
	assert_eq(late.to_dict(), m.to_dict())
	assert_almost_eq(late.offset_at(1.3), m.offset_at(1.3), Vector2.ONE * 0.0001)
	assert_false(late.apply_dict({"match": {}, "tower": {"layers": [["pizza", 0, 0, 0]]}}))


## Spielbalance: Bots mittleren Könnens kommen auf ein paar Handvoll Lagen, gute deutlich höher.
func test_bots_bauen_verschieden_hoch() -> void:
	var mean := {}
	for skill: float in [0.3, 0.6, 0.9]:
		var sum := 0
		for game in 12:
			var m := StackMatch.new()
			m.start_bots(game * 31 + 2)
			var bot := StackBot.new(skill, game + 1)
			while m.playing():
				if m.pause > 0.0:
					m.step(m.pause, true)
				bot.plan(m)
				while m.clock < bot.release:
					m.step(minf(1.0 / 60.0, bot.release - m.clock + 0.0001), true)
				m.drop(m.current(), m.number + 1, m.clock)
			sum += m.score()
		mean[skill] = sum / 12.0
	gut.p("Lagen im Mittel: %s" % mean)
	assert_between(mean[0.3], 6.0, 18.0)
	assert_between(mean[0.6], 12.0, 34.0)
	assert_gt(mean[0.9], mean[0.6] + 4.0)
