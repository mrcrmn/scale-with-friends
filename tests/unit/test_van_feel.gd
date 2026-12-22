extends GutTest
## Fahrgefühl ohne Van: Stöße, Sprünge und abgefangene Rutscher aus der Bewegung. Dazu Ladung und
## Stellschrauben.

const DT := 1.0 / 120.0

var feel: VanFeel
var seen: Array = []


func before_each() -> void:
	feel = VanFeel.new()
	seen.clear()
	feel.bumped.connect(func(k: float) -> void: seen.append(["bump", k]))
	feel.landed.connect(func(k: float) -> void: seen.append(["land", k]))
	feel.caught.connect(func(a: float) -> void: seen.append(["caught", a]))


func _drive(seconds: float, vel: Callable, grounded := 4, bump := 0.0, yaw := 0.0) -> void:
	for i in roundi(seconds / DT):
		feel.step(DT, Basis(Vector3.UP, yaw), vel.call(i * DT), grounded, bump)


func test_ruhige_fahrt_meldet_nichts() -> void:
	_drive(3.0, func(t: float) -> Vector3: return Vector3(0, 0, -10.0 - 2.0 * t))
	assert_eq(seen, [])
	assert_almost_eq(feel.acc.z, -2.0, 0.05, "beschleunigt nach vorn")
	assert_almost_eq(feel.speed, 16.0, 0.1)
	assert_almost_eq(feel.rumble, 0.0, 0.01)


func test_schotter_ruettelt_aber_nicht_im_stand() -> void:
	_drive(1.5, func(_t: float) -> Vector3: return Vector3(0, 0, -14), 4, 0.007)
	assert_gt(feel.rumble, 0.9)
	_drive(1.5, func(_t: float) -> Vector3: return Vector3.ZERO, 4, 0.007)
	assert_lt(feel.rumble, 0.05)


func test_sprung_und_landung() -> void:
	_drive(0.5, func(_t: float) -> Vector3: return Vector3(0, 0, -20))
	_drive(0.5, func(t: float) -> Vector3: return Vector3(0, 2.0 - 9.81 * t, -20), 0)
	assert_gt(feel.air, 0.4)
	_drive(0.1, func(_t: float) -> Vector3: return Vector3(0, 0, -20))
	assert_eq(seen.filter(func(e: Array) -> bool: return e[0] == "land").size(), 1)
	assert_eq(feel.air, 0.0)


func test_abgefangener_rutscher_zaehlt_nur_mit_restlichem_tempo() -> void:
	_drive(0.8, func(_t: float) -> Vector3: return Vector3(6, 0, -10))
	_drive(1.0, func(_t: float) -> Vector3: return Vector3(0, 0, -11))
	var caught := seen.filter(func(e: Array) -> bool: return e[0] == "caught")
	assert_eq(caught.size(), 1)
	seen.clear()
	_drive(0.8, func(_t: float) -> Vector3: return Vector3(6, 0, -10))
	_drive(1.0, func(_t: float) -> Vector3: return Vector3.ZERO)
	assert_eq(seen.filter(func(e: Array) -> bool: return e[0] == "caught").size(), 0, "stehen geblieben ist nicht abgefangen")


func test_versetzen_ist_kein_schlag() -> void:
	_drive(0.5, func(_t: float) -> Vector3: return Vector3(0, 0, -20))
	_drive(0.1, func(_t: float) -> Vector3: return Vector3(0, 0, 25))
	assert_eq(seen, [])


func test_ladung_wiegt_mehr_als_auf_der_waage() -> void:
	var cargo := CargoLoad.new()
	assert_false(cargo.weigh([], 1.8), "leer bleibt leer")
	assert_true(cargo.weigh([[60.0, Vector3(0, 0.8, 1.0)], [40.0, Vector3(0.5, 0.8, 1.0)]], 1.8))
	assert_almost_eq(cargo.kg, 100.0, 0.01)
	assert_almost_eq(cargo.extra, 80.0, 0.01, "gefühlter Zuschlag")
	assert_almost_eq(cargo.center.x, 0.2, 0.001)
	assert_gt(cargo.balance(1550.0, Vector3(0, 0.6, -0.2)).z, -0.2, "Schwerpunkt wandert nach hinten")
	assert_false(cargo.weigh([[60.0, Vector3(0, 0.8, 1.0)], [41.0, Vector3(0.5, 0.8, 1.0)]], 1.8), "Kleinkram ändert nichts")
	assert_true(cargo.weigh([], 1.8))
	assert_eq(cargo.extra, 0.0)


func test_stellschrauben_lassen_sich_beim_start_setzen() -> void:
	var tune := VanTuning.new()
	tune.apply("peak_torque=210,abs_enabled=false")
	assert_eq(tune.peak_torque, 210.0)
	assert_false(tune.abs_enabled)
