extends GutTest
## „Full Stack“: Lage am Mesa Diner, Modell und Regeln mit denselben Maßen, Tafel, saubere Flächen.

const LIFT := 0.0012               ## m: ab hier flimmert es auch aus einigen Metern nicht mehr


func _model(id: StringName) -> MeshInstance3D:
	return autofree(ModelShelf.take(StackTowerView.FILE, id))


func test_teller_und_podest_passen_zu_den_konstanten() -> void:
	var podium := _model(&"Podium")
	var plate: MeshInstance3D = podium.get_node("Plate")
	assert_almost_eq(plate.position.y, StackPlace.PLATE, 0.001)
	assert_gte(plate.get_aabb().size.x * 0.5, StackTower.PLATE_R, "Teller so groß wie in den Regeln")
	var mast := _model(&"Mast")
	assert_not_null(mast.get_node_or_null("Crown"))
	var marks: Dictionary = (mast.get_meta("extras") as Dictionary).marks
	var before := 0.0
	for id in StackPlace.MARKS:
		assert_gt(float(marks[id]), before, "Marken steigen")
		before = float(marks[id])
	assert_not_null(_model(&"Console").get_node_or_null("Lever"))
	for k in 3:
		assert_not_null(_model(&"Crane").get_node_or_null("Claw/Finger%d" % k))


## Der Mast reicht über den höchsten Turm samt Kran, die oberste Marke ist zu schaffen.
func test_mast_ist_hoch_genug() -> void:
	var game := StackMatch.new()
	for salt in range(1, 6):             # die Lagen sind verschieden dick, der Schnitt zählt
		StackCheck.build(game, StackMatch.CEILING, salt)
	var tall := game.tower.height()
	var marks: Dictionary = (_model(&"Mast").get_meta("extras") as Dictionary).marks
	assert_gt(tall, float(marks.ipo), "IPO ist erreichbar")
	assert_lt(StackPlace.PLATE + tall + StackTowerView.LIFT, _model(&"Mast").get_aabb().end.y, "Kran bleibt am Mast")


## Jede Lage der Regeln gibt es als Modell, so groß und so dick wie dort.
func test_lagen_passen_zum_modell() -> void:
	for l in StackLayer.all():
		var m := _model(l.id)
		assert_not_null(m, l.id)
		if m == null:
			continue
		var box := m.get_aabb()
		assert_almost_eq(box.size.x * 0.5, l.radius, 0.06, "%s: Radius" % l.id)
		assert_between(box.end.y, l.height - 0.005, l.height + 0.09, "%s: Höhe" % l.id)


func test_platz_liegt_auf_seiner_parzelle() -> void:
	var layout := ValleyLayout.new()
	var xf := StackPlace.frame()
	for at: Vector3 in [Vector3.ZERO, Vector3(-2.6, 0, 0), Vector3(2.6, 0, 0), StackPlace.BOARD, StackPlace.GRILL, StackPlace.TANK, StackPlace.SACKS] + StackPlace.STOOLS + StackPlace.POLES:
		var p := xf * at
		assert_true(TownPlan.STACK_LOT.has_point(Vector2(p.x, p.z)), "%s liegt daneben" % at)
		assert_almost_eq(layout.height(p.x, p.z), TownPlan.STACK.y, 0.35, "Boden unter %s" % at)


## Wer hält, steht weder im Mast noch im Pult und nah genug am Teller.
func test_plaetze_rund_um_den_teller() -> void:
	for a in StackSync.SEATS:
		var at := Vector3(sin(a), 0, cos(a)) * StackSync.SEAT_R
		assert_gt(Vector2(at.x, at.z + 1.35).length(), 0.62, "nicht im Mast")
		assert_gt(Vector2(at.x - StackPlace.CONSOLE.x, at.z - StackPlace.CONSOLE.z).length(), 0.7, "nicht im Pult")
	for i in StackSync.SEATS.size():
		for k in i:
			assert_gt(absf(wrapf(StackSync.SEATS[i] - StackSync.SEATS[k], -PI, PI)) * StackSync.SEAT_R, 0.8, "nicht ineinander")


## Unterseiten am Boden sieht niemand, und Reste unter 10 cm² (wo Rohre und Bleche sich schneiden) zählen nicht.
func test_flaechen_flimmern_nicht() -> void:
	for id: StringName in ModelShelf.names(StackTowerView.FILE):
		var m: MeshInstance3D = autofree(ModelShelf.take(StackTowerView.FILE, id))
		var hits := FaceOverlap.find(m, LIFT)
		for k: String in hits:
			var h: Dictionary = hits[k]
			assert_true(h.area < 0.001 or h.n.y < -0.99 and h.at.y < 0.01, "%s: %s, %.4f m² bei %s" % [id, k, h.area, h.at])


# --- Tafel ----------------------------------------------------------------------------------------

func _who(p: int) -> String:
	return {1: "Maximilian-Alexander", 2: "Mo"}.get(p, "Dana")


func test_tafel_passt_auf_die_klappen() -> void:
	var book := TownBoard.new(StackMatch.CEILING)
	for mode in StackMatch.MODES:
		var game := StackMatch.new()
		game.join(1)
		game.join(2)
		game.choose(mode)
		for phase in 3:
			if phase == 1:
				book.submit("Maximilian-Alexander & Mo", 31, 3)
				game.start()
			elif phase == 2:
				game.state.finish([1])
			var rows := StackPlace.rows(game, book, _who)
			assert_lte(rows.size(), StackPlace.ROWS)
			for r in rows:
				assert_lte(r.length(), StackPlace.FLAPS, r)
				for letter in r:
					assert_true(FlapText.DRUM.contains(letter), "„%s“ gibt es auf den Klappen nicht (%s)" % [letter, r])
