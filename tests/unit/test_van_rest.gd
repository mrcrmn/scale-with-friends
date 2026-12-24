extends GutTest
## Der geparkte Van ruht, sobald er steht, und ist beim kleinsten Anlass sofort wieder da.

var _van: Van


func test_rest_needs_a_calm_second() -> void:
	var r := VanRest.new()
	for i in 9:
		assert_false(r.step(0.1, false, 0.01, 0.01))
	assert_false(r.step(0.1, false, 0.2, 0.0), "rollt noch")
	for i in 9:
		assert_false(r.step(0.1, false, 0.01, 0.01), "zählt von vorn")
	assert_true(r.step(0.15, false, 0.01, 0.01))
	assert_false(r.step(0.1, true, 0.0, 0.0), "jemand steigt ein")
	assert_false(r.step(0.5, false, 0.0, 0.0))


func _park() -> void:
	Van.ensure_input_actions()
	var ground := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	(col.shape as BoxShape3D).size = Vector3(200, 1, 200)
	col.position.y = -0.5
	ground.add_child(col)
	add_child_autofree(ground)
	_van = Van.new()
	add_child_autofree(_van)
	_van.global_position = Vector3(0, 0.3, 0)
	await wait_physics_frames(420)


func test_parked_van_stands_perfectly_still() -> void:
	await _park()
	assert_true(_van.sleeping)
	var at := _van.global_transform
	await wait_physics_frames(60)
	assert_eq(_van.global_transform, at, "kein Zittern mehr")
	assert_gt(at.basis.y.y, 0.99)
	_van.auto_input = {"throttle": 1.0}
	await wait_physics_frames(240)
	assert_gt(_van.km_h(), 12.0, "fährt sofort wieder an")


func test_shove_wakes_it_and_it_calms_down_again() -> void:
	await _park()
	var at := _van.global_position
	_van.apply_central_impulse(Vector3(0, 0, -1) * _van.mass * 1.5)
	await wait_physics_frames(12)
	assert_false(_van.sleeping, "wach")
	assert_gt(_van.global_position.distance_to(at), 0.02, "gibt nach")
	await wait_physics_frames(480)
	assert_true(_van.sleeping, "ruht wieder")
	assert_gt(_van.global_basis.y.y, 0.99)


func test_tailgate_and_moving_wake_it() -> void:
	await _park()
	_van.set_panel(Van.Flap.TRUNK, not _van.panels[Van.Flap.TRUNK], true)
	await wait_physics_frames(2)
	assert_false(_van.sleeping, "Klappe bewegt sich")
	await wait_physics_frames(240)
	assert_true(_van.sleeping)
	_van.place(Transform3D(Basis(), Vector3(20, 0.6, 5)))
	await wait_physics_frames(300)
	assert_almost_eq(_van.global_position.x, 20.0, 0.3)
	assert_lt(_van.global_position.y, 0.4, "auf die Räder gefallen, nicht in der Luft eingeschlafen")


func test_cargo_rests_with_the_van_and_may_vanish() -> void:
	await _park()
	var box := Prop.create(ItemInstance.new(ItemDB.get_item(&"karton_gpu"), 7))
	add_child(box)
	box.global_position = _van.to_global((VanBody.CARGO_MIN + VanBody.CARGO_MAX) * 0.5)
	await wait_physics_frames(480)
	assert_true(_van.in_cargo(box.global_position), "liegt im Laderaum")
	assert_true(_van.sleeping, "ruht trotz Ladung")
	assert_true(box.sleeping, "und sie mit ihm")
	var at := _van.global_transform
	await wait_physics_frames(30)
	assert_eq(_van.global_transform, at)
	_van.wake()
	assert_false(box.sleeping, "wird mit geweckt")
	box.free()
	await wait_physics_frames(300)
	assert_true(_van.sleeping, "ohne Ladung ruht er genauso")
