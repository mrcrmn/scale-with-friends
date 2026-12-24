extends GutTest
## Tour mit Pizzen: Adressen, Wärme, Belag, Trinkgeld.

const SEC := 1.0 / 50.0          ## eine echte Sekunde in Spielstunden

var job: GigData
var run: PizzaRun


func before_each() -> void:
	job = load("res://data/gigs/pizza.tres")
	run = PizzaRun.new(&"pizza", 10.0, "Marco")
	for i in 3:
		run.add({"lot": "h%d" % i, "number": 10 + i, "name": "Nr %d" % i}, job.goods[i])


func _homes(n: int) -> Array:
	return range(n).map(func(i: int) -> Dictionary: return {"lot": "h%d" % i, "number": i, "name": "", "pos": Vector2(i * 20.0, 0)})


func test_adressen_liegen_beieinander_und_in_fahrtrichtung() -> void:
	var rng := RandomNumberGenerator.new()
	for s in 30:
		rng.seed = s
		var way := PizzaRun.pick(_homes(40), 3, Vector2(-100, 0), rng)
		var x := way.map(func(h: Dictionary) -> float: return (h.pos as Vector2).x)
		assert_eq(way.size(), 3)
		assert_true(x[0] < x[1] and x[1] < x[2], "Fahrt ohne Umweg: %s" % [x])
		assert_lt(x[2] - x[0], 20.0 * 2 * (PizzaRun.NEXT + 2), "alle in einer Gegend")


func test_adressen_auch_wenn_kaum_jemand_da_ist() -> void:
	var rng := RandomNumberGenerator.new()
	assert_eq(PizzaRun.pick(_homes(0), 3, Vector2.ZERO, rng).size(), 0)
	assert_eq(PizzaRun.pick(_homes(2), 3, Vector2.ZERO, rng).size(), 2)


func test_zuegig_gefahren_gibt_volles_trinkgeld() -> void:
	assert_eq(run.hand_out(7, 10.0), 3, "alle in einem Stapel")
	var now := 10.0 + 85.0 * SEC
	assert_almost_eq(run.tip(0, job, now), float(job.tip), 1.0, "nach 85 s noch heiß")
	assert_eq(run.mood(0, now), &"perfect")
	var r := run.deliver(0, job, now)
	assert_eq(r.pay, 90.0)
	assert_eq(int(run.orders[0].state), PizzaRun.State.DONE)
	assert_eq(run.next(), 1)
	assert_eq(run.in_stack(7), [1, 2] as Array[int], "der abgegebene Karton fehlt im Stapel")
	assert_eq(run.stack_uid(), 7)


func test_kalt_kostet_nur_die_waerme() -> void:
	run.hand_out(7, 10.0)
	var late := 10.0 + 300.0 * SEC
	assert_lt(run.temp(0, late), PizzaRun.COLD)
	assert_almost_eq(run.tip(0, job, late), job.tip * (1.0 - PizzaRun.HEAT_SHARE), 1.0)
	assert_eq(run.mood(0, late), &"cold")
	assert_eq(run.deliver(0, job, late).pay, 90.0, "der Grundlohn bleibt")


func test_an_der_theke_bleibt_sie_heiss() -> void:
	assert_eq(run.temp(2, 40.0), PizzaRun.OVEN)


func test_ruhige_fahrt_verschiebt_nichts_vollbremsung_schon() -> void:
	assert_eq(PizzaRun.slide(0.45, 60.0), 0.0, "zügig, aber ruhig")
	var brake := PizzaRun.slide(0.95, 1.6)
	assert_between(brake, 0.2, 0.6, "eine Vollbremsung sieht man, sie ruiniert nicht alles")


func test_belag_mindert_trinkgeld_nie_unter_null() -> void:
	run.hand_out(8, 10.0)
	run.spoil(8, 0.5)
	assert_almost_eq(run.tip(1, job, 10.0), job.tip * (0.6 + 0.4 * 0.5), 1.0)
	run.spoil(8, 5.0)
	assert_eq(run.neat(1), 0.0)
	assert_eq(run.mood(1, 10.0), &"messy")
	run.spoil(99, 1.0)               # fremder Karton: nichts passiert


func test_absetzen_ist_kein_sturz() -> void:
	assert_eq(PizzaRun.fall(sqrt(2.0 * 9.81 * 1.05)), 0.0, "aus Handhöhe ablegen kostet nichts")
	assert_between(PizzaRun.fall(6.5), 0.2, 0.7)
	assert_eq(PizzaRun.fall(12.0), 1.0)


func test_auf_dem_kopf_wird_es_eine_calzone() -> void:
	run.hand_out(7, 10.0)
	run.deliver(0, job, 10.0)
	assert_true(run.flip(7))
	assert_false(run.flip(7), "nur einmal")
	assert_eq(run.mood(1, 10.0), &"calzone")
	assert_eq(run.mood(2, 10.0), &"calzone", "der ganze Stapel lag auf dem Kopf")
	assert_false(run.orders[0].flipped, "die abgegebene ist längst gegessen")
	run.lost(7)
	assert_eq(run.stack_uid(), 0)
	assert_eq(run.hand_out(9, 11.0), 2, "nur was noch fehlt, wird neu gebacken")
	assert_eq(run.mood(1, 11.0), &"perfect", "neu gebacken ist wieder flach")


func test_haus_findet_seine_bestellung() -> void:
	assert_eq(run.for_lot("h1"), 1)
	assert_eq(run.for_lot("h9"), -1)
	run.hand_out(7, 10.0)
	run.deliver(1, job, 10.0)
	assert_eq(run.for_lot("h1"), -1, "schon satt")


func test_spielstand() -> void:
	run.hand_out(7, 10.0)
	run.spoil(7, 0.25)
	var again := PizzaRun.from_dict(bytes_to_var(var_to_bytes(run.to_dict())))
	assert_eq(again.to_dict(), run.to_dict())
	assert_eq(again.in_stack(7).size(), 3)


func test_texte() -> void:
	for mood: StringName in [&"perfect", &"good", &"cold", &"messy", &"calzone", &"missing"]:
		assert_gt((job.lines.get(mood, PackedStringArray()) as PackedStringArray).size(), 1, String(mood))
	for id: StringName in Stories.TABLE:
		if not Stories.get_story(id).is_empty() and not (Stories.get_story(id).people as Array).is_empty():
			assert_true(job.homes.has(id), "eigener Satz für %s" % id)
