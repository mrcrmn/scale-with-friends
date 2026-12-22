extends GutTest
## Schäden am fahrenden Van: Treffer erkennen, anzeigen, verteilen. Mit echter Physik auf dem Prüfstand.

const FAST := 10


class FakeTraffic:
	extends Node3D
	var visuals := {}


class FakeWorld:
	extends Node3D
	var van: Van
	var traffic := FakeTraffic.new()
	var damage: DamageSync
	var blobs := {}
	var hud = null

	func _init() -> void:
		add_child(traffic)


var bench: DriveBench
var _hz := 0
var _steps := 0


func before_all() -> void:
	_hz = Engine.physics_ticks_per_second
	_steps = Engine.max_physics_steps_per_frame


func before_each() -> void:
	Van.ensure_input_actions()
	DriveBench.hurry(FAST)
	bench = DriveBench.new()
	add_child_autofree(bench)
	bench.ground()


func after_each() -> void:
	Engine.physics_ticks_per_second = _hz
	Engine.max_physics_steps_per_frame = _steps
	Engine.time_scale = 1.0


## Mit diesem Tempo geradeaus in eine Wand.
func _crash(kmh: float, wall := Vector3(20, 4, 1), at := Vector3(0, 2, -7.0)) -> CarDamage:
	await bench.fresh()
	await bench.roll_at(kmh)
	bench._solid(BoxShape3D.new(), wall, bench.van.global_position + at)
	await bench.hold(1.2)
	return bench.van.damage.state


func test_fahren_springen_und_landen_macht_keine_beulen() -> void:
	await bench.fresh()
	bench.van.global_position.y += 1.2
	await bench.hold(1.0)
	await bench.roll_at(60.0)
	await bench.run(1.5, func(_t: float) -> Dictionary: return {"brake": 1.0})
	assert_true(bench.van.damage.state.is_empty())
	assert_null(bench.van.model.part(&"Body").get_surface_override_material(0) as ShaderMaterial, "heiles Blech behält sein Material")


func test_aufprall_dellt_die_front_ein() -> void:
	var slow := await _crash(5.0)
	assert_true(slow.is_empty() or slow.total() < 0.25, "Anstupsen beim Parken: höchstens ein Kratzer")
	var soft := await _crash(20.0)
	var soft_total := soft.total()
	assert_gt(soft.power.size(), 0, "20 km/h gegen die Wand")
	var hard := await _crash(50.0)
	assert_gt(hard.total(), soft_total * 1.5, "schneller heißt schlimmer")
	for i in hard.power.size():
		assert_lt(hard.at[i].z, -2.0, "vorn")
		assert_gt(hard.dir[i].z, 0.7, "nach hinten gedrückt")
	assert_ne(hard.parts.stage(&"BumperFront"), LooseParts.Stage.FIXED, "Stoßstange hält das nicht aus")
	assert_eq(hard.parts.stage(&"BumperRear"), LooseParts.Stage.FIXED)


func test_pfosten_trifft_nur_eine_ecke() -> void:
	var d := await _crash(30.0, Vector3(0.3, 4, 0.3), Vector3(0.7, 2, -7.0))
	assert_gt(d.power.size(), 0)
	assert_gt(d.at[0].x, 0.3, "rechts, wo der Pfosten steht")


func test_ladung_verbeult_nichts() -> void:
	await bench.fresh(Vector3(0, 0.05, 0), 0.0, true)
	await bench.roll_at(50.0)
	await bench.run(3.0, func(_t: float) -> Dictionary: return {"brake": 1.0})
	assert_true(bench.van.damage.state.is_empty(), "Kisten rutschen im Laderaum")


## Reine Optik: Gewicht, Kollision und Fahrwerte bleiben, wie sie waren.
func test_schaeden_aendern_nichts_am_fahren() -> void:
	var speeds := []
	for hurt: bool in [false, true]:
		await bench.fresh()
		var van := bench.van
		if hurt:
			for x: float in [-0.6, 0.0, 0.6]:
				van.damage.hit(van.to_global(Vector3(x, 0.7, -2.4)), van.global_basis.z, 1.0)
				van.damage.hit(van.to_global(Vector3(x, 0.7, 2.4)), -van.global_basis.z, 1.0)
			assert_eq(van.damage.state.parts.stage(&"BumperFront"), LooseParts.Stage.OFF)
		var cols := van.find_children("*", "CollisionShape3D", false, false).size()
		await bench.run(3.0, func(_t: float) -> Dictionary: return {"throttle": 1.0, "steer": 0.3})
		speeds.append([snappedf(bench.flat_speed(), 0.01), van.mass, cols])
	assert_eq(speeds[1], speeds[0])


func test_van_zeigt_beulen_verliert_teile_und_wird_wieder_heil() -> void:
	await bench.fresh()
	var van := bench.van
	var whole := van.model.part(&"BumperFront").mesh
	van.damage.hit(van.to_global(Vector3(0.3, 0.6, -2.4)), van.global_basis.z, 0.6)
	assert_true(van.model.part(&"BumperFront").get_surface_override_material(0) is ShaderMaterial, "eigene Fassung mit Dellen")
	assert_false(van.model.pose_of(&"BumperFront").is_equal_approx(van.model.rest(&"BumperFront")), "hängt schief")
	assert_true(van.model.part(&"BumperFront").visible)
	van.damage.hit(van.to_global(Vector3(0.3, 0.6, -2.4)), van.global_basis.z, 0.9)
	assert_false(van.model.part(&"BumperFront").visible, "abgefallen")
	assert_not_null(get_tree().root.find_child("LostPart", true, false), "liegt auf der Straße")
	while not van.damage.settled():
		await wait_process_frames(2)
	assert_gt(van.model.part(&"Hood").mesh.get_faces().size(), (van.damage._whole[&"Hood"] as Mesh).get_faces().size(), "Haube verfeinert")
	van.damage.state.clear()
	van.damage.show_state()
	assert_true(van.model.part(&"BumperFront").visible)
	assert_true(van.model.part(&"BumperFront").get_surface_override_material(0) is StandardMaterial3D, "wieder das gemeinsame Material")
	assert_true(van.model.pose_of(&"BumperFront").is_equal_approx(van.model.rest(&"BumperFront")))
	assert_almost_eq(van.model.part(&"BumperFront").mesh.get_aabb().size.x, whole.get_aabb().size.x, 0.001)
	for l in get_tree().root.find_children("LostPart", "", true, false):
		l.queue_free()


## So meldet es auch, wer nur die Fahrtrichtung kennt (umgefahrene Schilder).
func test_treffer_drueckt_immer_nach_innen() -> void:
	await bench.fresh()
	var van := bench.van
	van.damage.hit(van.to_global(Vector3(0.4, 0.7, -2.4)), -van.global_basis.z, 0.4)
	van.damage.hit(van.to_global(Vector3(0.98, 0.9, 0.3)), van.global_basis.x, 0.4)
	assert_gt(van.damage.state.dir[0].z, 0.95)
	assert_lt(van.damage.state.dir[1].x, -0.95)


func test_nur_wer_rechnet_meldet_treffer() -> void:
	await bench.fresh()
	var van := bench.van
	van.set_simulating(false)
	van.damage.hit(van.global_position, Vector3.RIGHT, 1.0)
	assert_true(van.damage.state.is_empty(), "sonst zählte jeder Treffer bei zwei Spielern doppelt")


# --- Verteilen ---------------------------------------------------------------------------------

func _world() -> FakeWorld:
	var w := FakeWorld.new()
	w.van = Van.new()
	w.add_child(w.van)
	w.damage = DamageSync.new(w)
	w.add_child(w.damage)
	add_child_autofree(w)
	return w


func _car(w: FakeWorld, id: int, at: Vector3) -> TrafficVisual:
	var c := TrafficCar.new(0, 5)
	c.id = id
	var v := TrafficVisual.new(c)
	w.traffic.visuals[id] = v
	w.traffic.add_child(v)
	v.position = at
	return v


func test_nachzuegler_und_spielstand_sehen_dasselbe() -> void:
	var a := _world()
	_car(a, 12, Vector3(0, 0, -5))
	a.damage.report(DamageSync.VAN, Vector3(0.2, 0.7, -2.4), Vector3(0, 0, 1), 0.8)
	a.damage.report(12, Vector3(0.9, 0.7, 0.4), Vector3(-1, 0, 0), 0.5)
	var b := _world()
	b.damage.apply_snapshot(a.damage.snapshot())
	assert_eq(b.van.damage.state.pack(), a.van.damage.state.pack(), "Van")
	assert_eq((b.damage.cars[12] as CarDamage).pack(), (a.damage.cars[12] as CarDamage).pack(), "Verkehrsauto")
	assert_true(b.van.model.part(&"Hood").get_surface_override_material(0) is ShaderMaterial, "und zeigt es auch")
	# Das Auto kommt beim Gast erst später auf den Bildschirm
	var late := _car(b, 12, Vector3(0, 0, -5))
	assert_null(late._skin)
	b.damage.dress(late)
	assert_not_null(late._skin)
	var c := _world()
	c.damage.apply_save(a.damage.to_save())
	assert_eq(c.van.damage.state.pack(), a.van.damage.state.pack(), "Spielstand")
	c.damage.apply_save(null)
	assert_true(c.van.damage.state.is_empty(), "alter Spielstand ohne Schäden")


func test_verkehrsautos_nur_in_der_naehe_und_nur_solange_es_sie_gibt() -> void:
	var w := _world()
	_car(w, 7, Vector3(0, 0, -200))
	_car(w, 8, Vector3(0, 0, -5))
	for id: int in [7, 8, 99]:
		w.damage.report(id, Vector3(0.9, 0.7, 0), Vector3(-1, 0, 0), 0.5)
	assert_eq(w.damage.cars.keys(), [8], "zu weit weg oder unbekannt zählt nicht")
	w.damage.forget(8)
	assert_true(w.damage.cars.is_empty())
	w.damage._take(8, PackedByteArray(), false)
	assert_true(w.damage.cars.is_empty(), "so sagt es der Host den Gästen")


func test_reparieren_nur_am_werkzeugwagen() -> void:
	var p := RepairPoint.new()
	add_child_autofree(p)
	p.global_position = Vector3(40, 0, 0)
	assert_true(RepairPoint.serves(get_tree(), Vector3(41, 0, 1), Vector3(46, 0, 0)))
	assert_false(RepairPoint.serves(get_tree(), Vector3(41, 0, 1), Vector3(80, 0, 0)), "Van zu weit weg")
	assert_false(RepairPoint.serves(get_tree(), Vector3(55, 0, 1), Vector3(46, 0, 0)), "Spieler zu weit weg")


func test_reparatur_kostet_wenig() -> void:
	var w := _world()
	assert_eq(w.damage.price(), 0)
	w.damage.report(DamageSync.VAN, Vector3(0.98, 0.7, 0), Vector3(-1, 0, 0), 0.1)
	assert_between(w.damage.price(), 25, 60, "Kratzer")
	w.damage.demo_van(1.0)
	assert_between(w.damage.price(), 200, 600, "rundum Schrott")
	assert_eq(w.damage.price() % 5, 0)
