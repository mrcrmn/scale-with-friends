extends GutTest
## Bot am Billardtisch: trifft, was frei liegt, und spielt eine Partie zu Ende.

func _think(t: PoolTable, side: int, skill: float, start_seed := 1) -> PoolBot:
	var bot := PoolBot.new(t, side, skill, start_seed)
	var n := 0
	while not bot.think(60) and n < 4000:
		n += 1
	assert_true(bot.done)
	return bot


func test_versenkt_eine_freie_kugel() -> void:
	var t := PoolTable.new()
	t.pos[1] = Vector2(0.75, 0.3)
	t.pos[0] = Vector2(0.2, 0.0)
	var bot := _think(t, 0, 1.0)
	t.strike(bot.angle, bot.power)
	t.settle()
	assert_true(PoolRules.judge(t, 0, [1, 2, 3]).again, "eigene Kugel fällt")


func test_denken_veraendert_den_tisch_nicht() -> void:
	var t := PoolTable.new()
	var before := t.to_dict()
	_think(t, 1, 0.5)
	assert_eq(t.to_dict(), before)


func test_partie_zwischen_bots_endet() -> void:
	var m := PoolMatch.new()
	m.start_bots()
	var shots := 0
	var fouls := 0
	while m.playing() and shots < 120:
		var bot := _think(m.table, m.side_of(m.current()), 0.75, shots)
		assert_true(m.shoot(m.current(), m.shot + 1, bot.angle, bot.power))
		while m.rolling:
			m.step(0.1, true)
		fouls += int(bool(m.verdict.foul))
		m.step(1.0, true)
		shots += 1
	assert_true(m.over(), "nach %d Stößen entschieden" % shots)
	gut.p("%d Stöße, %d Fouls, Sieger %s (%s)" % [shots, fouls, m.match_state.winners, m.verdict.kind])
