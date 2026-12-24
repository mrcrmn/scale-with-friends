extends GutTest
## Außenkamera von Van und Boot: Der Schwenk bleibt stehen und gleitet erst nach einer Weile Fahrt zurück.

const DT := 1.0 / 60.0

var look: OrbitLook


func before_each() -> void:
	look = OrbitLook.new()


func _run(view: Vector2, stick: Vector2, seconds: float, driving := true) -> Vector2:
	for i in roundi(seconds / DT):
		view = look.step(view, stick, DT, 0.5, driving)
	return view


func test_losgelassen_bleibt_der_blick_stehen() -> void:
	var turned := _run(OrbitLook.HOME, Vector2(0.7, 0.0), 1.0)
	assert_lt(turned.x, -0.2, "Stick nach rechts dreht nach rechts")
	var rest := _run(turned, Vector2.ZERO, 0.6)
	var later := _run(rest, Vector2.ZERO, OrbitLook.RECENTER - 0.8)
	assert_almost_eq(later.x, rest.x, 0.005, "bleibt, wo er ist")


func test_nach_einer_weile_fahrt_gleitet_er_weich_zurueck() -> void:
	var view := _run(Vector2(1.5, -0.5), Vector2.ZERO, OrbitLook.RECENTER)
	var fastest := 0.0
	var first := 0.0
	for i in roundi(6.0 / DT):
		var next := look.step(view, Vector2.ZERO, DT, 0.5, true)
		var speed := absf(next.x - view.x) / DT
		if i == 6:
			first = speed
		fastest = maxf(fastest, speed)
		view = next
	assert_almost_eq(view.x, OrbitLook.HOME.x, 0.02, "schaut wieder nach vorn")
	assert_almost_eq(view.y, OrbitLook.HOME.y, 0.02, "auch in der Neigung")
	assert_lt(first, fastest * 0.2, "läuft sanft an")
	assert_lt(fastest, 2.0, "kein Ruck")


func test_im_stand_bleibt_er_beliebig_lange() -> void:
	var view := _run(Vector2(1.5, -0.4), Vector2.ZERO, 20.0, false)
	assert_almost_eq(view.x, 1.5, 0.001)
	assert_almost_eq(view.y, -0.4, 0.001)


func test_die_maus_haelt_den_blick_fest() -> void:
	var view := Vector2(1.0, -0.2)
	for i in 5:
		view = _run(view, Vector2.ZERO, OrbitLook.RECENTER * 0.7)
		look.touch()
	assert_almost_eq(view.x, 1.0, 0.001)


func test_ruhiger_als_zu_fuss_und_nach_oben_begrenzt() -> void:
	var walk := PadLook.new()
	var far := 0.0
	for i in 30:
		far += walk.turn(Vector2(0.8, 0.0), DT, 0.5).x
	var view := _run(Vector2.ZERO, Vector2(0.8, 0.0), 0.5)
	assert_lt(absf(view.x), far * 0.6)
	assert_between(_run(Vector2.ZERO, Vector2(0.0, 1.0), 5.0).y, OrbitLook.LOW - 0.001, OrbitLook.HIGH + 0.001)
	assert_between(_run(Vector2.ZERO, Vector2(0.0, -1.0), 5.0).y, OrbitLook.LOW - 0.001, OrbitLook.HIGH + 0.001)
