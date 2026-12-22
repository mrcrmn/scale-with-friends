extends GutTest
## Park & Fly Open: Texte der Tafel, Prüfung auf dem Host und die Teile aus Blender.


func test_tafelzeilen_haben_genau_eine_klappe_je_zeichen() -> void:
	var e := {"name": "Maximilian", "score": 7.25}
	for title: String in ["LAST", "TODAY", "RECORD"]:
		assert_eq(JumpCourse.board_line(title, e).length(), JumpCourse.FLAPS, title)
		assert_lte(JumpCourse.board_line(title, {}).length(), JumpCourse.FLAPS, title)
	assert_eq(JumpCourse.board_line("RECORD", {"name": "Mo", "score": 134.26}), "RECORD MO     134.3M")
	assert_eq(JumpCourse._big(8.0).length(), JumpCourse.BIG_FLAPS)
	assert_eq(JumpCourse._big(134.26).length(), JumpCourse.BIG_FLAPS)


func test_zugaben() -> void:
	assert_eq(JumpCourse.bonus_text({"meters": 20.0, "flips": 0, "lost": 0}), "")
	assert_eq(JumpCourse.bonus_text({"meters": 24.3, "flips": 1, "lost": 2}), "24.3 m + 1 flip + 2 lost colleagues")


## Der Host glaubt keine Weite, die der Van nicht erreicht hat.
func test_host_prueft_die_weite() -> void:
	var landed := Vector3(70.0, 7.0, JumpCourse.LIP - 35.0)
	assert_true(JumpCourse.believable(35.0, landed))
	assert_false(JumpCourse.believable(90.0, landed))
	assert_false(JumpCourse.believable(35.0, Vector3(300, 7, landed.z)))
	assert_false(JumpCourse.believable("35", landed))
	assert_false(JumpCourse.believable(null, landed))


## Ohne Fahrer bremst der Van von selbst, aber nicht im Anlauf, in der Luft und bis zur Wertung.
func test_abspringen_nimmt_niemandem_den_sprung() -> void:
	var P := JumpMeter.Phase
	var run_up := Transform3D(Basis(), Vector3(70, 0, 160))
	var beside := Transform3D(Basis(), Vector3(82, 0, 160))
	var away := Transform3D(Basis(Vector3.UP, PI), Vector3(70, 0, 160))
	assert_true(JumpCourse.lets_roll(P.IDLE, run_up, 12.0), "Anlauf")
	assert_false(JumpCourse.lets_roll(P.IDLE, run_up, 3.0), "zu langsam für einen Sprung")
	assert_false(JumpCourse.lets_roll(P.IDLE, beside, 12.0), "daneben")
	assert_false(JumpCourse.lets_roll(P.IDLE, away, 12.0), "fährt weg")
	assert_true(JumpCourse.lets_roll(P.READY, beside, 12.0), "auf der Rampe")
	assert_false(JumpCourse.lets_roll(P.READY, run_up, 0.0), "steht auf der Rampe")
	assert_true(JumpCourse.lets_roll(P.AIR, beside, 0.0), "in der Luft")
	assert_true(JumpCourse.lets_roll(P.DONE, beside, 9.0), "Wertung läuft noch")


func test_modelle_haben_ihre_teile() -> void:
	for part: Array in [[&"JumpArrow", "ArrowLamp"], [&"JumpGate", "GateLamp"], [&"JumpFlag", "FlagCloth"], [&"JumpSock", "SockCloth"]]:
		var m: MeshInstance3D = autofree(ModelShelf.take(JumpCourse.FILE, part[0]))
		assert_not_null(m.get_node_or_null(part[1] as String), part[0])
	var board: MeshInstance3D = autofree(ModelShelf.take(JumpCourse.FILE, &"JumpBoard"))
	var texts: Dictionary = (board.get_meta("extras", {}) as Dictionary).get("texts", {})
	for id: String in ["head", "big", "last", "today", "record"]:
		assert_eq((texts.get(id, []) as Array).size(), 7, id)


## Pfeile, Schranke und Schilder stehen in der freigehaltenen Schneise, die Tafel daneben.
func test_plaetze() -> void:
	assert_true(TownPlan.JUMP.has_point(JumpCourse.MID))
	assert_true(TownPlan.JUMP.has_point(JumpCourse.GATES[0]) and TownPlan.JUMP.has_point(JumpCourse.GATES[1]))
	for side: float in [-1.0, 1.0]:
		assert_true(TownPlan.JUMP.has_point(Vector2(JumpCourse.MID.x + side * JumpCourse.EDGE, 90.0)))
	assert_gt(JumpCourse.RAMP.position.x - JumpCourse.BOARD.x, 3.7, "Tafel steht neben der Rampe")


## Tafel, Schranke und Windsack stehen auf ebenem Boden, nicht in der Stützmauer davor.
func test_masten_stehen_nicht_in_der_mauer() -> void:
	var layout := ValleyLayout.new()
	for p: Vector2 in [JumpCourse.SOCK, JumpCourse.BOARD, JumpCourse.GATES[0], JumpCourse.GATES[1]]:
		for d: Vector2 in [Vector2(0.4, 0), Vector2(-0.4, 0), Vector2(0, 0.4), Vector2(0, -0.4)]:
			assert_almost_eq(layout.height(p.x + d.x, p.y + d.y), layout.height(p.x, p.y), 0.15, str(p))


## In der Landezone steht nichts, woran der Van hängen bleibt.
func test_keine_laterne_in_der_schneise() -> void:
	var layout := ValleyLayout.new()
	for p in Landmarks.lantern_spots(TownPlan.new(layout)):
		assert_false(TownPlan.JUMP.has_point(p), str(p))
