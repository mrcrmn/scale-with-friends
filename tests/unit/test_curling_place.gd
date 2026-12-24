extends GutTest
## „Rolling Release“: Lage auf der Karte, Modell und Regeln mit denselben Maßen, Tafel, saubere Flächen.

const LIFT := 0.0012               ## m: ab hier flimmert es auch aus einigen Metern nicht mehr


func _extras(id: StringName) -> Dictionary:
	var m: MeshInstance3D = autofree(ModelShelf.take(BroomArm.FILE, id))
	return m.get_meta("extras")


func test_bahn_im_modell_passt_zu_den_regeln() -> void:
	var lane: Dictionary = _extras(&"Sheet").lane
	assert_almost_eq(float(lane.half), ChairSheet.HALF, 0.001)
	assert_almost_eq(float(lane.end), ChairSheet.END, 0.001)
	assert_almost_eq(float(lane.hog), ChairSheet.HOG, 0.001)
	assert_almost_eq(float(lane.house), ChairSheet.HOUSE.y, 0.001)
	assert_almost_eq(float(lane.top), CurlingPlace.TOP, 0.001)
	for i in ChairSheet.RINGS.size():
		assert_true((lane.rings as Array).any(func(r: float) -> bool: return is_equal_approx(r, ChairSheet.RINGS[i].x)), "Ring %d" % i)


func test_alle_teile_sind_da() -> void:
	for id: StringName in [&"Sheet", &"Shelter", &"Chair0", &"Chair1", &"Chair2", &"Boss0", &"Boss1", &"Broom", &"BroomRack", &"Board", &"Giant", &"Dumpster",
			&"Lounge", &"Cooler", &"Cake", &"Sign", &"Strip0", &"Strip9", &"Cargo0", &"Cargo5"]:
		assert_true(ModelShelf.has(BroomArm.FILE, id), id)
	assert_eq((_extras(&"BroomRack").brooms as Dictionary).size(), 4, "ein Besen je Spieler")


## Unterstand, Container, Schild und Riesenstuhl stehen auf der freien Parzelle, auf fast ebenem Boden.
func test_platz_liegt_auf_seiner_parzelle() -> void:
	var layout := ValleyLayout.new()
	var xf := CurlingPlace.frame()
	assert_almost_eq(xf * Vector3.ZERO, TownPlan.CURLING, Vector3.ONE * 0.001)
	for at: Vector3 in [Vector3(-3.7, 0, 2.8), Vector3(3.7, 0, 2.8), Vector3(-3.7, 0, -16.3), Vector3(3.7, 0, -16.3), CurlingPlace.BIN + Vector3(2.0, 0, -1.7), CurlingPlace.BIN + Vector3(-2.0, 0, -1.7),
			CurlingPlace.GIANT, CurlingPlace.SIGN]:
		var p := xf * at
		assert_true(TownPlan.CURLING_LOT.has_point(Vector2(p.x, p.z)), "%s liegt daneben" % at)
		assert_almost_eq(layout.height(p.x, p.z), TownPlan.CURLING.y, 0.35, "Boden unter %s" % at)


## Mitten auf der Bahn und an den Wischplätzen steht nichts herum.
func test_wege_neben_der_bahn_sind_frei() -> void:
	for at: Vector3 in [CurlingPlace.RACK, CurlingPlace.CAKE, CurlingPlace.HOST_SPOT, CurlingPlace.COOLER, CurlingPlace.PARK]:
		assert_gt(absf(at.x), ChairSheet.HALF + 0.9, str(at))


## Unterseiten am Boden sieht niemand, und Reste unter 10 cm² (wo Rohre und Bleche sich schneiden) zählen nicht.
func test_flaechen_flimmern_nicht() -> void:
	for id: StringName in ModelShelf.names(BroomArm.FILE):
		var m: MeshInstance3D = autofree(ModelShelf.take(BroomArm.FILE, id))
		var hits := FaceOverlap.find(m, LIFT)
		for k: String in hits:
			var h: Dictionary = hits[k]
			assert_true(h.area < 0.001 or h.n.y < -0.99 and h.at.y < 0.01, "%s: %s, %.4f m² bei %s" % [id, k, h.area, h.at])


# --- Tafel ----------------------------------------------------------------------------------------

func _who(p: int) -> String:
	return {1: "Maximilian-Alexander", 2: "Mo"}.get(p, "Dana")


func test_tafel_passt_auf_die_klappen() -> void:
	var book := TownBoard.new(CurlMatch.COOP_CHAIRS * 5)
	for mode in CurlMatch.MODES:
		var game := CurlMatch.new()
		game.join(1)
		game.join(2)
		game.choose(mode)
		for phase in 3:
			if phase == 1:
				book.submit("Maximilian-Alexander & Mo", 21, 3)
				game.start()
			elif phase == 2:
				game.state.finish([1])
			var rows := CurlingPlace.rows(game, book, _who)
			assert_lte(rows.size(), CurlingPlace.ROWS)
			for r in rows:
				assert_lte(r.length(), CurlingPlace.FLAPS, r)
				for letter in r:
					assert_true(FlapText.DRUM.contains(letter), "„%s“ gibt es auf den Klappen nicht (%s)" % [letter, r])
