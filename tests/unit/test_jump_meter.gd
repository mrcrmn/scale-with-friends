extends GutTest
## Weitsprung mit dem Van: Messung aus Lage und Bodenkontakt, Rekordtafel und ihre Prüfung.

const DT := 1.0 / 60.0
const RAMP := Rect2(64, 119, 12, 18)     ## Absprung an der Kante z = 119 nach Norden

var meter: JumpMeter


func before_each() -> void:
	meter = JumpMeter.new(RAMP, Vector2(0, -1))


## Fährt die Rampe hinauf und fliegt. Gibt das Ergebnis zurück ({} = kein Sprung).
func _jump(speed: float, air: float, pitch := 0.0, riders := 2, lost := 0, land_tilt := 0.0) -> Dictionary:
	var z := RAMP.end.y - 1.0
	while z > RAMP.position.y - 1.3:       # die Hinterräder rollen noch, wenn die Mitte schon über der Kante ist
		assert_false(meter.step(DT, Transform3D(Basis(), Vector3(70, 3, z)), 4 if z > RAMP.position.y else 2, riders))
		z -= speed * DT
	var t := 0.0
	while t < air:
		t += DT
		var turn := Basis(Vector3.RIGHT, pitch * minf(t / air, 1.0))
		meter.step(DT, Transform3D(turn, Vector3(70, 3.0 + 4.0 * t * (air - t), z)), 0, riders)
		z -= speed * DT
	var done := false
	var landed := Basis(Vector3.BACK, land_tilt) * Basis(Vector3.RIGHT, pitch)
	for i in int(3.0 / DT):
		done = meter.step(DT, Transform3D(landed, Vector3(70, 0.6, z)), 4, riders - lost) or done
	return meter.result if done else {}


func test_weiter_sprung() -> void:
	var r := _jump(20.0, 2.0)
	assert_almost_eq(float(r.meters), 40.0, 0.8)
	assert_almost_eq(float(r.air), 2.0, 0.05)
	assert_almost_eq(float(r.height), 4.0, 0.1)
	assert_eq([r.flips, r.lost, r.clean], [0, 0, true])
	assert_almost_eq(float(r.score), float(r.meters), 0.001)
	assert_eq(meter.phase, JumpMeter.Phase.IDLE, "bereit für den nächsten")


func test_langsam_heruntergerollt_zaehlt_nicht() -> void:
	assert_eq(_jump(3.0, 0.6), {})


func test_huepfer_zaehlt_nicht() -> void:
	assert_eq(_jump(12.0, 0.2), {})


func test_ueberschlag_und_verlorene_mitfahrer() -> void:
	var r := _jump(22.0, 2.4, TAU, 4, 2)
	assert_eq([r.flips, r.lost, r.crew], [1, 2, 4])
	assert_almost_eq(float(r.score), float(r.meters) + JumpMeter.FLIP_BONUS + 2.0 * JumpMeter.LOST_BONUS, 0.01)
	assert_eq(_jump(22.0, 2.4, -TAU * 2.0).flips, 2, "rückwärts zählt auch")
	assert_eq(_jump(22.0, 2.4, PI).flips, 0, "halb herum ist keiner")


func test_auf_dem_dach() -> void:
	assert_false(_jump(20.0, 1.5, 0.0, 1, 0, PI).clean)
	for z in [130.0, 125.0, 119.5]:
		meter.step(DT, Transform3D(Basis(), Vector3(70, 3, z)), 4, 1)
	var z := 119.5
	for i in 60:
		z -= 0.3
		meter.step(DT, Transform3D(Basis(), Vector3(70, 3, z)), 0, 1)
	assert_true(meter.flying())
	assert_gt(meter.distance(), 10.0)
	meter.touch(Transform3D(Basis(Vector3.BACK, PI), Vector3(70, 1, z)))
	assert_false(meter.flying(), "Karosserie am Boden beendet den Flug ohne Räder")


func test_neben_der_rampe_passiert_nichts() -> void:
	for i in 200:
		assert_false(meter.step(DT, Transform3D(Basis(), Vector3(90, 1, 140 - i * 0.4)), 0 if i > 100 else 4, 1))
	assert_eq(meter.phase, JumpMeter.Phase.IDLE)


func test_rekordtafel() -> void:
	var b := JumpBoard.new()
	assert_eq(b.submit("Ada", {"meters": 25.0, "flips": 0, "lost": 0}, 1), &"record")
	assert_eq(b.submit("Bob", {"meters": 20.0, "flips": 0, "lost": 0}, 1), &"jump")
	assert_eq(b.submit("Bob", {"meters": 20.0, "flips": 1, "lost": 0}, 1), &"record", "Überschlag zählt zehn Meter")
	assert_eq(b.submit("Ada", {"meters": 12.0, "flips": 0, "lost": 0}, 2), &"day", "neuer Tag, neuer Tagesrekord")
	assert_eq(b.best[0].name, "Bob")
	for i in 10:
		b.submit("Eve", {"meters": 1.0 + i, "flips": 0, "lost": 0}, 2)
	assert_eq(b.best.size(), JumpBoard.KEEP)


func test_unsinn_wird_abgelehnt() -> void:
	var b := JumpBoard.new()
	for raw: Variant in [null, 5, {}, {"meters": "weit", "flips": 0, "lost": 0}, {"meters": NAN, "flips": 0, "lost": 0},
			{"meters": INF, "flips": 0, "lost": 0}, {"meters": 900.0, "flips": 0, "lost": 0}, {"meters": -3.0, "flips": 0, "lost": 0}]:
		assert_eq(b.submit("Ada", raw, 1), &"", str(raw))
	assert_true(b.best.is_empty())
	b.submit("Ada", {"meters": 10.0, "flips": 500, "lost": -4, "score": 9999.0}, 1)
	assert_almost_eq(float(b.best[0].score), 10.0 + JumpBoard.MAX_FLIPS * JumpMeter.FLIP_BONUS, 0.01, "Punkte rechnet der Host")


func test_speichern_und_laden() -> void:
	var a := JumpBoard.new()
	a.submit("Ada", {"meters": 31.4, "flips": 1, "lost": 2}, 4)
	a.submit("Bob", {"meters": 11.0, "flips": 0, "lost": 0}, 5)
	var b := JumpBoard.new()
	b.load_dict(JSON.parse_string(JSON.stringify(a.to_dict())))
	assert_eq(b.to_dict(), a.to_dict())
	b.load_dict("kaputt")
	assert_true(b.best.is_empty())
