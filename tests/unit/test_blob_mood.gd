extends GutTest
## Mimik der Blobs und ihr Modell.

const Mood := BlobMood.Mood


func test_die_staerkste_lage_bestimmt_die_stimmung() -> void:
	assert_eq(BlobMood.mood_for(false, 0.0, 0.0, 0.0, false), Mood.HAPPY)
	assert_eq(BlobMood.mood_for(false, 0.0, 0.0, 1.0, false), Mood.HAPPY, "Gehen ist nichts Besonderes")
	assert_eq(BlobMood.mood_for(false, 0.0, 0.0, 1.5, false), Mood.JOY, "Rennen macht Spaß")
	assert_eq(BlobMood.mood_for(false, 0.0, 0.0, 0.0, true), Mood.JOY)
	assert_eq(BlobMood.mood_for(false, 0.0, 0.5, 1.5, true), Mood.STRAIN, "schwere Last schlägt Freude")
	assert_eq(BlobMood.mood_for(false, 9.0, 0.5, 0.0, false), Mood.SCARED)
	assert_eq(BlobMood.mood_for(true, 9.0, 0.5, 0.0, false), Mood.DIZZY)
	assert_eq(BlobMood.mood_for(false, 0.0, 0.0, 1.5, true, true), Mood.DIZZY, "betrunken schlägt Freude")
	assert_eq(BlobMood.mood_for(false, 0.0, 0.5, 0.0, false, true), Mood.STRAIN, "schwere Last sieht man auch betrunken")


func test_haltung_gleitet_und_der_mund_springt() -> void:
	var f := BlobMood.new(3)
	f.step(0.016, Mood.SCARED)
	assert_eq(f.mouth, &"MouthOh")
	assert_gt(f.pop, 1.1, "neuer Mund springt auf")
	assert_lt(f.brow, 0.034, "Brauen gleiten")
	for i in 60:
		f.step(0.016, Mood.SCARED)
	assert_almost_eq(f.brow, 0.034, 0.001)
	assert_almost_eq(f.pop, 1.0, 0.01)
	assert_almost_eq(f.pupil, 0.7, 0.01)


func test_blinzeln_schliesst_kurz_und_oeffnet_wieder() -> void:
	var f := BlobMood.new(5)
	var closed := 0
	var blinks := 0
	var was := false
	for i in 1200:   # 20 s bei 60 Bildern
		f.step(1.0 / 60.0, Mood.HAPPY)
		var shut := f.blink_amount() > 0.5
		closed += int(shut)
		blinks += int(shut and not was)
		was = shut
	assert_between(blinks, 3, 16)
	assert_lt(closed, 120, "die Augen sind fast immer offen")


func test_freude_klingt_ab() -> void:
	var f := BlobMood.new(1)
	f.cheer(0.5)
	assert_true(f.cheering())
	for i in 40:
		f.step(0.016, Mood.JOY)
	assert_false(f.cheering())


func test_jede_stimmung_hat_einen_mund_im_modell() -> void:
	var m := BlobModel.new(Color.CORAL)
	for mood: int in BlobMood.POSES:
		assert_true(BlobMood.POSES[mood].mouth in m._mouths, "Mund für Stimmung %d" % mood)
	assert_eq(BlobMood.POSES.size(), Mood.size())
	m.free()


func test_modell_ist_vollstaendig_und_sparsam() -> void:
	var m := BlobModel.new(Color.CORAL)
	assert_eq(m.arms.size(), 2)
	assert_eq(m.feet.size(), 2)
	assert_not_null(m.antenna)
	assert_almost_eq(m.arm_rest[1].x, BlobVisual.BODY_R * BlobVisual.SHAPE.x - 0.04, 0.001, "Schulter wie beim Ragdoll")
	var tris := 0
	for mi in ModelLib.meshes(m):
		if mi.visible:   # von den Mündern immer nur einer
			tris += mi.mesh.get_faces().size() / 3
	assert_lt(tris, 20000)
	m.free()


func test_huete_ersetzen_die_antenne_und_sitzen_oben() -> void:
	for h in Wardrobe.all():
		var m := BlobModel.new(Color.CORAL, h.id)
		assert_null(m.antenna, h.id)
		var hat := HatBuilder.build(h)
		assert_gt(ModelLib.meshes(hat).size(), 0, "%s hat ein Modell" % h.id)
		assert_between(HatBuilder.top_of(hat), HatBuilder.TOP, HatBuilder.TOP + 0.6, h.id)
		hat.free()
		m.free()


func test_blick_zeigt_zum_anderen_blob() -> void:
	var xf := Transform3D(Basis(Vector3.UP, 0.7), Vector3(3, 1, 2))
	assert_almost_eq(BlobVisual.gaze_to(xf, xf * Vector3(0, 0, -3)), Vector2.ZERO, Vector2.ONE * 0.001)
	assert_gt(BlobVisual.gaze_to(xf, xf * Vector3(-1, 0, -2)).x, 0.2, "links ist positiv")
	assert_gt(BlobVisual.gaze_to(xf, xf * Vector3(0, 1, -2)).y, 0.2, "oben ist positiv")


func test_pupille_bleibt_auf_dem_augapfel() -> void:
	# Kappe aus build_blob.py: Augapfel 0,100 m, Lider ab 0,1065 m, Glanzpunkte bei 0,1042 m
	for size: float in [0.7, 0.85, 0.9, 1.0, 1.08]:
		var pose := BlobModel.pupil_pose(size, Vector2(0.5, -0.36))
		for i in 11:
			var a := BlobModel.PUPIL_ANGLE * i / 10.0
			var r := (pose * (Vector3(sin(a), 0, -cos(a)) * BlobModel.PUPIL_R)).length()
			assert_between(r, 0.1015, 0.1035, "Größe %.2f, Winkel %.2f" % [size, a])
