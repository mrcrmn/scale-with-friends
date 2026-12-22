extends GutTest
## Bogenplatz „Moving Targets“: Lage auf der Karte, freie Schussbahn, Tafel, Modelle und Bogen.


func _sight() -> Vector3:
	return Vector3(0.0, Blob.EYE_HEIGHT, 0.2)


func test_schuss_geht_auf_den_see() -> void:
	var xf := ArcheryRange.frame()
	assert_almost_eq(xf * Vector3.ZERO, TownPlan.ARCHERY, Vector3.ONE * 0.001)
	assert_almost_eq(xf.basis * Vector3.FORWARD, Vector3.RIGHT, Vector3.ONE * 0.001, "nach Osten")
	var layout := ValleyLayout.new()
	var buoy := xf * TargetWalk.HOMES[TargetWalk.BUOY]
	assert_lt(layout.height(buoy.x, buoy.z), ValleyLayout.WATER_LEVEL - 0.05, "Boje schwimmt")


## Vom Stand aus ist kein Gelände im Weg, auch nicht am Rand der Laufwege.
func test_freie_sicht_auf_jedes_ziel() -> void:
	var layout := ValleyLayout.new()
	var xf := ArcheryRange.frame()
	for i in TargetWalk.count():
		for s: float in [-1.0, 0.0, 1.0]:
			var goal := TargetWalk.HOMES[i] + TargetWalk.side(i) * TargetWalk.LANE[i] * s
			for k in 40:
				var p := xf * _sight().lerp(goal, k / 40.0)
				assert_gt(p.y, layout.height(p.x, p.z) + 0.15, "Ziel %d" % i)


## Die Füße stehen auf dem Steg, der Steg auf oder über dem Boden.
func test_stege_tragen_die_ziele() -> void:
	var layout := ValleyLayout.new()
	var xf := ArcheryRange.frame()
	for i in TargetWalk.BUOY:
		var m: MeshInstance3D = autofree(ModelShelf.take(BowRig.FILE, StringName("Target%d" % i)))
		var extras: Dictionary = m.get_meta("extras")
		assert_almost_eq(float(extras.radius), TargetWalk.RADIUS[i], 0.001, "Scheibe %d so groß wie in den Regeln" % i)
		var walk: MeshInstance3D = autofree(ModelShelf.take(BowRig.FILE, StringName("Walk%d" % i)))
		var half := walk.get_aabb().size.x * 0.5
		assert_gt(half, TargetWalk.LANE[i] + 0.5, "Steg %d reicht so weit, wie das Ziel läuft" % i)
		var top := TargetWalk.HOMES[i].y - float(extras.feet)
		for s: float in [-1.0, 1.0]:
			var p := xf * (Vector3(TargetWalk.HOMES[i].x + s * half, top, TargetWalk.HOMES[i].z))
			assert_gt(p.y, layout.height(p.x, p.z), "Steg %d liegt frei" % i)
			assert_lt(p.y - layout.height(p.x, p.z), 1.7, "Pfosten von Steg %d reichen in den Boden" % i)


func test_modelle_haben_ihre_teile() -> void:
	for part: Array in [[&"Bow", ["LimbUp", "LimbDown"]], [&"Target0", ["LegL0", "LegR0", "ArmL0", "ArmR0"]],
			[&"Target2", ["LegL2", "ArmR2"]], [&"Buoy", ["BuoyLamp"]], [&"Stand", ["StandBulbs"]], [&"Flag", ["Cloth0/Cloth1/Cloth2/Cloth3/Cloth4"]]]:
		var m: MeshInstance3D = autofree(ModelShelf.take(BowRig.FILE, part[0]))
		assert_not_null(m, part[0])
		for child: String in part[1]:
			assert_not_null(m.get_node_or_null(child), "%s/%s" % [part[0], child])
	for id: StringName in [&"Arrow", &"BowRack", &"Quiver", &"Board", &"Arch", &"Fence", &"Bales", &"Retired", &"Spot", &"Walk0", &"Walk1", &"Walk2"]:
		assert_true(ModelShelf.has(BowRig.FILE, id), id)
	var rack: MeshInstance3D = autofree(ModelShelf.take(BowRig.FILE, &"BowRack"))
	assert_eq(((rack.get_meta("extras") as Dictionary).bows as Dictionary).size(), 4, "ein Bogen je Spieler")


## Der Fahnenmast steht keinem Pfeil im Weg, egal wo am Stand man schießt.
func test_fahne_steht_neben_den_schusslinien() -> void:
	for x: float in [-2.6, 0.0, 2.6]:
		for i in TargetWalk.count():
			for s: float in [-1.0, 1.0]:
				var goal := TargetWalk.HOMES[i] + TargetWalk.side(i) * TargetWalk.LANE[i] * s
				var t := (ArcheryRange.FLAG.z - 0.5) / (goal.z - 0.5)
				if t < 1.0:
					assert_gt(absf(lerpf(x, goal.x, t) - ArcheryRange.FLAG.x), TargetWalk.RADIUS[i] * t + 0.05, "Ziel %d von x = %.1f" % [i, x])


## Die Kollision der Blobs ist weiter als ihr Körper: Der Saugnapf sitzt trotzdem auf der Haut.
func test_pfeil_sitzt_auf_der_haut() -> void:
	var model: BlobModel = autofree(BlobModel.new(Palette.blob(0)))
	for at: Vector3 in [Vector3(0, 0.6, 0.5), Vector3(0.5, 0.9, 0), Vector3(0.43, 0.7, 0.3)]:
		var skin := ArcheryRange.blob_skin(model.pivot, at, Vector3(-at.x, 0, -at.z).normalized())
		assert_almost_eq(skin.y, at.y, 0.01)
		assert_between(Vector2(skin.x, skin.z).length(), 0.15, 0.46, str(at))
	var graze := ArcheryRange.blob_skin(model.pivot, Vector3(0.44, 0.7, 0.2), Vector3.FORWARD)
	assert_lt(Vector2(graze.x, graze.z).length(), 0.46, "auch ein Streifschuss klebt")


# --- Bogen ----------------------------------------------------------------------------------------

## Beim Spannen behält die Sehne ihre Länge, und der Pfeil liegt vorn noch am Mittelstück auf.
func test_sehne_behaelt_ihre_laenge() -> void:
	var rig: BowRig = autofree(BowRig.new())
	for k in 11:
		var pull := k / 10.0
		var nock := BowRig.nock_at(pull)
		for s: float in [1.0, -1.0]:
			var bend := rig.limb_angle(nock, s)
			assert_almost_eq(rig.tip_at(bend, s).distance_to(nock), rig.cord(s), 0.003, "Zug %.1f" % pull)
			assert_between(bend, -0.05, 1.1, "Wurfarm bricht nicht")
		var arrow := BowRig.nocked(pull)
		assert_lt(arrow.origin.z, BowRig.REST.z - 0.02, "Saugnapf vor dem Griff")
		assert_almost_eq((arrow * Vector3(0, 0, BowRig.LONG)), nock, Vector3.ONE * 0.001)


## Finger liegen an Griff und Pfeil an.
func test_griffe_sitzen() -> void:
	for id: StringName in [&"Bow", &"Arrow"]:
		var g := Grips.of_model(BowRig.FILE, id)
		assert_not_null(g)
		for k in (4 if id == &"Bow" else 1):
			assert_between(g.gaps[k], -0.006, 0.012, "%s, Finger %d" % [id, k])


## Der gespannte Pfeil zeigt in der Ich-Ansicht genau dorthin, wohin geschossen wird.
func test_pfeil_zeigt_zum_visier() -> void:
	for aim: Vector2 in [Vector2.ZERO, Vector2(0.05, -0.03), Vector2(-0.08, 0.06)]:
		var at := BowView.place(1.0, aim, 1.0) * BowRig.nocked(1.0)
		var dir := -at.basis.z.normalized()
		assert_almost_eq(dir, Vector3(tan(aim.x), tan(aim.y), -1.0).normalized(), Vector3.ONE * 0.01)
		var rest := at.origin
		assert_lt(Vector2(rest.x, rest.y).length(), 0.2, "läuft knapp unter dem Auge vorbei")
		var mark := tan(ArrowFlight.drop_angle(30.0, 1.0)) - tan(aim.y)
		assert_gt(-rest.y / -rest.z - 0.045, mark, "Saugnapf und Hand verdecken die Marken bis 30 m nicht")


# --- Tafel ----------------------------------------------------------------------------------------

func _who(p: int) -> String:
	return {1: "Maximilian-Alexander", 2: "Mo"}.get(p, "?")


func test_tafel_passt_auf_die_klappen() -> void:
	var play := ArcheryRound.new()
	var book := ArcheryBoard.new()
	for phase in 4:
		if phase == 1:
			book.submit("Maximilian-Alexander", 1240, 3)
			play.state.join(1)
			play.state.join(2)
		elif phase == 2:
			play.start()
			play.state.set_score(1, 2700)
		elif phase == 3:
			play.state.finish(play.state.leaders())
		var rows := ArcheryRange.rows(play, book, _who)
		assert_lte(rows.size(), ArcheryRange.ROWS)
		for r in rows:
			assert_lte(r.length(), ArcheryRange.FLAPS, r)
			for letter in r:
				assert_true(FlapText.DRUM.contains(letter), "„%s“ gibt es auf den Klappen nicht (%s)" % [letter, r])
	assert_string_contains(ArcheryRange.rows(play, book, _who)[1], "+MAXIMILIAN-A   2700")
