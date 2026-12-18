extends GutTest
## Welche Steckdosenleiste versorgt ein Gerät?

const STRIPS := [
	{"pos": Vector3(2, 0, -3.5), "circuit": 0},
	{"pos": Vector3(-2.6, 0, 0.6), "circuit": 1},
	{"pos": Vector3(3.2, 0, 2.6), "circuit": 2},
]


func test_naechste_leiste_gewinnt() -> void:
	assert_eq(PowerStrips.nearest_circuit(Vector3(2.4, 0, -3.0), STRIPS), 0)
	assert_eq(PowerStrips.nearest_circuit(Vector3(3.0, 0, 2.0), STRIPS), 2)


func test_zu_weit_weg_ist_ausgesteckt() -> void:
	assert_eq(PowerStrips.nearest_circuit(Vector3(0, 0, 0), STRIPS), -1)


func test_hoehe_zaehlt_nicht() -> void:
	assert_eq(PowerStrips.nearest_circuit(Vector3(-2.6, 1.5, 0.9), STRIPS), 1)


func test_aufgestellt() -> void:
	assert_true(PowerStrips.is_set_up(Vector3.UP, 0.1, false))
	assert_false(PowerStrips.is_set_up(Vector3.UP, 0.1, true))
	assert_false(PowerStrips.is_set_up(Vector3.RIGHT, 0.1, false))
	assert_false(PowerStrips.is_set_up(Vector3.UP, 2.0, false))


func test_naechste_leiste_kennt_ihren_standort() -> void:
	var strips := [
		{"pos": Vector3(0, 0, 0), "circuit": 0, "site": &"garage"},
		{"pos": Vector3(50, 0, 0), "circuit": 3, "site": &"hall"},
	]
	var s := PowerStrips.nearest(Vector3(49.2, 0.5, 0.4), strips)
	assert_eq(int(s.circuit), 3)
	assert_eq(StringName(s.site), &"hall")
	assert_true(PowerStrips.nearest(Vector3(25, 0, 0), strips).is_empty())
