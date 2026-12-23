extends GutTest
## Die Arme bleiben neben dem Körper, statt darin zu verschwinden (BlobOutline, BlobArm.swing).

const NEAR := 0.002

var model: BlobModel


func before_each() -> void:
	model = BlobModel.new(Color.CORAL)
	add_child_autofree(model)


func _spots_free(arm: BlobArm, what: String) -> void:
	for s in arm._spots:
		var deep := BlobOutline.depth(arm.transform * Vector3(s.x, s.y, s.z)) + s.w
		assert_lt(deep, NEAR, "%s: %.0f mm zu nah am Körper" % [what, deep * 1000.0])


func test_umriss_passt_zum_modell() -> void:
	var body := model.pivot.find_child("Body", true, false)
	var worst := 0.0
	var seen := 0
	for mi in ModelLib.meshes(body):
		for s in mi.mesh.get_surface_count():
			for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				if v.y > 0.15 and v.y < 1.05:
					seen += 1
					worst = maxf(worst, absf(BlobOutline.depth(v)))
	assert_gt(seen, 200)
	assert_lt(worst, 0.004, "Körper in build_blob.py geändert? BlobOutline nachziehen")


func test_haengender_arm_bleibt_in_jeder_neigung_draussen() -> void:
	for arm in model.arms:
		for pitch: float in [-0.7, 0.0, 0.35, 0.7, 1.35]:
			for roll: float in [-0.7, -0.35, 0.0, 0.2]:
				arm.swing(Vector3(pitch, 0.0, arm.side * roll))
				_spots_free(arm, "%s %.2f %.2f" % [arm.name, pitch, roll])


func test_freier_arm_wird_nicht_veraendert() -> void:
	for arm in model.arms:
		var turn := Vector3(0.2, 0.0, arm.side * 1.2)
		arm.swing(turn)
		assert_true(arm.basis.is_equal_approx(Basis.from_euler(turn)))


func test_arm_springt_nicht() -> void:
	var arm := model.arms[1]
	var last := Vector3.INF
	for k in 81:
		arm.swing(Vector3(0.3, 0.0, 0.8 - k * 0.02))
		var hand := arm.transform * arm.hand_rest.origin
		if last != Vector3.INF:
			assert_lt(hand.distance_to(last), 0.02, "Schritt %d" % k)
		last = hand


func test_ellbogen_geht_um_den_bauch() -> void:
	for arm in model.arms:
		arm.position = model.arm_rest[model.arms.find(arm)]
		arm.basis = Basis()
		var to := Transform3D(arm.hand_rest.basis, Vector3(arm.side * -0.1, 0.55, -0.55))
		arm.reach(arm.transform.affine_inverse() * to, Vector3(arm.side * -0.6, 0.0, -0.8))
		var elbow := arm.transform * arm._bones.get_bone_global_pose(arm._ids[BlobArm.ELBOW]).origin
		assert_lt(BlobOutline.depth(elbow) + BlobArm.ROOM_BENT, NEAR, arm.name)


func test_schlafende_haende_liegen_auf_der_decke() -> void:
	for side: float in [-1.0, 1.0]:
		var hand := BlobSleep.on_belly(side)
		assert_almost_eq(BlobOutline.depth(hand.origin), -BlobSleep.OVER_SKIN, 0.004)
		assert_gt(hand.basis.determinant(), 0.0)
		assert_lt(hand.basis.y.normalized().z, -0.8, "Handrücken nach oben")
		assert_lt(-hand.basis.z.x * side, 0.0, "Finger zur Mitte")


func test_arm_der_ich_ansicht_kennt_keinen_koerper() -> void:
	var arm := BlobModel.arm(Color.CORAL, 1.0)
	add_child_autofree(arm)
	var turn := Vector3(0.0, 0.0, -0.8)
	arm.swing(turn)
	assert_true(arm.basis.is_equal_approx(Basis.from_euler(turn)))
