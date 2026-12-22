extends GutTest
## Große Lasten: beide Handflächen liegen außen an, egal wie die Last hängt und von welcher Seite
## jemand sie trägt.

const NEAR := 0.012            ## so weit darf die Handfläche von der Oberfläche weg sein (m)


func _large() -> Array:
	return ItemDB.all().filter(func(d: ItemData) -> bool: return not d.is_small())


func _body(yaw := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * BlobVisual.SIZE), Vector3.ZERO)


## Abstand der Handfläche zur Last: nächster Punkt unter der Handmitte.
func _gap(points: PackedVector3Array, load_at: Transform3D, hand: Transform3D) -> float:
	var best := INF
	var palm := hand * Vector3(0, -LoadGrip.PALM, 0)
	for p in points:
		var q := hand.affine_inverse() * (load_at * p)
		if Vector2(q.x, q.z).length() < LoadGrip.HAND * 1.2:
			best = minf(best, absf((load_at * p - palm).dot(hand.basis.y.normalized())))
	return best


func test_beide_haende_liegen_an_jeder_last() -> void:
	assert_gt(_large().size(), 5)
	var size := BlobVisual.SIZE * HandShape.get_shape().scale
	for d: ItemData in _large():
		var visual := ItemVisual.build(d)
		var points := Grips.scan(visual, Vector3.ZERO, 5.0, LoadGrip.STEP)
		visual.free()
		for tilt: Vector3 in [Vector3.ZERO, Vector3(0.25, 0, 0.15), Vector3(-0.2, 0.3, -0.2)]:
			var load_at := Transform3D(Basis.from_euler(tilt), Vector3(0, 0.75, -0.55 - d.size.z * 0.5))
			var grip := LoadGrip.new(points)
			var hands: Array[Transform3D] = []
			for side: float in [-1.0, 1.0]:
				var hand := grip.hand(side, load_at, _body(), size)
				hands.append(hand)
				if grip.fingers(side) == FingerPose.flat():
					assert_lt(_gap(points, load_at, hand), NEAR, "%s: Hand %d liegt nicht an" % [d.id, side])
			assert_lt(hands[0].origin.x, hands[1].origin.x + 0.05, "%s: Arme überkreuzen sich" % d.id)


func test_zwei_traeger_greifen_jeder_an_ihrer_seite() -> void:
	var d := ItemDB.get_item(&"rack_kit")
	var load_at := Transform3D(Basis(), Vector3(0, 0.75, 0))
	var front := _body()
	front.origin.z = 0.9
	var back := _body(PI)
	back.origin.z = -0.9
	for side: float in [-1.0, 1.0]:
		assert_gt(LoadGrip.of(d).hand(side, load_at, front, 1.4).origin.z, 0.0)
		assert_lt(LoadGrip.of(d).hand(side, load_at, back, 1.4).origin.z, 0.0)


func test_haende_bleiben_an_der_schwingenden_last() -> void:
	var grip := LoadGrip.of(ItemDB.get_item(&"karton_ac"))
	var at := Transform3D(Basis(), Vector3(0, 0.75, -0.8))
	var held := at.affine_inverse() * grip.hand(1.0, at, _body(), 1.4)
	var swung := Transform3D(Basis(Vector3.RIGHT, 0.05), Vector3(0.02, 0.70, -0.82))
	var now := swung.affine_inverse() * grip.hand(1.0, swung, _body(), 1.4, 1.0 / 60.0)
	assert_lt(now.origin.distance_to(held.origin), 0.03)


func test_eine_stange_wird_umfasst() -> void:
	var points := PackedVector3Array()
	for y in 41:
		for a in 12:
			points.append(Vector3(cos(a * TAU / 12) * 0.03, y * 0.02 - 0.4, sin(a * TAU / 12) * 0.03))
	var grip := LoadGrip.new(points)
	var at := Transform3D(Basis(), Vector3(0, 0.8, -0.7))
	var left := grip.hand(-1.0, at, _body(), 1.4)
	var right := grip.hand(1.0, at, _body(), 1.4)
	assert_same(grip.fingers(1.0), FingerPose.wrap())
	assert_gt(absf(left.origin.y - right.origin.y), 0.1, "übereinander statt ineinander")
