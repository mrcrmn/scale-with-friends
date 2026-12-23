extends GutTest
## Steuerkreuz in Menüs: das nächste Ziel in der Richtung, und die Tasten der Bildschirmtastatur.


func _grid() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for y in 3:
		for x in 3:
			out.append(Rect2(x * 120, y * 60, 100, 40))
	return out


func test_nachbar_in_jeder_richtung() -> void:
	var g := _grid()
	assert_eq(PadNav.pick(g[4], Vector2i.RIGHT, g), 5)
	assert_eq(PadNav.pick(g[4], Vector2i.LEFT, g), 3)
	assert_eq(PadNav.pick(g[4], Vector2i.UP, g), 1)
	assert_eq(PadNav.pick(g[4], Vector2i.DOWN, g), 7)


func test_am_rand_bleibt_er_stehen() -> void:
	var g := _grid()
	assert_eq(PadNav.pick(g[2], Vector2i.RIGHT, g), -1)


func test_breiter_knopf_unter_zwei_schmalen() -> void:
	var g: Array[Rect2] = [Rect2(0, 0, 100, 40), Rect2(120, 0, 100, 40), Rect2(0, 60, 220, 40)]
	assert_eq(PadNav.pick(g[1], Vector2i.DOWN, g), 2)
	assert_eq(PadNav.pick(g[2], Vector2i.UP, g), 0)


func test_naeher_geht_vor_weiter_aber_gerade() -> void:
	var g: Array[Rect2] = [Rect2(0, 200, 100, 40), Rect2(60, 60, 100, 40)]
	assert_eq(PadNav.pick(Rect2(0, 0, 100, 40), Vector2i.DOWN, g), 1)


func test_was_daneben_liegt_ist_nicht_oben() -> void:
	# Hauptmenü: „Continue“ links, die Farben rechts einen Hauch höher
	var g: Array[Rect2] = [Rect2(74, 302, 466, 57), Rect2(1217, 287, 74, 72), Rect2(1220, 190, 310, 50)]
	assert_eq(PadNav.pick(g[0], Vector2i.UP, g), -1)
	assert_eq(PadNav.pick(g[0], Vector2i.RIGHT, g), 1)


func test_tastatur_waehlt_und_tippt() -> void:
	var k := PadKeys.new()
	k.start("Blob")
	assert_eq(k.letter(), "t")
	k.move(Vector2i.RIGHT)
	assert_eq(k.type(), "y")
	k.move(Vector2i.UP)
	assert_eq(k.type(), "6")
	k.move(Vector2i.UP)
	assert_eq(k.at.y, PadKeys.ROWS.size() - 1, "oben geht es unten weiter")


func test_leeres_feld_faengt_gross_an() -> void:
	var k := PadKeys.new()
	k.start("")
	assert_eq(k.type() + k.type(), "Tt")


func test_adresse_beginnt_bei_den_ziffern() -> void:
	var k := PadKeys.new()
	k.start("127.0.0.1")
	assert_eq(k.letter(), "1")
	var all := "".join(PadKeys.ROWS)
	for c in "0123456789.-abcz":
		assert_true(all.contains(c), c)


func test_alle_reihen_gleich_lang() -> void:
	for r in PadKeys.ROWS:
		assert_eq(r.length(), PadKeys.ROWS[0].length())
