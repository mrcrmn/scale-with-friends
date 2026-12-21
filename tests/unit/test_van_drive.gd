extends GutTest
## Fahrtest: Van auf einer flachen Platte, Gas per auto_input.

var _floor: StaticBody3D
var _van: Van


func before_each() -> void:
	Van.ensure_input_actions()
	_floor = StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(400, 1, 400)
	col.shape = shape
	col.position = Vector3(0, -0.5, 0)
	_floor.add_child(col)
	add_child_autofree(_floor)
	_van = Van.new()
	add_child_autofree(_van)
	_van.global_position = Vector3(0, 0.3, 0)


func test_steht_ruhig_auf_den_raedern() -> void:
	_van.auto_input = {"handbrake": 1.0}
	await wait_physics_frames(240)
	assert_gt(_van.global_basis.y.dot(Vector3.UP), 0.99, "steht aufrecht")
	assert_lt(_van.linear_velocity.length(), 0.2, "kommt zur Ruhe")
	assert_between(_van.global_position.y, -0.3, 0.4, "Federn tragen ihn")


func test_faehrt_mit_gas_vorwaerts() -> void:
	await wait_physics_frames(120)
	var start := _van.global_position
	var fwd := -_van.global_basis.z
	_van.auto_input = {"throttle": 1.0}
	await wait_physics_frames(360)
	assert_gt(_van.km_h(), 25.0, "nach 3 s Vollgas schneller als 25 km/h")
	assert_gt((_van.global_position - start).dot(fwd), 8.0, "fährt nach vorn")
	assert_gt(_van.global_basis.y.dot(Vector3.UP), 0.95, "bleibt auf den Rädern")


func test_lenkt_und_bremst() -> void:
	await wait_physics_frames(120)
	_van.auto_input = {"throttle": 1.0}
	await wait_physics_frames(240)
	var yaw := _van.global_rotation.y
	_van.auto_input = {"throttle": 0.4, "steer": 1.0}
	await wait_physics_frames(120)
	assert_gt(absf(angle_difference(yaw, _van.global_rotation.y)), 0.3, "dreht beim Lenken")
	# Bremse: in unter einer Sekunde fast im Stand, danach legt S den Rückwärtsgang ein
	_van.auto_input = {"brake": 1.0}
	var slowest := 999.0
	for i in 24:
		await wait_physics_frames(5)
		slowest = minf(slowest, _van.km_h())
	assert_lt(slowest, 3.0, "bremst innerhalb einer Sekunde fast bis zum Stand")
	await wait_physics_frames(120)
	assert_eq(_van.gear, -1, "danach Rückwärtsgang")
	assert_lt(_van.speed, -1.0, "rollt rückwärts")


func test_heckklappe_schliesst_den_laderaum() -> void:
	var gate: MeshInstance3D = _van.model.part(&"Tailgate")
	assert_true(_van.panels[Van.Flap.TRUNK], "startet offen")
	assert_true(_van.panel_cols[Van.Flap.TRUNK].disabled, "offen: keine Wand hinten")
	_van.set_panel(Van.Flap.TRUNK, false, true)
	assert_false(_van.panel_cols[Van.Flap.TRUNK].disabled, "zu: Klappe hält die Ladung")
	assert_almost_eq(gate.rotation.x, 0.0, 0.001, "Klappe hängt senkrecht")
	_van.set_panel(Van.Flap.TRUNK, true, true)
	assert_almost_eq(gate.rotation.x, VanModel.GATE_OPEN, 0.001, "Klappe steht hoch")


func test_schiebetuer_und_haube_gehen_auf() -> void:
	var door: MeshInstance3D = _van.model.part(&"SlideDoor")
	var shut := door.position
	assert_false(_van.panel_cols[Van.Flap.SLIDE].disabled, "zu: Wand rechts")
	_van.set_panel(Van.Flap.SLIDE, true, true)
	assert_true(_van.panel_cols[Van.Flap.SLIDE].disabled, "offen: man kommt von der Seite an die Ladung")
	assert_almost_eq(door.position.z - shut.z, VanModel.SLIDE_BACK, 0.001, "Tür liegt hinten an der Bordwand")
	_van.set_panel(Van.Flap.HOOD, true, true)
	assert_almost_eq(_van.model.part(&"Hood").rotation.x, VanModel.HOOD_OPEN, 0.001, "Haube steht offen")
	_van.apply_panels([false, false, false])
	assert_eq(_van.panels, [false, false, false] as Array[bool], "alles zu")
	assert_almost_eq(door.position.distance_to(shut), 0.0, 0.001, "Tür sitzt wieder im Rahmen")


func test_blick_erkennt_klappe_tuer_und_haube() -> void:
	var xf := _van.global_transform
	assert_eq(_van.panel_at(xf * Vector3(0, 1.0, 2.35)), Van.Flap.TRUNK, "Klappe")
	assert_eq(_van.panel_at(xf * Vector3(0.3, 0.6, 1.8)), Van.Flap.TRUNK, "hinterer Laderaum")
	assert_eq(_van.panel_at(xf * Vector3(0.97, 1.2, 0.5)), Van.Flap.SLIDE, "Schiebetür")
	assert_eq(_van.panel_at(xf * Vector3(0.0, 1.0, -2.0)), Van.Flap.HOOD, "Motorhaube")
	assert_eq(_van.panel_at(xf * Vector3(0.97, 1.2, -0.3)), -1, "Beifahrertür")
	assert_eq(_van.panel_at(xf * Vector3(-0.97, 1.2, 0.5)), -1, "links ist keine Schiebetür")
	assert_eq(_van.panel_at(Vector3.INF), -1, "nichts im Blick")
	# Offene Schiebetür: der Blick von rechts geht hinein und trifft erst die linke Wand
	_van.set_panel(Van.Flap.SLIDE, true, true)
	assert_eq(_van.panel_at(xf * Vector3(1.0, 1.2, 1.5), xf * Vector3(1.9, 0, 1.0)), Van.Flap.SLIDE, "Tür steht jetzt hinten")


func test_hinter_dem_van_schaltet_e_immer_die_heckklappe() -> void:
	var xf := _van.global_transform
	var feet := xf * Vector3(0.2, 0.0, 3.3)
	var ahead := xf.basis * Vector3(0, 0, -1)
	for open: bool in [true, false]:
		_van.set_panel(Van.Flap.TRUNK, open, true)
		assert_true(_van.trunk_in_reach(feet, ahead), "geradeaus")
		assert_true(_van.trunk_in_reach(feet, (ahead + Vector3.UP * 1.5).normalized()), "hoch zur Klappe")
		assert_eq(_van.panel_at(Vector3.INF, feet), Van.Flap.TRUNK, "leerer Laderaum: Blick trifft nichts")
		assert_eq(_van.panel_at(xf * Vector3(0, 1.0, 0.1), feet), Van.Flap.TRUNK, "Blick bis zum Gitter")
	# Wo man sie zu greifen bekommt, kann man sie auch wieder schließen
	assert_true(_van.trunk_in_reach(xf * Vector3(0, 0, VanBody.GATE_HINGE.z + Blob.REACH), ahead), "gleiche Reichweite auf und zu")
	assert_false(_van.trunk_in_reach(feet, -ahead), "vom Van weg")
	assert_false(_van.trunk_in_reach(xf * Vector3(0, 0, 5.5), ahead), "zu weit weg")
	assert_false(_van.trunk_in_reach(xf * Vector3(2.0, 0, 1.0), ahead), "neben dem Van")


## Mit echtem Blob: zu, auf, zu, jeweils mit Hinweis, egal ob man geradeaus oder hoch schaut.
func test_blob_findet_die_heckklappe_offen_und_zu() -> void:
	var blob := Blob.new()
	add_child_autofree(blob)
	blob.global_position = _van.global_transform * Vector3(0.0, -0.2, 3.2)
	await wait_physics_frames(2)
	for open: bool in [true, false, true]:
		_van.set_panel(Van.Flap.TRUNK, open, true)
		await wait_physics_frames(2)
		blob._update_focus()
		assert_eq(blob.focus, _van, "Van im Blick, Klappe %s" % ("offen" if open else "zu"))
		assert_eq(blob.prompt, tr("E: Close trunk") if open else tr("E: Open trunk"))


func test_raeder_nehmen_die_aufhaengung_mit() -> void:
	_van.auto_input = {"handbrake": 1.0}
	await wait_physics_frames(120)
	var w := _van.wheels[1]
	var hub: Vector3 = w.mount - Vector3.UP * w.length
	assert_almost_eq(_van.model.pose_of(&"WheelFR").origin.distance_to(hub), 0.0, 0.001, "Rad sitzt am Federbein")
	assert_almost_eq(_van.model.pose_of(&"KnuckleR").origin.distance_to(hub), 0.0, 0.001, "Radträger auch")


func test_explosionsansicht_faellt_beim_einsteigen_zusammen() -> void:
	_van.set_exploded(true)
	await wait_physics_frames(3)
	assert_true(_van.exploded, "bleibt auseinander, solange niemand einsteigt")
	_van.seats.sit(1, 0)
	await wait_physics_frames(2)
	assert_false(_van.exploded, "setzt sich zusammen, wenn jemand einsteigt")
