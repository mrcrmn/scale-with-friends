extends GutTest
## Spielstand der Welt: Stände aus der Zeit vor dem Van laden weiter.

const HOME := Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.12, 10.6))


func test_neuer_stand_liest_van_und_klappen() -> void:
	var v := WorldSaver.van_from({"van": HOME, "panels": [false, true, false], "kombi": Transform3D()})
	assert_eq(v.xf, HOME)
	assert_eq(v.panels, [false, true, false])


func test_alter_stand_kennt_nur_kombi_und_heckklappe() -> void:
	var v := WorldSaver.van_from({"kombi": HOME, "trunk": false})
	assert_eq(v.xf, HOME, "der Van steht, wo der Kombi stand")
	assert_eq(v.panels, [false, false, false])
	assert_eq(WorldSaver.van_from({"kombi": HOME}).panels, [true, false, false], "ohne Angabe ist hinten offen")


func test_stand_ohne_auto() -> void:
	assert_false(WorldSaver.van_from({}).has("xf"))


func test_ladung_aus_dem_kombi_liegt_auf_dem_hoeheren_boden() -> void:
	var crate := HOME * Transform3D(Basis(), Vector3(0, 0.7, 1.4))
	var lifted := WorldSaver._lifted(crate, {"kombi": HOME})
	assert_almost_eq(lifted.origin.y - crate.origin.y, VanBody.CARGO_FLOOR - 0.48, 0.001)
	assert_eq(lifted.basis, crate.basis)
	# Neben dem Auto und in neuen Ständen bleibt alles, wo es ist
	var beside := HOME * Transform3D(Basis(), Vector3(2.0, 0.4, 1.4))
	assert_eq(WorldSaver._lifted(beside, {"kombi": HOME}), beside)
	assert_eq(WorldSaver._lifted(crate, {"van": HOME}), crate)
