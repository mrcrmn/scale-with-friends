extends GutTest
## Griffe: Jeder Gegenstand, den man in der Hand halten kann, braucht einen Griff, bei dem Finger und
## Daumen wirklich anliegen. Schlägt hier etwas fehl, hilft tools/grip_review.gd beim Ansehen.

const TOUCH := 0.003           ## weiter weg gilt als „berührt nicht“ (Handmaß, m)
const DEEP := 0.004            ## tiefer darf nichts im Gegenstand stecken


func _small() -> Array:
	return ItemDB.all().filter(func(d: ItemData) -> bool: return d.is_small())


## Was an diesem Griff nicht stimmt, leer = gut.
func _faults(r: GripSolver.Result) -> String:
	var out: Array[String] = []
	var fingers := 0
	for k in HandShape.THUMB:
		fingers += 1 if r.gaps[k] < TOUCH else 0
	if fingers < 2:
		out.append("nur %d Finger liegen an" % fingers)
	if r.gaps[HandShape.THUMB] > TOUCH:
		out.append("der Daumen ist %.1f mm weg" % (r.gaps[HandShape.THUMB] * 1000.0))
	for k in r.gaps.size():
		if r.gaps[k] < -DEEP:
			out.append("%s steckt %.1f mm tief" % [HandShape.CHAINS[k], -r.gaps[k] * 1000.0])
	if r.palm < -DEEP:
		out.append("der Handteller steckt %.1f mm tief" % (-r.palm * 1000.0))
	return ", ".join(out)


func test_jeder_gegenstand_hat_einen_griff() -> void:
	assert_gt(_small().size(), 5)
	for d: ItemData in _small():
		assert_not_null(GripData.entry(d), "%s hat keinen Griff: data/grips/%s.tres anlegen (oder data/grips/%s.tres für die ganze Art)" % [d.id, d.id, d.kind() if d.kind() else &"<art>"])


func test_finger_und_daumen_liegen_an_nichts_steckt_darin() -> void:
	for d: ItemData in _small():
		var bad := _faults(Grips.of(d))
		assert_eq(bad, "", "%s sitzt nicht in der Hand (%s): at, palm, thumb oder scale in data/grips anpassen, ansehen mit tools/grip_review.gd" % [d.id, bad])


func test_schlechter_griff_faellt_auf() -> void:
	var d := ItemDB.get_item(&"akkuschrauber")
	var away: GripData = GripData.of(d).duplicate()
	away.gap = 0.12
	assert_ne(_faults(GripSolver.solve(Grips.surface(d, away), away, HandShape.get_shape())), "", "außer Reichweite")
	var huge: GripData = GripData.of(d).duplicate()
	huge.scale = 2.0
	huge.gap = -0.03
	assert_ne(_faults(GripSolver.solve(Grips.surface(d, huge), huge, HandShape.get_shape())), "", "steckt in der Hand")


func test_ohne_eintrag_passt_der_griff_zur_form() -> void:
	var sizes := {
		"Stab": [Vector3(0.03, 0.03, 0.2), GripData.Style.FIST], "Flasche": [Vector3(0.09, 0.24, 0.09), GripData.Style.FIST],
		"Tafel": [Vector3(0.2, 0.03, 0.1), GripData.Style.EDGE], "Würfel": [Vector3(0.1, 0.1, 0.1), GripData.Style.FIST],
		"Kleinteil": [Vector3(0.03, 0.03, 0.05), GripData.Style.PINCH], "Buch": [Vector3(0.16, 0.22, 0.035), GripData.Style.EDGE],
	}
	for what: String in sizes:
		var size: Vector3 = sizes[what][0]
		var grip := GripData.for_shape(size)
		assert_eq(grip.style, sizes[what][1], what)
		var box := BoxMesh.new()
		box.size = size
		var points := Grips.sample(box.get_faces(), grip.at, GripSolver.REACH / grip.scale, Grips.STEP / grip.scale)
		assert_eq(_faults(GripSolver.solve(points, grip, HandShape.get_shape())), "", what)


func test_bessere_stufe_erbt_den_griff_ihrer_art() -> void:
	var better := ToolData.new()
	better.id = &"schrauber_von_morgen"
	better.tool_kind = &"screwdriver"
	assert_eq(GripData.entry(better).style, GripData.Style.PISTOL)
	better.grip = GripData.new()
	assert_same(GripData.entry(better), better.grip, "eigener Griff geht vor")
	var strange := ItemData.new()
	strange.id = &"unbekannt"
	assert_null(GripData.entry(strange))


func test_vorrechnen_im_hintergrund_ergibt_dasselbe() -> void:
	var known: Dictionary = Grips._known.duplicate()
	var d := ItemDB.get_item(&"akkuschrauber")
	var direct := Grips.of(d)
	Grips._known.erase(d.id)
	Grips._queue = [d]
	Grips.warm_up()
	Grips.finish()
	assert_true(Grips._known.has(d.id))
	assert_true(Grips.of(d).item.is_equal_approx(direct.item))
	assert_eq(Grips.of(d).fingers.angles, direct.fingers.angles)
	Grips._known = known


## Die Kapseln der Rechnung müssen zum sichtbaren Netz passen, sonst nützt der beste Griff nichts.
func test_rechenhand_passt_zum_modell() -> void:
	var shape := HandShape.get_shape()
	var arm := BlobModel.arm(Color.CORAL, 1.0)
	add_child_autofree(arm)
	for id: StringName in [&"akkuschrauber", &"gpu_verdia", &"lachgas"]:
		var pose := Grips.of(ItemDB.get_item(id)).fingers
		arm.pose_fingers(pose)
		var capsules := shape.palm.duplicate()
		for k in HandShape.CHAINS.size():
			var at := shape.points(pose, k)
			for j in HandShape.JOINTS:
				capsules.append([at[j], at[j + 1], shape.radii[k][j], shape.radii[k][j]])
		var skin := _finger_skin(arm)
		assert_gt(skin.size(), 100)
		var off := 0.0
		var most := 0.0
		for p in skin:
			var d := GripSolver.NONE
			for c: Array in capsules:
				d = minf(d, GripSolver.distance(PackedVector3Array([p]), c[0], c[1], c[2], c[3]))
			off += absf(d) / skin.size()
			most = maxf(most, d)
		assert_lt(off, 0.0015, "%s: Haut im Mittel neben der Rechnung" % id)
		assert_lt(most, 0.003, "%s: Haut steht über" % id)


## Punkte der Finger, wie sie das Skelett gerade verformt (Handmaß).
func _finger_skin(arm: BlobArm) -> PackedVector3Array:
	var out := PackedVector3Array()
	var bones := arm.mesh.get_parent() as Skeleton3D
	var skin := arm.mesh.skin
	for s in arm.mesh.mesh.get_surface_count():
		var arrays := arm.mesh.mesh.surface_get_arrays(s)
		var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var ids: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per := ids.size() / at.size()
		for i in at.size():
			var p := Vector3.ZERO
			var finger := 0.0
			for q in range(i * per, (i + 1) * per):
				if weights[q] <= 0.0:
					continue
				var bone := skin.get_bind_bone(ids[q])
				if bone < 0:
					bone = bones.find_bone(skin.get_bind_name(ids[q]))
				if bones.get_bone_name(bone).left(5) in ["Finge", "Thumb"]:
					finger += weights[q]
				p += bones.get_bone_global_pose(bone) * skin.get_bind_pose(ids[q]) * at[i] * weights[q]
			if finger > 0.95:
				out.append(arm.hand.affine_inverse() * p)
	return out
