extends GutTest

const DT := 1.0 / 120.0


func _run(s: RagdollState, seconds: float, speed: float, wants_up := false) -> bool:
	var stood := false
	for i in int(seconds / DT):
		if s.step(DT, speed, wants_up):
			stood = true
	return stood


func test_ruhig_liegen_dann_aufstehen() -> void:
	var s := RagdollState.new()
	s.start()
	assert_true(s.active())
	assert_false(_run(s, 0.5, 0.0), "nicht vor der Mindestzeit")
	assert_eq(s.phase, RagdollState.Phase.FLOPPY)
	assert_true(_run(s, 1.5, 0.0), "steht nach Ruhe von selbst auf")
	assert_false(s.active())


func test_rollen_haelt_am_boden_bis_maximum() -> void:
	var s := RagdollState.new()
	s.start()
	assert_false(_run(s, RagdollState.MAX_TIME - 0.1, 3.0))
	assert_eq(s.phase, RagdollState.Phase.FLOPPY)
	assert_true(_run(s, 1.0, 3.0), "spätestens nach MAX_TIME wieder auf den Füßen")


func test_springen_steht_frueher_auf() -> void:
	var s := RagdollState.new()
	s.start()
	_run(s, RagdollState.MIN_TIME + 0.05, 1.2)
	s.step(DT, 1.2, true)
	assert_eq(s.phase, RagdollState.Phase.GETTING_UP)
	s.step(DT, 1.2)
	assert_gt(s.getup_amount(), 0.0)


func test_zappeln_nur_am_anfang_mit_pause() -> void:
	var s := RagdollState.new()
	s.start()
	assert_false(s.can_wiggle(), "kurze Pause nach dem Umfallen")
	_run(s, 0.35, 2.0)
	assert_true(s.can_wiggle())
	s.wiggled()
	assert_false(s.can_wiggle())
	_run(s, RagdollState.MIN_TIME, 2.0)
	assert_false(s.can_wiggle(), "nach der Mindestzeit heißt Springen aufstehen")


func test_sturzhoehe() -> void:
	assert_false(RagdollState.fall_knocks_over(6.0), "normaler Sprung wirft nicht um")
	assert_true(RagdollState.fall_knocks_over(13.0))
