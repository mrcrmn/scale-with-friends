extends GutTest
## Fahrtest: Kombi auf einer flachen Platte, Gas per auto_input.

var _floor: StaticBody3D
var _kombi: Kombi


func before_each() -> void:
	Kombi.ensure_input_actions()
	_floor = StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(400, 1, 400)
	col.shape = shape
	col.position = Vector3(0, -0.5, 0)
	_floor.add_child(col)
	add_child_autofree(_floor)
	_kombi = Kombi.new()
	add_child_autofree(_kombi)
	_kombi.global_position = Vector3(0, 0.3, 0)


func test_steht_ruhig_auf_den_raedern() -> void:
	_kombi.auto_input = {"handbrake": 1.0}
	await wait_physics_frames(240)
	assert_gt(_kombi.global_basis.y.dot(Vector3.UP), 0.99, "steht aufrecht")
	assert_lt(_kombi.linear_velocity.length(), 0.2, "kommt zur Ruhe")
	assert_between(_kombi.global_position.y, -0.3, 0.4, "Federn tragen ihn")


func test_faehrt_mit_gas_vorwaerts() -> void:
	await wait_physics_frames(120)
	var start := _kombi.global_position
	var fwd := -_kombi.global_basis.z
	_kombi.auto_input = {"throttle": 1.0}
	await wait_physics_frames(360)
	assert_gt(_kombi.km_h(), 25.0, "nach 3 s Vollgas schneller als 25 km/h")
	assert_gt((_kombi.global_position - start).dot(fwd), 8.0, "fährt nach vorn")
	assert_gt(_kombi.global_basis.y.dot(Vector3.UP), 0.95, "bleibt auf den Rädern")


func test_lenkt_und_bremst() -> void:
	await wait_physics_frames(120)
	_kombi.auto_input = {"throttle": 1.0}
	await wait_physics_frames(240)
	var yaw := _kombi.global_rotation.y
	_kombi.auto_input = {"throttle": 0.4, "steer": 1.0}
	await wait_physics_frames(120)
	assert_gt(absf(angle_difference(yaw, _kombi.global_rotation.y)), 0.3, "dreht beim Lenken")
	# Bremse: in unter einer Sekunde fast im Stand, danach legt S den Rückwärtsgang ein
	_kombi.auto_input = {"brake": 1.0}
	var slowest := 999.0
	for i in 24:
		await wait_physics_frames(5)
		slowest = minf(slowest, _kombi.km_h())
	assert_lt(slowest, 3.0, "bremst innerhalb einer Sekunde fast bis zum Stand")
	await wait_physics_frames(120)
	assert_eq(_kombi.gear, -1, "danach Rückwärtsgang")
	assert_lt(_kombi.speed, -1.0, "rollt rückwärts")


func test_heckklappe_schliesst_den_laderaum() -> void:
	assert_true(_kombi.trunk_open, "startet offen")
	assert_true(_kombi.gate_col.disabled, "offen: keine Wand hinten")
	_kombi.set_trunk(false, true)
	assert_false(_kombi.gate_col.disabled, "zu: Klappe hält die Ladung")
	assert_almost_eq(_kombi.tailgate.rotation.x, 0.0, 0.001, "Klappe hängt senkrecht")
	_kombi.set_trunk(true, true)
	assert_almost_eq(_kombi.tailgate.rotation.x, KombiBody.GATE_OPEN, 0.001, "Klappe steht hoch")


func test_heck_erkennt_nur_den_blick_aufs_heck() -> void:
	var xf := _kombi.global_transform
	assert_true(_kombi.at_trunk(xf * Vector3(0, 1.0, 2.25)), "Klappe")
	assert_true(_kombi.at_trunk(xf * Vector3(0.3, 0.6, 1.8)), "hinterer Laderaum")
	assert_false(_kombi.at_trunk(xf * Vector3(0.9, 1.2, -0.3)), "Fahrertür")
	assert_false(_kombi.at_trunk(Vector3.INF), "nichts im Blick")
