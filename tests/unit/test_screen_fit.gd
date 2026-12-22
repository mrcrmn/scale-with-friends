extends GutTest
## Das Laptop-Display liegt Pixel auf Pixel im Fenster, in jeder Fenstergröße.

const FRAMES: Array[Vector2i] = [Vector2i(1600, 900), Vector2i(3024, 1964), Vector2i(2560, 1400), Vector2i(1367, 769), Vector2i(900, 1600)]
const FILL := 0.96


func test_passt_ins_fenster_und_behaelt_das_seitenverhaeltnis() -> void:
	for f in FRAMES:
		var s := ScreenFit.pixels(f, GaragOS.SIZE, FILL)
		assert_eq(s.x * GaragOS.SIZE.y, s.y * GaragOS.SIZE.x, "16:10 in %s" % f)
		assert_true(s.x <= f.x * FILL and s.y <= f.y * FILL, "passt in %s" % f)
		assert_true(s.x + 8 > f.x * FILL or s.y + 5 > f.y * FILL, "größtmöglich in %s" % f)


func test_winziges_fenster_ergibt_trotzdem_ein_bild() -> void:
	assert_eq(ScreenFit.pixels(Vector2i(2, 2), GaragOS.SIZE, FILL), Vector2i(8, 5))


func test_raender_liegen_auf_ganzen_pixeln() -> void:
	for f in FRAMES:
		var s := ScreenFit.pixels(f, GaragOS.SIZE, FILL)
		var edge := Vector2(f - s) * 0.5 - ScreenFit.nudge(f, s)
		assert_eq(edge, edge.round(), "Rand in %s" % f)


func test_abstand_zeigt_das_display_in_seiner_aufloesung() -> void:
	for f in FRAMES:
		var s := ScreenFit.pixels(f, GaragOS.SIZE, FILL)
		var d := ScreenFit.distance(f, s, 0.225, 30.0)
		var seen := 2.0 * d * tan(deg_to_rad(15.0))      # so viele Meter zeigt die Bildhöhe
		assert_almost_eq(0.225 / seen * f.y, float(s.y), 0.01, "Höhe in %s" % f)
