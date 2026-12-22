extends GutTest
## Oberflächenstruktur und Gebrauchsspuren: Daten vollständig, Farben bleiben gleich, Decals sitzen richtig herum.


func _ids() -> Array:
	var out := {}
	for table: Dictionary in [ModelLib.SURFACES, Kit.SURFACES]:
		for key: String in table:
			out[table[key]] = true
	return out.keys()


func test_jede_struktur_hat_bilder_und_daten() -> void:
	for id: StringName in _ids():
		var s := load("res://data/finishes/%s.tres" % id) as SurfaceData
		assert_not_null(s, "%s" % id)
		assert_eq(s.id, id)
		assert_not_null(s.albedo, "%s Helligkeit" % id)
		assert_not_null(s.normal, "%s Normalen" % id)
		assert_between(s.mean, 0.6, 1.0, "%s bleibt dezent" % id)


func test_die_farbe_bleibt_im_mittel_gleich() -> void:
	for id: StringName in _ids():
		var s := load("res://data/finishes/%s.tres" % id) as SurfaceData
		var plain := Palette.mat(Palette.WOOD)
		var before := plain.albedo_color.srgb_to_linear()
		var after := s.dress(plain).albedo_color.srgb_to_linear()
		assert_almost_eq(after.g * s.mean, before.g, 0.01, "%s" % id)
		assert_almost_eq(after.r / after.b, before.r / before.b, 0.05, "%s behält den Farbton" % id)


func test_das_gemeinsame_material_bleibt_glatt() -> void:
	var wood := ModelLib.material("wood")
	assert_not_null(wood.albedo_texture, "Holz hat Struktur")
	assert_null(Palette.mat(Palette.WOOD).albedo_texture, "Palette liefert weiter die reine Farbe")
	assert_null(ModelLib.material("glass").albedo_texture, "Glas bleibt glatt")
	assert_null((Kit.material("tint") as StandardMaterial3D).albedo_texture, "Deko teilt sich das Material: kein Putz")
	assert_not_null((Kit.facade("tint") as StandardMaterial3D).albedo_texture, "Häuser haben Putz")


func test_spuren_der_garage_haben_bilder() -> void:
	for e: Array in Garage.WEAR:
		assert_true(ResourceLoader.exists(Wear.DIR % e[0]), "%s" % e[0])
		assert_almost_eq((e[2] as Vector3).length(), 1.0, 0.001)


func test_decals_stehen_an_waenden_aufrecht() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	for normal: Vector3 in [Vector3.BACK, Vector3.FORWARD, Vector3.LEFT, Vector3.RIGHT]:
		var d := Wear.add(root, &"drips", Vector3.ZERO, normal, Vector2(1, 2))
		assert_true(d.basis.y.is_equal_approx(normal), "projiziert in die Wand")
		assert_true(d.basis.z.is_equal_approx(Vector3.DOWN), "Unterkante unten")
		assert_almost_eq(d.basis.determinant(), 1.0, 0.001, "nicht gespiegelt")
