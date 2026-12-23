extends GutTest
## Regeln der Schatzsuche: Stiche zählen von allen zusammen, jeder Fund wird genau einmal geholt, Spielstand
## und Gast sehen dasselbe.

var plan: FindPlan
var log: FindLog


func before_all() -> void:
	var town := TownPlan.new(ValleyLayout.new())
	plan = FindPlan.new(DecorSpots.new(town, NaturePlan.new(town.layout, town)))


func before_each() -> void:
	log = FindLog.new()
	log.begin(plan, 5)


func test_acht_funde_zu_beginn_offen() -> void:
	assert_eq(log.sites.size(), 8)
	assert_eq(log.open_sites().size(), 8)
	assert_eq(log.sites.filter(func(s: Dictionary) -> bool: return FindPlan.is_dig(s.id)).size(), 3, "drei Grabstellen")
	assert_eq([FindLog.tool_for(&"tree"), FindLog.tool_for(&"rack"), FindLog.tool_for(&"van")], [&"shovel", &"screwdriver", &"cutter"])
	for id: StringName in [&"sunk", &"safe", &"beep"]:
		assert_eq(FindLog.tool_for(id), &"", "%s geht mit bloßen Händen" % id)


## Jede Zahl des Tresors verrät ein anderer Bewohner; ohne sie dreht sich nichts.
func test_tresor_braucht_die_zahlen() -> void:
	assert_false(log.work(&"safe", 1, 0.0), "niemand kennt eine Zahl")
	assert_true(log.learn(2))
	assert_false(log.learn(2), "dieselbe Zahl zählt nur einmal")
	assert_false(log.learn(FindLog.DIGITS), "mehr Bewohner gibt es nicht")
	assert_true(log.work(&"safe", 1, 1.0), "die Reihenfolge ist egal")
	assert_false(log.work(&"safe", 1, 2.0), "die zweite Zahl fehlt noch")
	log.learn(0)
	log.learn(1)
	assert_eq(log.known_count(), FindLog.DIGITS)
	assert_true(log.work(&"safe", 1, 3.0))
	assert_false(log.take(&"safe"))
	assert_true(log.work(&"safe", 2, 3.0))
	assert_true(log.take(&"safe"))
	for i in FindLog.DIGITS:
		assert_between(log.digit(i), 1, 9)
		assert_eq(log.digit(i), log.digit(i), "gleicher Seed, gleiche Zahl")


func test_zahlen_ueberstehen_speichern_und_beitreten() -> void:
	log.learn(1)
	log.work(&"safe", 1, 0.0)
	var again := FindLog.new()
	again.begin(plan, 999, JSON.parse_string(JSON.stringify(log.to_save())))
	assert_eq([again.known, again.digit(1), int(again.site(&"safe").stage)], [log.known, log.digit(1), 1])
	var guest := FindLog.new()
	guest.apply_snapshot(bytes_to_var(var_to_bytes(log.snapshot())))
	assert_eq([guest.known, guest.digit(1)], [log.known, log.digit(1)])


## Spielstand von vor der zweiten Runde: vier Stellen, zwei davon schon leer.
func test_alter_stand_behaelt_seine_stellen_und_bekommt_neue() -> void:
	var before := {"seed": 5, "shovels": 2, "sites": {"tree": [8, true], "lake": [3, false], "hill": [0, false], "rack": [4, true]}}
	var old := FindLog.new()
	old.begin(plan, 1, before)
	assert_true(old.site(&"tree").taken and old.site(&"rack").taken)
	assert_eq(int(old.site(&"lake").stage), 3)
	assert_eq(old.open_sites().size(), 6, "zwei alte und vier neue")
	assert_eq(old.known, 0)
	for id: StringName in [&"tree", &"lake", &"hill", &"rack"]:
		assert_eq(old.site(id).pos, log.site(id).pos)


func test_zwei_graben_doppelt_so_schnell() -> void:
	var t := 0.0
	var solo := 0
	while log.work(&"tree", 1, t):
		solo += 1
		t += DigSwing.TIME
	assert_eq(solo, FindLog.STABS)
	assert_almost_eq(t, FindLog.STABS * DigSwing.TIME, 0.01)
	var both := 0.0
	while not log.ready_to_open(&"lake"):
		log.work(&"lake", 1, 100.0 + both)
		log.work(&"lake", 2, 100.0 + both + 0.02)
		both += DigSwing.TIME
	assert_almost_eq(both, t * 0.5, 0.01, "zu zweit halb so lang")
	assert_eq(int(log.site(&"lake").stage), FindLog.STABS, "nie darüber hinaus")


func test_zu_schnelle_stiche_zaehlen_nicht() -> void:
	assert_true(log.work(&"hill", 3, 1.0))
	assert_false(log.work(&"hill", 3, 1.1), "schneller als eine Schaufel schwingt")
	assert_true(log.work(&"hill", 3, 1.0 + DigSwing.TIME - 0.05), "etwas Netzruckeln ist erlaubt")
	assert_false(log.work(&"nirgends", 3, 9.0))


func test_nur_der_erste_bekommt_den_fund() -> void:
	assert_false(log.take(&"rack"), "erst schrauben")
	for i in FindLog.SCREWS:
		log.work(&"rack", 1, i)
	assert_true(log.take(&"rack"))
	assert_false(log.take(&"rack"), "der Zweite geht leer aus")
	assert_false(log.work(&"rack", 2, 50.0))
	assert_eq(log.open_sites().size(), 7)


func test_spielstand_behaelt_alles() -> void:
	log.work(&"tree", 1, 0.0)
	for i in FindLog.STABS:
		log.work(&"lake", 1, 10.0 + i)
	log.take(&"lake")
	log.take_shovel()
	var saved: Variant = JSON.parse_string(JSON.stringify(log.to_save()))
	var again := FindLog.new()
	again.begin(plan, 999, saved)
	assert_eq(again.sites, log.sites)
	assert_eq(again.shovels, FindLog.SHOVELS - 1)
	assert_false(again.take(&"lake"), "auch nach dem Laden kein zweites Mal")


func test_alter_spielstand_bekommt_funde() -> void:
	var old := FindLog.new()
	old.begin(plan, 77, null)
	assert_eq(old.open_sites().size(), 8)
	old.begin(plan, 77, {"seed": 3, "sites": {"tree": "kaputt", "gestrichen": [1, true]}})
	assert_eq(old.open_sites().size(), 8, "Unbekanntes und Kaputtes stört nicht")


func test_gast_sieht_den_stand_des_hosts() -> void:
	log.work(&"hill", 1, 0.0)
	var guest := FindLog.new()
	guest.apply_snapshot(bytes_to_var(var_to_bytes(log.snapshot())))
	assert_eq(guest.sites, log.sites)
	assert_eq(guest.shovels, log.shovels)
	guest.apply_snapshot(null)
	assert_eq(guest.sites.size(), 8, "fehlende Angaben ändern nichts")


func test_schaufeln_im_staender() -> void:
	assert_false(log.return_shovel(), "voll")
	for i in FindLog.SHOVELS:
		assert_true(log.take_shovel())
	assert_false(log.take_shovel(), "leer")
	assert_true(log.new_day(), "am nächsten Morgen steht wieder eine da")
	assert_eq(log.shovels, 1)
	assert_false(log.new_day())


func test_stich_hat_genau_einen_treffer_und_endet_in_ruhe() -> void:
	var swing := DigSwing.new()
	assert_false(swing.busy())
	swing.start()
	var hits := 0
	for i in 60:
		hits += 1 if swing.step(1.0 / 60.0) else 0
		if swing.busy():
			assert_lt(swing.in_view().origin.distance_to(DigSwing.VIEW_AT), 0.45)
	assert_eq(hits, 1)
	assert_eq(swing.in_view(), Transform3D(Basis(), DigSwing.VIEW_AT))
	assert_eq(swing.at_body().origin, DigSwing.BODY_AT)
