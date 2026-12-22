extends GutTest
## Betten und Schläfer in der Welt: Feldbetten lassen die Wege frei, Modelle passen zum Körper, der Blob
## liegt richtig herum und steht wieder auf, und die Karte am Morgen verkraftet jedes Ergebnis.

const GarageTest := preload("res://tests/unit/test_garage_decor.gd")
const WALK := 1.04                 ## Durchmesser eines Blobs


func test_alle_modelle_sind_da() -> void:
	for model: StringName in [&"feldbett", &"feldbett_zu", &"decke", &"schlafmuetze", &"wecker", &"zett", &"pappschild"]:
		assert_true(ModelShelf.has(CotStand.FILE, model), "fehlt: %s" % model)
	var clock := ModelShelf.take(CotStand.FILE, &"wecker")
	for part in ["Stunde", "Minute", "Klöppel"]:
		assert_not_null(clock.find_child(part, true, false), part)
	clock.free()


func test_buendel_lehnen_in_der_ecke_und_stehen_niemandem_im_weg() -> void:
	var room := AABB(Vector3(-3.505, -0.02, -4.005), Vector3(7.01, 2.82, 8.01))
	var bundle := ModelShelf.take(CotStand.FILE, &"feldbett_zu")
	for i in CotPlan.LEANS.size():
		var box := _bounds(bundle.mesh, CotPlan.leaning(i))
		assert_true(room.encloses(box), "ragt hinaus: %s" % box)
		var area := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
		for spot: String in GarageTest.KEEP_FREE:
			assert_false(area.intersects(GarageTest.KEEP_FREE[spot]), spot)
		for piece in GaragePlan.PIECES:
			if piece.has("box") and not piece.get("flat", false):
				assert_false(area.intersects(GaragePlan.footprint(piece)), "steckt in %s" % piece.model)
	bundle.free()


## Aufgeklappt bleibt ringsum Platz: zu Rack, Werkbank, Whiteboard, Sicherungskasten und zum Tor.
func test_aufgeklappte_betten_lassen_die_wege_frei() -> void:
	for i in CotPlan.ROOMY:
		var area := CotPlan.area(i)
		for spot: String in GarageTest.KEEP_FREE:
			if spot != "Mitte zum Abstellen":
				assert_false(area.intersects(GarageTest.KEEP_FREE[spot]), "%d: %s" % [i, spot])
		for piece in GaragePlan.PIECES:
			var other := GaragePlan.footprint(piece)
			if other.has_area():
				assert_gt(_gap(area, other), WALK, "%d zu dicht an %s" % [i, piece.model])
	for i in CotPlan.PLACES.size():
		for j in i:
			assert_false(CotPlan.area(i).intersects(CotPlan.area(j)), "%d und %d" % [i, j])


func test_liegen_kopf_zum_kissen_gesicht_nach_oben() -> void:
	for kind: StringName in [SleepSpots.SOFA, SleepSpots.COT, SleepSpots.BED]:
		var xf := BlobSleep.lying(Transform3D(), kind)
		var head := xf * Vector3(0, BlobVisual.BODY_Y + 0.6, 0)
		var feet := xf * Vector3(0, 0, 0)
		assert_lt(head.z, feet.z, "Kopf bei −Z")
		assert_gt(head.y, feet.y, "Kopf liegt etwas höher")
		assert_gt((xf.basis * Vector3.FORWARD).normalized().y, 0.95, "Gesicht nach oben")
		assert_gt(xf.basis.determinant(), 0.0, "nicht gespiegelt")
		var back := xf * Vector3(0, BlobVisual.BODY_Y, BlobSleep.WAIST)
		assert_between(back.y, -0.09, 0.0, "liegt auf und sinkt ein wenig ein")


func test_blob_legt_sich_hin_und_steht_wieder_auf() -> void:
	var blob := Blob.new()
	blob.setup(7, false, Color.CORAL, "Test")
	add_child_autofree(blob)
	blob.sleep.lie(Transform3D(Basis(), Vector3(0, 0.42, 0)), SleepSpots.COT)
	assert_true(blob.sleep.active())
	assert_eq(blob.collision_layer, 0, "im Bett stößt niemand an")
	for _i in 40:
		blob.visual._process(0.05)
	assert_true(blob.sleep.asleep(), "Augen zu")
	assert_almost_eq(blob.visual.face.up, 1.0, 0.02)
	assert_not_null(blob.visual.model.pivot.find_child("schlafmuetze*", false, false), "trägt die Mütze")
	blob.sleep.awake = true
	blob.visual._process(0.05)
	assert_false(blob.sleep.asleep(), "wach, liegt aber noch")
	blob.sleep.rise(Vector3(1.1, 0, 0))
	assert_eq(blob.collision_layer, Blob.LAYER)
	for _i in 20:
		blob.visual._process(0.05)
	assert_eq(blob.sleep.share, 0.0)
	assert_null(blob.visual.model.pivot.find_child("schlafmuetze*", false, false), "Mütze ist weg")


func test_ausgenuechtert() -> void:
	var t := Tipsy.new(1)
	t.set_stage(Tipsy.Stage.WASTED)
	t.drink(0.25)
	t.sleep_off(11.0 * SleepSync.SOBER_PER_H)
	t.step(0.1)
	assert_eq(t.stage, Tipsy.Stage.SOBER, "eine ganze Nacht reicht immer")
	t.set_stage(Tipsy.Stage.WASTED)
	t.sleep_off(1.0 * SleepSync.SOBER_PER_H)
	assert_gt(t.level, 0.5, "eine Stunde nicht")


func test_wecker_nennt_den_grund() -> void:
	assert_string_contains(MorningCard.alarm_text({"type": &"overheat", "site_name": "", "temp": 41.0, "blackout": false})[0], "41")
	assert_string_contains(MorningCard.alarm_text({"type": &"breaker_tripped", "site_name": "", "temp": 0.0, "blackout": true})[0], "outage")
	assert_string_contains(MorningCard.alarm_text({"type": &"breaker_tripped", "site_name": "", "temp": 0.0, "blackout": false})[0], "breaker")


## Genaue Ausmaße des gedrehten Netzes
func _bounds(mesh: Mesh, xf: Transform3D) -> AABB:
	var points: PackedVector3Array = xf * mesh.get_faces()
	var box := AABB(points[0], Vector3.ZERO)
	for p in points:
		box = box.expand(p)
	return box


func _gap(a: Rect2, b: Rect2) -> float:
	var dx := maxf(maxf(a.position.x - b.end.x, b.position.x - a.end.x), 0.0)
	var dz := maxf(maxf(a.position.y - b.end.y, b.position.y - a.end.y), 0.0)
	return Vector2(dx, dz).length()


func test_betraege_auf_der_karte() -> void:
	assert_eq(MorningCard.signed(0.0), Fmt.money(0.0), "kein +€0")
	assert_eq(MorningCard.signed(-0.2), Fmt.money(0.0))
	assert_eq(MorningCard.signed(-12.0), Fmt.money_signed(-12.0))


## Beim Hinausschauen gehen die Lampen aus und danach genau so wieder an.
func test_fensterblick_laesst_das_licht_wie_es_war() -> void:
	var room := Node3D.new()
	var lamp := OmniLight3D.new()
	lamp.light_energy = 1.3
	room.add_child(lamp)
	var walls := RoomLight.add(room, Vector3.ONE, Vector3.ZERO)
	add_child_autofree(room)
	var view := SleepView.new(room)
	add_child_autofree(view)
	view.gaze(true)
	view.show_time(23.5)
	assert_lt(lamp.light_energy, 0.1, "nachts dunkel")
	assert_ne(walls.ambient_color, RoomLight.COLOR)
	view.gaze(false)
	assert_almost_eq(lamp.light_energy, 1.3, 0.0001)
	assert_eq(walls.ambient_color, RoomLight.COLOR)
	assert_almost_eq(walls.ambient_color_energy, 0.3, 0.0001)
	assert_gt(SleepView.outside_light(6.9).a, SleepView.outside_light(1.0).a, "morgens heller als nachts")
	assert_gt(SleepView.outside_light(1.0).b, SleepView.outside_light(1.0).r, "nachts blau")


## Die vier Betten in Nr. 42: Wer aufsteht, steht frei in demselben Zimmer.
func test_aus_jedem_bett_in_nummer_42_steht_man_im_zimmer_auf() -> void:
	var house := House42.new()
	add_child_autofree(house)
	var sleep: SleepSync = autofree(SleepSync.new(house))
	var blob := Blob.new()
	blob.setup(7, false, Color.CORAL, "Test")
	add_child_autofree(blob)
	await wait_physics_frames(2)
	for i in HousePlan.beds().size():
		var bed := HousePlan.beds()[i]
		var at := sleep.exit_point(bed, blob)
		assert_eq(HousePlan.room_at(at - HousePlan.ORIGIN), HousePlan.room_at(bed.origin - HousePlan.ORIGIN), "Bett %d" % i)
		assert_almost_eq(at.y - HousePlan.ORIGIN.y, HousePlan.FLOOR, 0.05, "Bett %d: steht auf dem Boden" % i)
		assert_lt(at.distance_to(bed.origin), 2.4, "Bett %d" % i)


func test_die_welt_meldet_die_betten_an() -> void:
	SleepSpots.clear()
	for bed: Transform3D in HousePlan.beds():
		SleepSpots.register(bed, SleepSpots.BED)
	assert_eq(SleepSpots.all().size(), 4, "jedes Bett ist ein eigener Schlafplatz")
	SleepSpots.clear()
