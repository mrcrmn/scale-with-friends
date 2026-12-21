extends GutTest
## Farben der 3D-Welt: aus hellen Oberflächentönen werden natürliche.


func test_weiss_wird_wandfarbe_und_bleibt_neutral() -> void:
	var c := Palette.natural(Palette.WHITE)
	assert_between(c.v, 0.8, 0.92, "keine Fläche wirft alles Licht zurück")
	assert_lt(c.s, 0.06)


func test_pastell_wird_satter_und_dunkler_im_selben_ton() -> void:
	for c: Color in [Palette.VAN, Palette.ROOF, Palette.SHOP, Palette.WOOD]:
		var n := Palette.natural(c)
		assert_gt(n.s, c.s * 1.15, c.to_html())
		assert_lt(n.v, c.v * 0.9, c.to_html())
		assert_almost_eq(n.h, c.h, 0.01, "gleicher Farbton")


func test_dunkles_bleibt_und_deckkraft_auch() -> void:
	assert_almost_eq(Palette.natural(Palette.INK).v, Palette.INK.v, 0.02)
	assert_almost_eq(Palette.natural(Palette.GLASS).a, Palette.GLASS.a, 0.001)


func test_laub_rueckt_von_mint_zu_gruen() -> void:
	var mint := Palette.GRASS_DARK
	var n := Palette.leaf(mint)
	assert_lt(n.h, mint.h - 0.03, "wärmer")
	assert_gt(n.s, mint.s * 1.35)
	assert_almost_eq(Palette.leaf(Palette.ROOF).h, Palette.ROOF.h, 0.01, "Herbstlaub und Stein behalten ihren Ton")


func test_leuchtendes_bleibt_wie_es_ist() -> void:
	assert_eq(Palette.mat(Palette.LED_GREEN, 1.0).albedo_color, Palette.LED_GREEN)
