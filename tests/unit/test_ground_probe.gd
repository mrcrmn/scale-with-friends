extends GutTest
## Höhe zwischen den Rasterpunkten des Geländes.


func test_ecken_und_kanten_stimmen() -> void:
	for corner: Array in [[0.0, 0.0, 1.0], [1.0, 0.0, 2.0], [0.0, 1.0, 4.0], [1.0, 1.0, 3.0]]:
		assert_almost_eq(GroundProbe.in_cell(1.0, 2.0, 4.0, 3.0, corner[0], corner[1]), float(corner[2]), 0.0001)
	assert_almost_eq(GroundProbe.in_cell(1.0, 2.0, 4.0, 3.0, 0.5, 0.0), 1.5, 0.0001)
	assert_almost_eq(GroundProbe.in_cell(1.0, 2.0, 4.0, 3.0, 1.0, 0.25), 2.25, 0.0001)


func test_ebene_bleibt_eben() -> void:
	for x: float in [0.1, 0.5, 0.8]:
		for z: float in [0.2, 0.5, 0.9]:
			assert_almost_eq(GroundProbe.in_cell(1.0, 1.4, 0.7, 1.1, x, z), 1.0 + 0.4 * x - 0.3 * z, 0.0001)


## Nie unter einer der beiden Faltungen, sonst ragt der Hang durch Gehwege.
func test_liegt_auf_der_hoeheren_faltung() -> void:
	assert_almost_eq(GroundProbe.in_cell(1.0, 0.0, 0.0, 1.0, 0.5, 0.5), 1.0, 0.0001)
	assert_almost_eq(GroundProbe.in_cell(0.0, 1.0, 1.0, 0.0, 0.5, 0.5), 1.0, 0.0001)
	for i in 200:
		var c := [randf(), randf(), randf(), randf()]
		var x := randf()
		var z := randf()
		var flat := lerpf(lerpf(c[0], c[1], x), lerpf(c[2], c[3], x), z)
		assert_true(GroundProbe.in_cell(c[0], c[1], c[2], c[3], x, z) >= flat - 0.0001)
