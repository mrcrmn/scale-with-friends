extends GutTest
## Das Kabel im echten Physikraum: hängt, bleibt hängen, zieht mit, liegt still.

const FLOOR := Vector3(20, 1, 20)

var _rig: Node3D
var _far := 0.0


func before_each() -> void:
	_rig = Node3D.new()
	add_child_autofree(_rig)
	_solid(Vector3(0, -0.5, 0), FLOOR)
	_far = 0.0


func _solid(at: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	b.add_child(_shape(size))
	b.position = at
	_rig.add_child(b)


func _crate(at: Vector3, size: Vector3, kg: float) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.collision_layer = 4
	b.collision_mask = 1 | 4
	b.mass = kg
	b.add_child(_shape(size))
	b.position = at
	_rig.add_child(b)
	return b


func _shape(size: Vector3) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	return c


func _cable(points: PackedVector3Array, length := 6.0) -> Cable:
	var c := Cable.new()
	_rig.add_child(c)
	c.lay(points, length)
	return c


## Hin und zurück am Boden, das Ende liegt beim Anfang
func _folded(side := 0.3) -> PackedVector3Array:
	return PackedVector3Array([Vector3(0, 0.009, 0), Vector3(3, 0.009, 0), Vector3(3, 0.009, side), Vector3(0.3, 0.009, side)])


## Führt das Ende mit 2,5 m/s den Weg entlang und wartet dann
func _lead(c: Cable, way: PackedVector3Array, wait := 1.0, speed := 2.5) -> void:
	c.hold(way[0])
	var total := CableRope.length_of(way)
	var steps := ceili(total / speed * 120.0)
	for i in steps + int(wait * 120.0):
		c.hold(way[way.size() - 1] if i >= steps else CableRope.spread(way, steps + 1)[i])
		await get_tree().physics_frame
		_far = maxf(_far, CableRope.length_of(c.rope.pos))


func test_lies_still_and_sleeps() -> void:
	var c := _cable(_folded())
	c.let_loose()
	await wait_physics_frames(240)
	assert_true(c.resting, "ein liegendes Kabel schläft")
	for p in c.rope.pos:
		assert_between(p.y, 0.004, 0.03)


func test_hangs_over_an_edge() -> void:
	_solid(Vector3(2, 0.4, 0), Vector3(1, 0.8, 1))
	var c := _cable(PackedVector3Array([Vector3(0, 0.009, 0), Vector3(1.4, 0.009, 0), Vector3(1.4, 0.85, 0),
			Vector3(2.4, 0.85, 0), Vector3(2.4, 0.85, 0.2), Vector3(1.6, 0.85, 0.2)]), 4.5)
	c.let_loose()
	await wait_physics_frames(480)
	var on_top := 0
	for p in c.rope.pos:
		var inside := absf(p.x - 2.0) < 0.49 and absf(p.z) < 0.49 and p.y < 0.79
		assert_false(inside, "steckt im Tisch: %s" % p)
		on_top += int(p.y > 0.79 and p.x > 1.5)
	assert_gt(on_top, 4)
	assert_true(c.resting)


func test_catches_on_a_thin_post() -> void:
	_solid(Vector3(1.5, 0.5, -0.6), Vector3(0.03, 1, 0.03))
	var c := _cable(_folded(-0.3))
	await _lead(c, PackedVector3Array([Vector3(0.3, 0.6, -0.3), Vector3(3, 0.6, -0.3), Vector3(3, 0.6, -1.5),
			Vector3(0, 0.6, -1.6), Vector3(-4, 0.6, -1.6)]))
	assert_gt(_crossing(c, -0.6), 1.5, "läuft rechts am Pfosten vorbei")
	assert_gt(c.rope.strain(), 25.0, "straff um den Pfosten")
	assert_lt(_far, 6.0 * 1.05, "dehnt sich kaum")


## Wo das Kabel die Linie z = at kreuzt
func _crossing(c: Cable, at: float) -> float:
	for i in c.rope.pos.size() - 1:
		var a := c.rope.pos[i]
		var b := c.rope.pos[i + 1]
		if (a.z - at) * (b.z - at) <= 0.0 and a.z != b.z:
			return a.lerp(b, (at - a.z) / (b.z - a.z)).x
	return -99.0


func _round_the_crate(kg: float) -> RigidBody3D:
	var box := _crate(Vector3(1.5, 0.2, 0.8), Vector3.ONE * 0.4, kg)
	var c := _cable(_folded())
	await _lead(c, PackedVector3Array([Vector3(0.3, 0.6, 0.3), Vector3(2.6, 0.6, 0.4), Vector3(2.6, 0.5, 1.6),
			Vector3(0, 0.5, 1.6), Vector3(-3, 0.5, 1.6)]))
	assert_lt(_far, 6.0 * 1.05)
	return box


func test_drags_a_light_crate() -> void:
	var box: RigidBody3D = await _round_the_crate(3.0)
	assert_lt(box.position.x, 1.2, "die leichte Kiste kommt mit")


func test_heavy_crate_holds_the_cable() -> void:
	var box: RigidBody3D = await _round_the_crate(80.0)
	assert_almost_eq(box.position.x, 1.5, 0.05)


func test_loop_pulled_tight_around_a_crate() -> void:
	var box := _crate(Vector3(1.5, 0.3, 1.2), Vector3(0.4, 0.6, 0.4), 60.0)
	var c := _cable(_folded())
	# einmal ganz herum, dann ziehen
	await _lead(c, PackedVector3Array([Vector3(0.3, 0.5, 0.3), Vector3(2.2, 0.5, 0.5), Vector3(2.2, 0.5, 1.9),
			Vector3(0.8, 0.5, 1.9), Vector3(0.8, 0.5, 0.5), Vector3(2.2, 0.5, 0.4), Vector3(4.5, 0.5, 0.4)]))
	var turn := 0.0
	for i in c.rope.pos.size() - 1:
		var a := Vector2(c.rope.pos[i].x - box.position.x, c.rope.pos[i].z - box.position.z)
		var b := Vector2(c.rope.pos[i + 1].x - box.position.x, c.rope.pos[i + 1].z - box.position.z)
		turn += a.angle_to(b)
	assert_gt(absf(turn), TAU * 0.8, "die Schleife liegt um die Kiste")
	assert_lt(_far, 6.0 * 1.05)


func test_crate_on_the_cable_pins_it() -> void:
	var c := _cable(PackedVector3Array([Vector3(0, 0.009, 0), Vector3(5, 0.009, 0)]), 5.0)
	c.let_loose()
	var box := _crate(Vector3(2.5, 0.35, 0), Vector3.ONE * 0.4, 40.0)
	await wait_physics_frames(120)
	assert_almost_eq(box.position.y, 0.2, 0.03, "die Kiste steht")
	var before := c.rope.pos[10]
	await _lead(c, PackedVector3Array([Vector3(5, 0.1, 0), Vector3(5.2, 0.5, 0.3)]), 0.5)
	assert_almost_eq(c.rope.pos[10], before, Vector3.ONE * 0.03, "vor der Kiste rührt sich nichts")
	assert_almost_eq(box.position, Vector3(2.5, 0.2, 0), Vector3.ONE * 0.05)


func test_crate_falling_on_the_cable_does_not_yank_the_plug() -> void:
	# Die Kiste sinkt über das liegende Kabel: klemmen ja, zerren nein. Früher drückte sie
	# es unter den Boden, und der Zug sprang auf die Obergrenze.
	for drop: float in [0.17, 0.4, 0.9]:
		var c := _cable(PackedVector3Array([Vector3(0, 0.009, 0), Vector3(2, 0.009, 0.4), Vector3(4, 0.009, 0)]), 4.2)
		c.pin(Vector3(4, 0.02, 0))
		await wait_physics_frames(60)
		var box := _crate(Vector3(2.03, drop, 0.35), Vector3(0.6, 0.3, 0.9), 14.0)
		var most := 0.0
		for i in 360:
			await get_tree().physics_frame
			if not c.resting:
				most = maxf(most, c.rope.strain())
			for q in c.rope.pos:
				_far = maxf(_far, -q.y)
		assert_lt(most, 30.0, "Fallhöhe %.2f: kein Zug am Kabel" % drop)
		assert_true(c.resting, "Fallhöhe %.2f: danach schläft es" % drop)
		c.free()
		box.free()
	assert_lt(_far, 0.01, "nie unter dem Boden")


## Einstecken aus Armlänge: Das Ende gleitet in die Dose, der Ruck risse es sonst gleich wieder heraus
func test_plugging_in_from_arms_length_does_not_yank() -> void:
	var c := _cable(_folded(), 6.8)
	await _lead(c, PackedVector3Array([Vector3(0.3, 0.9, 0.3), Vector3(3.0, 1.0, 3.0)]), 0.5)
	var socket := Vector3(4.0, 0.07, 4.2)
	c.pin(socket)
	var most := 0.0
	for i in 120:
		await wait_physics_frames(1)
		most = maxf(most, c.rope.end_pull())
	assert_almost_eq(c.rope.end().distance_to(socket), 0.0, 0.005)
	assert_eq(c.arrival(), 1.0)
	assert_lt(most, CableRules.SOCKET_HOLD, "kein Ruck")


func test_shorter_cable_forgets_old_contacts() -> void:
	var c := _cable(_folded())
	c.let_loose()
	await wait_physics_frames(20)
	c.lay(PackedVector3Array([Vector3(0, 0.009, 0), Vector3(1.4, 0.009, 0)]), 1.5)
	await wait_physics_frames(20)
	assert_almost_eq(CableRope.length_of(c.rope.pos), 1.5, 0.05)


func test_jerk_and_long_frame_do_not_explode() -> void:
	var c := _cable(_folded())
	c.hold(Vector3(0.3, 0.5, 0.3))
	for i in 240:
		c.hold(Vector3(8 if i % 40 < 20 else -8, 1.0, 3))
		c.rope.step(0.5 if i % 50 == 0 else 1.0 / 120.0)
		await get_tree().physics_frame
		_far = maxf(_far, CableRope.length_of(c.rope.pos))
	assert_lt(_far, 6.0 * 1.08)
	c.let_loose()
	await wait_physics_frames(360)
	assert_true(c.resting, "beruhigt sich wieder")
	for p in c.rope.pos:
		assert_true(p.is_finite())
		assert_gt(p.y, -0.02, "nicht durch den Boden")


func test_moved_support_wakes_the_cable() -> void:
	var box := _crate(Vector3(1.5, 0.2, 0), Vector3.ONE * 0.4, 20.0)
	await wait_physics_frames(30)
	var c := _cable(PackedVector3Array([Vector3(0, 0.009, 0), Vector3(1.2, 0.009, 0), Vector3(1.2, 0.42, 0),
			Vector3(1.8, 0.42, 0), Vector3(1.8, 0.009, 0), Vector3(3, 0.009, 0)]), 4.0)
	c.let_loose()
	await wait_physics_frames(360)
	assert_true(c.resting)
	box.queue_free()
	await wait_physics_frames(150)
	for p in c.rope.pos:
		assert_lt(p.y, 0.05, "ohne Stütze fällt es herunter")
