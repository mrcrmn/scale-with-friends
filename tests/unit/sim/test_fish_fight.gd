extends GutTest
## Drill und Ablauf an der Rute: Jeder Fisch ist zu schaffen, seltene sind schwerer, stumpfes Kurbeln reißt.

const DT := 1.0 / 60.0


func _rate(f: FishData, skill: float, n := 40) -> Array:
	var ok := 0
	var time := 0.0
	for i in n:
		var r := FishBot.play(f, 12.0, skill, 1000 + i * 17)
		ok += int(r.result == FishFight.Result.LANDED)
		time += r.time / n
	return [ok / float(n), time]


func test_jeder_fisch_ist_zu_schaffen_und_seltene_sind_schwerer() -> void:
	var by_tier := {}
	for f: FishData in FishBook.fish():
		var good := _rate(f, 0.9)
		var weak := _rate(f, 0.3)
		gut.p("%-18s %-9s gut %3d %% in %4.1f s, Anfänger %3d %% in %4.1f s" % [f.id, FishRarity.title(f.rarity), good[0] * 100, good[1], weak[0] * 100, weak[1]])
		assert_gt(good[0], 0.75, "%s ist mit Übung fast sicher" % f.id)
		assert_between(good[1], 3.0, 45.0, "%s dauert nicht ewig" % f.id)
		by_tier[f.rarity] = float(by_tier.get(f.rarity, 0.0)) + weak[0] / FishBook.fish().filter(func(o: FishData) -> bool: return o.rarity == f.rarity).size()
	assert_gt(by_tier[FishRarity.Tier.COMMON], 0.9, "Common schafft jeder")
	assert_gt(by_tier[FishRarity.Tier.RARE], 0.45, "Rare schafft auch ein Anfänger öfter")
	assert_lt(by_tier[FishRarity.Tier.LEGENDARY], by_tier[FishRarity.Tier.COMMON], "Legendary ist schwerer")
	assert_gt(by_tier[FishRarity.Tier.LEGENDARY], 0.1, "aber nie aussichtslos")


func test_nur_kurbeln_reisst_bei_starken_fischen() -> void:
	for id: StringName in [&"phishing_pike", &"password_swordfish", &"the_whale"]:
		var snapped := 0
		for i in 20:
			var f := FishFight.new(FishBook.find(id), 12.0, i)
			while not f.over() and f.time < 90.0:
				f.step(DT, true, 0.0)
			snapped += int(f.result == FishFight.Result.SNAPPED)
		assert_gt(snapped, 14, "%s reißt sich los" % id)


func test_nichts_tun_verliert_den_fisch() -> void:
	for id: StringName in [&"cache_cod", &"spam_salmon", &"the_whale"]:
		var f := FishFight.new(FishBook.find(id), 12.0, 3)
		while not f.over() and f.time < 60.0:
			f.step(DT, false, 0.0)
		assert_ne(f.result, FishFight.Result.NONE, "%s hängt nicht ewig" % id)
		assert_ne(f.result, FishFight.Result.LANDED)


func test_gegenhalten_senkt_die_spannung() -> void:
	var pike := FishBook.find(&"phishing_pike")
	var with := FishFight.new(pike, 14.0, 5)
	var against := FishFight.new(pike, 14.0, 5)
	var a := 0.0
	var b := 0.0
	for i in 240:
		with.step(DT, false, signf(with.side))
		against.step(DT, false, -signf(against.side))
		a += with.tension
		b += against.tension
	assert_lt(b, a * 0.8)


func _angler_with(id: StringName) -> Angler:
	var a := Angler.new()
	a.step(DT, true)
	a.step(0.6, true)
	assert_eq(a.phase, Angler.Phase.WINDUP)
	assert_has(a.step(DT, false), &"cast")
	a.fly(12.0, true)
	for i in 120:
		a.step(DT, false)
	assert_eq(a.phase, Angler.Phase.WAIT)
	a.expect(FishBook.find(id), 2.0, 3.0, 7)
	return a


func test_ablauf_bis_zum_fang() -> void:
	var a := _angler_with(&"cache_cod")
	var seen := {}
	var bot := FishBot.new(0.9, 3)
	for i in 60 * 60:
		var k := bot.step(DT, a)
		for e in a.step(DT, k.held, k.lean, 12.0, k.net):
			seen[e] = true
		if seen.has(&"landed"):
			break
	for e: StringName in [&"bite", &"hooked", &"landed"]:
		assert_has(seen, e)


func test_wer_schlaeft_verpasst_den_biss() -> void:
	var a := _angler_with(&"cache_cod")
	var seen := {}
	for i in 60 * 8:
		for e in a.step(DT, false):
			seen[e] = true
	assert_has(seen, &"missed")
	assert_true(a.idle())


func test_halten_holt_die_leere_schnur_ein() -> void:
	var a := _angler_with(&"cache_cod")
	var seen := {}
	for i in 50:
		for e in a.step(DT, true):
			seen[e] = true
	assert_has(seen, &"reeled")
	assert_true(a.idle())


func test_wurf_an_land_kommt_zurueck() -> void:
	var a := Angler.new()
	a.step(DT, true)
	a.step(DT, false)
	a.fly(8.0, false)
	var seen := {}
	for i in 120:
		for e in a.step(DT, false):
			seen[e] = true
	assert_has(seen, &"dry")
	assert_true(a.idle())


func test_grosse_muessen_in_den_kescher() -> void:
	var a := _angler_with(&"password_swordfish")
	a.phase = Angler.Phase.FIGHT
	a.fight = FishFight.new(a.fish, 5.0, 1)
	a.fight.result = FishFight.Result.LANDED
	assert_has(a.step(DT, false), &"net")
	assert_eq(a.phase, Angler.Phase.NET)
	assert_false(a.calm)
	assert_has(a.step(DT, false, 0.0, 2.0, true), &"net_miss", "solange er zappelt, geht der Kescher daneben")
	assert_eq(a.phase, Angler.Phase.FIGHT, "dann geht der Drill weiter")
	a.fight.result = FishFight.Result.LANDED
	a.step(DT, false)
	var done := false
	for i in 60 * 5:
		if a.calm:
			done = a.step(DT, false, 0.0, 2.0, true).has(&"landed")
			break
		a.step(DT, false)
	assert_true(done, "im ruhigen Augenblick klappt es")


func test_gleicher_startwert_gleicher_drill() -> void:
	var f := FishBook.find(&"spam_salmon")
	assert_eq(FishBot.play(f, 12.0, 0.6, 42), FishBot.play(f, 12.0, 0.6, 42))
