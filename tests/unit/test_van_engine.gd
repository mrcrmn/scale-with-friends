extends GutTest
## Motor, Automatik und Klang am fahrenden Van, beim Fahrer und bei einem Mitspieler, der nur die
## Netzpakete bekommt.

const PACKET := 4                ## Physikschritte je Netzpaket (30 je Sekunde)

var _van: Van
var _ups := 0


func before_each() -> void:
	Van.ensure_input_actions()
	var ground := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(400, 1, 2000)
	col.shape = shape
	col.position = Vector3(0, -0.5, 0)
	ground.add_child(col)
	add_child_autofree(ground)
	_van = _new_van(Vector3(0, 0.3, 0))
	_ups = 0


func _new_van(pos: Vector3) -> Van:
	var v := Van.new()
	add_child_autofree(v)
	v.global_position = pos
	return v


func test_vollgas_schaltet_und_mitspieler_hoeren_es() -> void:
	var guest := _new_van(Vector3(30, 0.3, 0))
	guest.scripted = true   # ohne Welt: folgt nur den Paketen
	guest.seats.sit(1, 0)
	guest.set_simulating(false)
	guest.collision_layer = 0
	guest._engine.mix.shifted.connect(func(up: bool, _s: float) -> void: _ups += int(up))
	_van.collision_mask = 1
	await wait_physics_frames(60)
	_van.auto_input = {"throttle": 1.0}
	var gears := [1]
	var top := 0.0
	for i in 130:
		await wait_physics_frames(PACKET)
		var s := _van.net_state()
		assert_eq(s.size(), 6, "Netzformat unverändert")
		guest.apply_net_state(s[0] + Vector3(30, 0, 0), s[1], s[2], s[3], s[4], s[5])
		top = maxf(top, _van.rpm)
		if _van.gear != gears[-1]:
			gears.append(_van.gear)
	assert_eq(gears, [1, 2, 3], "nach gut 4 s im dritten Gang")
	assert_lt(top, _van.gearbox.redline - 300.0, "ohne den Begrenzer zu treffen")
	assert_eq(_ups, 2, "Mitspieler hört beide Gangwechsel")
	assert_eq(guest.gear, 3, "und sieht den Gang im Tacho")


func test_motor_laeuft_nur_mit_fahrer() -> void:
	await wait_physics_frames(5)
	assert_false(_van._engine.playing)
	_van.seats.sit(1, 0)
	await wait_physics_frames(90)
	assert_true(_van._engine.playing, "nach dem Anlassen laufen die Schleifen")
	assert_eq(_van._engine.mix.phase, EngineMix.Phase.RUN)
	_van.seats.leave(1)
	await wait_physics_frames(90)
	assert_false(_van._engine.playing, "ohne Fahrer aus")


func test_kabine_klingt_gedaempfter_als_draussen() -> void:
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.make_current()
	var bus := AudioServer.get_bus_index(EngineSound.BUS)
	assert_gt(bus, 0, "eigener Bus")
	var filter := AudioServer.get_bus_effect(bus, 0) as AudioEffectLowPassFilter
	cam.global_position = _van.global_transform * Vector3(-0.42, 1.55, -0.45)
	await wait_physics_frames(40)
	assert_almost_eq(filter.cutoff_hz, EngineSound.CUTOFF_INSIDE, 5.0, "innen")
	cam.global_position = _van.global_transform * Vector3(0, 2.5, 7.0)
	await wait_physics_frames(40)
	assert_almost_eq(filter.cutoff_hz, EngineSound.CUTOFF_OUTSIDE, 50.0, "Außenkamera")


func test_bremse_und_rueckwaerts_ohne_verzoegerung() -> void:
	_van.auto_input = {"throttle": 1.0}
	await wait_physics_frames(200)
	_van.auto_input = {"brake": 1.0}
	await wait_physics_frames(2)
	assert_eq(_van.brake, 1.0, "Bremse sofort voll")
	assert_eq(_van.throttle, 0.0, "Gas sofort weg")
	await wait_physics_frames(300)
	assert_eq(_van.gear, -1)
	assert_lt(_van.speed, -2.0)
	_van.auto_input = {"throttle": 1.0}
	await wait_physics_frames(300)
	assert_gte(_van.gear, 1)
	assert_gt(_van.speed, 2.0, "wieder vorwärts")
