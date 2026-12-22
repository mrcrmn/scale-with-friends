extends GutTest
## Vorfahrt-Intro: Kamera und Van müssen auf derselben Zeit laufen, und der Ablauf braucht Platz
## zum Aussteigen, bevor der Spieler übernimmt.

const TICK := 1.0 / 120.0


func test_bildzeit_liegt_zwischen_den_letzten_beiden_takten() -> void:
	assert_almost_eq(Intro.shown_time(2.0, 1.0, TICK), 2.0, 1e-6, "genau auf dem Takt")
	assert_almost_eq(Intro.shown_time(2.0, 0.0, TICK), 2.0 - TICK, 1e-6, "gerade erst begonnen")
	assert_almost_eq(Intro.shown_time(0.0, 0.0, TICK), 0.0, 1e-6, "nie vor dem Anfang")


## 50 Bilder gegen 120 Takte: Der Schritt von Bild zu Bild bleibt trotzdem immer gleich lang.
func test_bildzeit_laeuft_gleichmaessig() -> void:
	var last := -1.0
	for i in range(5, 200):
		var now := i / 50.0
		var ticks := floorf(now / TICK + 1e-6)
		var shown := Intro.shown_time(ticks * TICK, now / TICK - ticks, TICK)
		if last >= 0.0:
			assert_almost_eq(shown - last, 0.02, 1e-4)
		last = shown


func test_blob_steigt_aus_bevor_der_spieler_uebernimmt() -> void:
	assert_gt(Intro.OUT_AT, 0.3, "erst wenn der Van steht")
	assert_gt(Intro.HOLD - Intro.OUT_AT, 1.0, "man sieht den Blob noch neben dem Van")
