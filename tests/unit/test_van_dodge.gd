extends GutTest
## Beiseitespringen: wer im Weg steht, ist weg, bevor der Van da ist, und kommt danach zurück.

const DT := 1.0 / 60.0
const HOME := Vector3(-3.4, 0, 9)

var dodge: VanDodge


func before_each() -> void:
	dodge = VanDodge.new(HOME)


## Van an dieser Stelle, Nase in Fahrtrichtung
func _van(at: Vector3, way := Vector3.FORWARD) -> Transform3D:
	return Transform3D(Basis.looking_at(way), at)


## Abstand der Füße zur Karosserie (0 = darunter)
func _gap(van: Transform3D) -> float:
	var p := van.affine_inverse() * dodge.at
	return Vector2(maxf(absf(p.x) - VanDodge.HALF.x, 0.0), maxf(absf(p.z) - VanDodge.HALF.y, 0.0)).length()


## Fährt geradeaus über seinen Platz; gibt den kleinsten Abstand zurück.
func _cross(from: Vector3, v: Vector3, seconds: float) -> float:
	var least := INF
	for i in int(seconds / DT):
		var van := _van(from + v * i * DT, v.normalized())
		dodge.step(DT, van, v)
		least = minf(least, _gap(van))
	return least


func test_der_van_erwischt_niemanden() -> void:
	for speed: float in [2.0, 6.0, 13.0, 20.0]:
		for turn: float in [0.0, 0.7, PI * 0.5, 2.5]:
			for beside: float in [-0.9, 0.0, 0.6]:
				dodge = VanDodge.new(HOME)
				var v := Vector3.FORWARD.rotated(Vector3.UP, turn) * speed
				var side := v.normalized().cross(Vector3.UP) * beside
				var least := _cross(HOME + side - v.normalized() * 20.0, v, 40.0 / speed)
				assert_gt(least, 0.1, "%.0f m/s, Winkel %.1f, versetzt %.1f" % [speed, turn, beside])


func test_kommt_zurueck_wenn_die_luft_rein_ist() -> void:
	_cross(HOME + Vector3(0, 0, 20), Vector3(0, 0, -10), 2.0)
	assert_false(dodge.is_home())
	for i in int((VanDodge.CALM_S + VanDodge.BACK_S + 0.5) / DT):
		dodge.step(DT, _van(Vector3(0, 0, -60)), Vector3.ZERO)
	assert_true(dodge.is_home())
	assert_almost_eq(dodge.at, HOME, Vector3.ONE * 0.001)


func test_parkt_der_van_auf_seinem_platz_wartet_er_daneben() -> void:
	var van := _van(HOME + Vector3(0.4, 0, 0))
	for i in 600:
		dodge.step(DT, van, Vector3.ZERO)
	assert_eq(dodge.phase, VanDodge.Phase.ASIDE)
	assert_gt(_gap(van), VanDodge.ROOM * 0.9)


func test_wer_vorbeifaehrt_stoert_niemanden() -> void:
	for i in 240:
		assert_false(dodge.step(DT, _van(Vector3(0, 0, 30.0 - i * 0.2)), Vector3(0, 0, -12)))
	assert_true(dodge.is_home(), "Einfahrt: 3,4 m daneben")
	dodge.step(DT, _van(Vector3.DOWN * 9999.0), Vector3.ZERO)
	assert_true(dodge.is_home())
