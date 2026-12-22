extends GutTest
## Regeln am Billardtisch: eigene Kugeln, Schwarz zum Schluss, Fouls.

func _after(first: int, fallen: Array[int], cleared: Array[int] = []) -> PoolTable:
	var t := PoolTable.new()
	for i in cleared:
		t.down[i] = 1
	for i in fallen:
		t.down[i] = 1
	t.first_hit = first
	t.fallen = fallen
	return t


func test_seiten() -> void:
	assert_eq([0, 1, 3, 4, 6, 7].map(PoolRules.side_of), [-1, 0, 0, 1, 1, -1])
	var t := PoolTable.new()
	assert_eq(PoolRules.targets(t, 0), [1, 2, 3] as Array[int])
	assert_eq(PoolRules.targets(t, 1), [4, 5, 6] as Array[int])
	for i in [4, 5, 6]:
		t.down[i] = 1
	assert_eq(PoolRules.targets(t, 1), [7] as Array[int], "danach die schwarze")


func test_eigene_versenkt_noch_einmal() -> void:
	var r := PoolRules.judge(_after(2, [2]), 0, [1, 2, 3])
	assert_eq(r.kind, PoolRules.GOOD)
	assert_true(r.again)
	assert_false(r.foul)
	assert_eq(r.winner, -1)


func test_nichts_oder_fremde_versenkt_wechselt() -> void:
	assert_eq(PoolRules.judge(_after(1, []), 0, [1, 2, 3]).kind, PoolRules.MISS)
	var r := PoolRules.judge(_after(1, [5]), 0, [1, 2, 3])
	assert_false(r.again)
	assert_false(r.foul)


func test_fouls() -> void:
	assert_eq(PoolRules.judge(_after(1, [0, 1]), 0, [1, 2, 3]).kind, PoolRules.SCRATCH)
	assert_eq(PoolRules.judge(_after(4, []), 0, [1, 2, 3]).kind, PoolRules.WRONG)
	assert_eq(PoolRules.judge(_after(7, []), 0, [1, 2, 3]).kind, PoolRules.WRONG, "Schwarz zu früh angespielt")
	assert_eq(PoolRules.judge(_after(-1, []), 0, [1, 2, 3]).kind, PoolRules.AIR)
	for r: Dictionary in [PoolRules.judge(_after(1, [0, 1]), 0, [1, 2, 3]), PoolRules.judge(_after(4, [1]), 0, [1, 2, 3])]:
		assert_true(r.foul)
		assert_false(r.again)


func test_schwarz() -> void:
	var clean := PoolRules.judge(_after(7, [7], [1, 2, 3]), 0, [7])
	assert_eq(clean.kind, PoolRules.WON)
	assert_eq(clean.winner, 0)
	var early := PoolRules.judge(_after(1, [7]), 0, [1, 2, 3])
	assert_eq(early.kind, PoolRules.EARLY)
	assert_eq(early.winner, 1)
	var with_last := PoolRules.judge(_after(3, [3, 7], [1, 2]), 0, [3])
	assert_eq(with_last.winner, 1, "letzte eigene und Schwarz in einem Stoß ist zu früh")
	var scratch := PoolRules.judge(_after(7, [7, 0], [1, 2, 3]), 0, [7])
	assert_eq(scratch.winner, 1, "Schwarz mit Weißer verliert")
