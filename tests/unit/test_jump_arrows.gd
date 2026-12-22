extends GutTest
## Leuchtpfeile auf der Sprungrampe: zünden mittig, einmal je Anlauf, und schieben gleich stark.

const DT := 1.0 / 120.0
const RAMP := Rect2(64, 119, 12, 18)

var arrows: JumpArrows


func before_each() -> void:
	arrows = JumpArrows.new(RAMP)


## Fährt geradeaus die Rampe hinauf und gibt das Tempo am Ende zurück.
func _drive(speed: float, x := 70.0, from := 145.0, to := 119.0, wheels := 4) -> float:
	var z := from
	while z > to:
		z -= speed * DT
		speed += arrows.step(DT, Vector3(x, 14, z), speed, wheels) * DT
	return speed


func test_strecke_ab_rampenfuss() -> void:
	assert_almost_eq(arrows.along(Vector2(70, 137)), Vector2(0, 0), Vector2.ONE * 0.001)
	assert_almost_eq(arrows.along(Vector2(71, 119)), Vector2(18, 1), Vector2.ONE * 0.001)


func test_mittig_zuenden_alle_vier() -> void:
	var v := _drive(13.0)
	assert_eq(arrows.hits, 4)
	assert_true(arrows.perfect())
	assert_almost_eq(v, 13.0 + 4 * JumpArrows.PUSH, 0.05, "Schub hängt nicht am Zeitschritt")


func test_schub_ist_bei_jedem_tempo_gleich() -> void:
	for speed: float in [6.0, 13.0, 25.0]:
		arrows.reset()
		assert_almost_eq(_drive(speed), speed + 4 * JumpArrows.PUSH, 0.2, "%.0f m/s" % speed)


func test_neben_der_mitte_gibt_es_nichts() -> void:
	assert_almost_eq(_drive(13.0, 72.5), 13.0, 0.001)
	assert_eq(arrows.hits, 0)


func test_zu_langsam_oder_rueckwaerts_schiebt_nicht() -> void:
	assert_almost_eq(_drive(2.0), 2.0, 0.001)
	var z := 120.0
	while z < 140.0:              # rückwärts die Rampe hinunter
		z += 5.0 * DT
		assert_eq(arrows.step(DT, Vector3(70, 14, z), -5.0, 4), 0.0)
	assert_eq(arrows.hits, 0)


func test_jeder_pfeil_nur_einmal_je_anlauf() -> void:
	_drive(13.0, 70.0, 145.0, 128.0)
	var before := arrows.hits
	assert_gt(before, 0)
	_drive(13.0, 70.0, 134.0, 128.0)      # zurückgerollt, aber nicht von der Rampe herunter
	assert_eq(arrows.hits, before)


func test_vor_der_rampe_gehen_sie_wieder_aus() -> void:
	_drive(13.0)
	arrows.step(DT, Vector3(70, 14, 150), 0.0, 4)
	assert_eq(arrows.hits, 0)
	assert_eq(arrows.lit, [false, false, false, false] as Array[bool])
	_drive(13.0)
	assert_eq(arrows.hits, 4, "zweiter Anlauf zündet wieder")


func test_nach_dem_sprung_gehen_sie_aus() -> void:
	_drive(13.0)
	for i in int((JumpArrows.FORGET + 0.5) / DT):
		arrows.step(DT, Vector3(70, 7, 80), 0.0, 4)
	assert_eq(arrows.hits, 0)


func test_versetzt_auf_die_rampe_zuendet_nicht_rueckwirkend() -> void:
	arrows.step(DT, Vector3(70, 7, 60), 0.0, 4)      # stand auf der Landebahn
	arrows.step(DT, Vector3(70, 16, 124), 10.0, 4)   # und taucht mitten auf der Rampe auf
	assert_eq(arrows.hits, 0)


func test_meldet_den_frischen_pfeil() -> void:
	var seen: Array[int] = []
	var z := 145.0
	while z > 119.0:
		z -= 13.0 * DT
		arrows.step(DT, Vector3(70, 14, z), 13.0, 4)
		if arrows.fresh >= 0:
			seen.append(arrows.fresh)
	assert_eq(seen, [0, 1, 2, 3] as Array[int])


func test_ohne_bodenkontakt_kein_schub() -> void:
	assert_almost_eq(_drive(13.0, 70.0, 145.0, 119.0, 0), 13.0, 0.001)
