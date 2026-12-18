extends GutTest

var s: ScrollStepper


func before_each() -> void:
	s = ScrollStepper.new()


func test_eine_raststufe_ist_ein_schritt() -> void:
	assert_eq(s.feed(1, 1.0, 0.0), 1)
	assert_eq(s.feed(-1, 1.0, 0.5), -1)


func test_unbekannter_faktor_zaehlt_als_eins() -> void:
	assert_eq(s.feed(1, 0.0, 0.0), 1)


func test_trackpad_geste_springt_nicht_durch() -> void:
	# 40 kleine Ereignisse in 0,4 s (wie ein Trackpad-Wisch)
	var steps := 0
	for i in 40:
		steps += absi(s.feed(1, 0.4, i * 0.01))
	assert_lte(steps, 3, "höchstens ein Schritt je Sperrzeit")
	assert_gt(steps, 0)


func test_kleine_ereignisse_summieren_sich() -> void:
	assert_eq(s.feed(1, 0.4, 0.0), 0)
	assert_eq(s.feed(1, 0.4, 0.05), 0)
	assert_eq(s.feed(1, 0.4, 0.1), 1)


func test_richtungswechsel_setzt_summe_zurueck() -> void:
	assert_eq(s.feed(1, 0.6, 0.0), 0)
	assert_eq(s.feed(-1, 0.6, 0.05), 0)
	assert_eq(s.feed(-1, 0.6, 0.1), -1)


func test_pause_setzt_summe_zurueck() -> void:
	assert_eq(s.feed(1, 0.6, 0.0), 0)
	assert_eq(s.feed(1, 0.6, 1.0), 0)


func test_schnelles_drehen_bleibt_zaehlbar() -> void:
	# Raststufen im Abstand von 0,2 s ergeben je einen Schritt
	var steps := 0
	for i in 5:
		steps += s.feed(1, 1.0, i * 0.2)
	assert_eq(steps, 5)
