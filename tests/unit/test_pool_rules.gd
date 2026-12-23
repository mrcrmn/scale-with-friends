extends GutTest
## Regeln am Billardtisch: eigene Kugeln, Schwarz zum Schluss, Fouls.

func _after(first: int, fallen: Array[int], cleared: Array[int] = [], kind := PoolTable.SHORT, solids := -1) -> PoolTable:
	var t := PoolTable.new()
	t.rack(kind)
	t.solids = solids
	for i in cleared:
		t.down[i] = 1
	for i in fallen:
		t.down[i] = 1
	t.first_hit = first
	t.fallen = fallen
	return t


func test_seiten() -> void:
	var t := PoolTable.new()
	assert_eq([0, 1, 3, 4, 6, 7].map(func(i: int) -> int: return PoolRules.side_of(t, i)), [-1, 0, 0, 1, 1, -1])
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


# --- 8-Ball ---------------------------------------------------------------------------------------

const EIGHT := PoolTable.EIGHT
const NINE := PoolTable.NINE


func test_acht_offener_tisch() -> void:
	var t := _after(-1, [], [], EIGHT)
	var all := PoolRules.targets(t, 0)
	assert_eq(all.size(), 14)
	assert_false(8 in all, "nur die 8 darf niemand anspielen")
	assert_eq(PoolRules.left(t, 0).size(), 0, "noch gehört niemandem etwas")
	var on_break := PoolRules.judge(_after(1, [11], [], EIGHT), 0, all, true)
	assert_eq(on_break.kind, PoolRules.GOOD)
	assert_eq(on_break.solids, -1, "nach dem Anstoß bleibt der Tisch offen")
	assert_eq(PoolRules.judge(_after(1, [3], [], EIGHT), 1, all).solids, 1, "Seite 1 hat die Vollen")
	assert_eq(PoolRules.judge(_after(1, [12], [], EIGHT), 1, all).solids, 0, "Seite 1 hat die Halben")
	assert_eq(PoolRules.judge(_after(1, [12, 3], [], EIGHT), 0, all).solids, 1, "die erste entscheidet")
	assert_eq(PoolRules.judge(_after(1, [3, 0], [], EIGHT), 0, all).solids, -1, "mit Foul bekommt niemand etwas")
	assert_eq(PoolRules.judge(_after(8, [], [], EIGHT), 0, all).kind, PoolRules.WRONG)


func test_acht_volle_und_halbe() -> void:
	var t := _after(-1, [], [], EIGHT, 1)
	assert_eq(PoolRules.targets(t, 1), [1, 2, 3, 4, 5, 6, 7] as Array[int])
	assert_eq(PoolRules.targets(t, 0), [9, 10, 11, 12, 13, 14, 15] as Array[int])
	assert_eq([PoolRules.side_of(t, 4), PoolRules.side_of(t, 8), PoolRules.side_of(t, 15)], [1, -1, 0])
	assert_true(PoolRules.judge(_after(9, [10], [], EIGHT, 1), 0, PoolRules.targets(t, 0)).again)
	var other := PoolRules.judge(_after(9, [2], [], EIGHT, 1), 0, PoolRules.targets(t, 0))
	assert_eq([other.kind, other.foul, other.solids], [PoolRules.MISS, false, -1])
	assert_true(PoolRules.judge(_after(2, [], [], EIGHT, 1), 0, PoolRules.targets(t, 0)).foul)


func test_acht_die_schwarze() -> void:
	var solids: Array[int] = [1, 2, 3, 4, 5, 6, 7]
	assert_eq(PoolRules.targets(_after(-1, [], solids, EIGHT, 0), 0), [8] as Array[int])
	var clean := PoolRules.judge(_after(8, [8], solids, EIGHT, 0), 0, [8])
	assert_eq([clean.kind, clean.winner], [PoolRules.WON, 0])
	var early := PoolRules.judge(_after(1, [8], [], EIGHT, 0), 0, solids)
	assert_eq([early.kind, early.winner], [PoolRules.EARLY, 1])
	var scratch := PoolRules.judge(_after(8, [8, 0], solids, EIGHT, 0), 0, [8])
	assert_eq([scratch.kind, scratch.winner], [PoolRules.EARLY, 1])
	# Beim Anstoß kommt sie zurück, statt die Partie zu entscheiden
	var all := PoolRules.targets(_after(-1, [], [], EIGHT), 0)
	var lucky := PoolRules.judge(_after(1, [8], [], EIGHT), 0, all, true)
	assert_eq([lucky.winner, lucky.back, lucky.again], [-1, [8], true])
	var foul := PoolRules.judge(_after(1, [8, 0], [], EIGHT), 0, all, true)
	assert_eq([foul.winner, foul.back, foul.again, foul.foul], [-1, [8], false, true])


# --- 9-Ball ---------------------------------------------------------------------------------------

func test_neun_die_kleinste_zuerst() -> void:
	assert_eq(PoolRules.targets(_after(-1, [], [], NINE), 0), [1] as Array[int])
	assert_eq(PoolRules.targets(_after(-1, [], [1, 2, 4], NINE), 1), [3] as Array[int], "für beide Seiten dieselbe")
	assert_eq(PoolRules.targets(_after(-1, [], [1, 2, 3, 4, 5, 6, 7, 8], NINE), 0), [9] as Array[int])
	assert_true(PoolRules.judge(_after(3, [7], [1, 2], NINE), 0, [3]).again, "fallen darf jede")
	assert_eq(PoolRules.judge(_after(3, [], [1, 2], NINE), 0, [3]).kind, PoolRules.MISS)
	assert_eq(PoolRules.judge(_after(4, [4], [1, 2], NINE), 0, [3]).kind, PoolRules.WRONG)


func test_neun_gewinnt_auch_ueber_eine_andere() -> void:
	for opening: bool in [true, false]:
		var r := PoolRules.judge(_after(1, [9], [], NINE), 1, [1], opening)
		assert_eq([r.kind, r.winner], [PoolRules.WON, 1])
	for r: Dictionary in [PoolRules.judge(_after(1, [9, 0], [], NINE), 1, [1]), PoolRules.judge(_after(2, [9], [], NINE), 1, [1])]:
		assert_eq([r.winner, r.back, r.foul], [-1, [9], true], "mit Foul kommt die 9 zurück")
