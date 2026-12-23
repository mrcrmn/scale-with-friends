extends GutTest
## Bot am Billardtisch: trifft, was frei liegt, und spielt eine Partie zu Ende.

func _think(t: PoolTable, side: int, skill: float, start_seed := 1, opening := false) -> PoolBot:
	var bot := PoolBot.new(t, side, skill, start_seed, opening)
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


func test_neun_ueber_die_kleinste() -> void:
	# Die 2 liegt frei, dran ist aber die 1
	var t := PoolTable.new()
	t.rack(PoolTable.NINE)
	for i in range(3, 9):
		t.down[i] = 1
	t.pos[9] = Vector2(-0.9, 0.0)
	t.pos[2] = Vector2(-0.75, -0.3)
	t.pos[1] = Vector2(0.75, 0.3)
	t.pos[0] = Vector2(0.2, 0.0)
	var bot := _think(t, 1, 1.0)
	t.strike(bot.angle, bot.power)
	t.settle()
	assert_eq(t.first_hit, 1)
	assert_true(PoolRules.judge(t, 1, [1]).again)


func test_partie_zwischen_bots_endet(kind: StringName = use_parameters(PoolTable.GAMES)) -> void:
	var m := PoolMatch.new()
	assert_true(m.choose(kind))
	m.start_bots()
	assert_eq(m.table.game, kind)
	var shots := 0
	var fouls := 0
	while m.playing() and shots < 160:
		var bot := _think(m.table, m.side_of(m.current()), 0.75, shots, shots == 0)
		assert_true(m.shoot(m.current(), m.shot + 1, bot.angle, bot.power))
		while m.rolling:
			m.step(0.1, true)
		fouls += int(bool(m.verdict.foul))
		m.step(1.0, true)
		shots += 1
	assert_true(m.over(), "nach %d Stößen entschieden" % shots)
	gut.p("%s: %d Stöße, %d Fouls, Sieger %s (%s)" % [kind, shots, fouls, m.match_state.winners, m.verdict.kind])
