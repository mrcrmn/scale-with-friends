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


func test_vier_funde_zu_beginn_offen() -> void:
	assert_eq(log.sites.size(), 4)
	assert_eq(log.open_sites().size(), 4)
	assert_eq(log.sites.filter(func(s: Dictionary) -> bool: return FindPlan.is_dig(s.id)).size(), 3, "drei Grabstellen, ein Rack")
	assert_eq([FindLog.tool_for(&"tree"), FindLog.tool_for(&"rack")], [&"shovel", &"screwdriver"])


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
	assert_eq(log.open_sites().size(), 3)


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
	assert_eq(old.open_sites().size(), 4)
	old.begin(plan, 77, {"seed": 3, "sites": {"tree": "kaputt", "gestrichen": [1, true]}})
	assert_eq(old.open_sites().size(), 4, "Unbekanntes und Kaputtes stört nicht")


func test_gast_sieht_den_stand_des_hosts() -> void:
	log.work(&"hill", 1, 0.0)
	var guest := FindLog.new()
	guest.apply_snapshot(bytes_to_var(var_to_bytes(log.snapshot())))
	assert_eq(guest.sites, log.sites)
	assert_eq(guest.shovels, log.shovels)
	guest.apply_snapshot(null)
	assert_eq(guest.sites.size(), 4, "fehlende Angaben ändern nichts")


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
