extends GutTest
## Fahrverhalten des Vans: feste Manöver auf dem Prüfstand (tests/support/drive_bench.gd) mit
## großzügigen Grenzen. Schlägt etwas fehl, zeigt tools/drive_bench.gd die Messwerte im Einzelnen,
## die Stellschrauben stehen in vehicles/van/van_tuning.gd.

const FAST := 10                   ## Zeitraffer, die Schrittweite der Physik bleibt gleich


## Belag, wie ihn die Bodenarten später als Resource liefern
class Gravel:
	extends Resource
	var grip := 0.78
	var roll := 0.045
	var bump := 0.007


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


func test_zieht_munter_aber_nicht_wie_ein_sportwagen() -> void:
	var r := await bench.accelerate(false, 15.0)
	assert_between(r.t50, 2.8, 5.0, "0–50 leer")
	assert_between(r.t100, 9.0, 16.0, "0–100 leer")


func test_voll_beladen_ist_er_spuerbar_traeger() -> void:
	var empty := await bench.accelerate(false, 6.0)
	var full := await bench.accelerate(true, 8.0)
	assert_between(full.t50 / empty.t50, 1.15, 1.7, "0–50 beladen im Verhältnis zu leer")


func test_bremst_gerade_und_nickt_dabei() -> void:
	var r := await bench.brake_from(50.0)
	assert_between(r.dist, 9.0, 14.0, "Bremsweg aus 50")
	assert_between(r.dive, 1.5, 5.0, "Nicken in Grad")
	assert_lt(r.yaw, 3.0, "zieht nicht zur Seite")
	var full := await bench.brake_from(50.0, true)
	assert_between(full.dist, r.dist, 18.0, "beladen etwas länger")


func test_volleinschlag_bei_60_wirft_ihn_nicht_ab() -> void:
	var r := await bench.full_lock(60.0)
	assert_lt(r.t63, 0.4, "spricht sofort an")
	assert_gt(r.lat, 0.65, "Querbeschleunigung in g")
	assert_gt(r.speed, 45.0, "schiebt nicht und bremst sich nicht aus")
	assert_lt(r.beta, 12.0, "rutscht ohne Handbremse nicht weg")
	assert_between(r.roll, 2.5, 8.0, "legt sich sichtbar, aber nicht bedrohlich")


func test_beladen_kippt_er_in_der_schnellsten_kurve_nicht() -> void:
	var r := await bench.full_lock(90.0, true)
	assert_gt(r.up, 0.95)


func test_lenkung_ist_schnell_im_ort_und_ruhig_auf_der_landstrasse() -> void:
	var town := await bench.tap(50.0)
	var road := await bench.tap(90.0)
	assert_gt(town.turn, 0.8, "kurz antippen bewegt ihn")
	assert_lt(road.turn, town.turn, "bei Tempo weniger")
	var r := await bench.let_go(90.0)
	assert_lt(r.straight, 0.8, "loslassen: fährt schnell wieder geradeaus")


func test_vom_gas_in_der_kurve_dreht_er_sich_nicht() -> void:
	for braking: bool in [false, true]:
		var r := await bench.lift_off(60.0, braking)
		assert_lt(r.beta, 15.0, "Schwimmwinkel, Bremse %s" % braking)
		assert_gt(r.up, 0.97)


func test_handbremse_dreht_ihn_und_er_faengt_sich() -> void:
	for loaded: bool in [false, true]:
		var r := await bench.handbrake_turn(60.0, 0.9, loaded)
		assert_between(r.turned, 45.0, 200.0, "gedreht")
		assert_gt(r.beta, 25.0, "steht quer")
		assert_lt(r.caught, 2.4, "nach dem Loslassen wieder gerade")
		assert_gt(r.up, 0.93, "bleibt auf den Rädern")


func test_drift_laesst_sich_halten() -> void:
	var r := await bench.drift(55.0)
	assert_gt(r.time, 1.2, "Sekunden quer")
	assert_lt(r.beta, 60.0, "kein Dreher")
	assert_lt(r.end, 8.0, "am Ende wieder gerade")


func test_bordstein_und_kuppe() -> void:
	var c := await bench.curb(20.0)
	assert_true(c.over, "kommt über den Bordstein")
	assert_lt(c.jolt, 2.5, "Schlag in g")
	for loaded: bool in [false, true]:
		var r := await bench.crest(80.0, loaded)
		assert_between(r.air, 0.15, 1.2, "hebt kurz ab")
		assert_gt(r.up, 0.88, "landet auf den Rädern")
		assert_gt(r.kept, 0.7, "und fährt weiter")


func test_schlagloecher_rumpeln_nur() -> void:
	for e: Array in [[30.0, false], [60.0, true], [90.0, false]]:
		var r := await bench.potholes(e[0], e[1])
		assert_gt(r.dip, 0.05, "Rad trifft die Mulde")
		assert_between(r.jolt, 0.1, 2.5, "Schlag in g bei %d km/h" % e[0])
		assert_gt(r.up, 0.99, "bleibt gerade")
		assert_lt(r.wide, 0.35, "bleibt in der Spur")
		assert_gt(r.kept, 0.85, "verliert kaum Tempo")
		assert_gt(r.tilt, 0.97, "Ladung kippt nicht")


func test_beladen_am_berg_auf_asphalt_und_schotter() -> void:
	var r := await bench.hill(0.18, true)
	assert_lt(r.idle_roll, 0.1, "rollt ohne Bremse nicht weg")
	assert_lt(r.back, 0.1, "rollt beim Anfahren nicht zurück")
	assert_gt(r.speed, 20.0, "18 % Asphalt nach 6 s")
	bench.surface = Gravel.new()
	r = await bench.hill(0.18, true)
	assert_lt(r.back, 0.15)
	assert_gt(r.speed, 15.0, "18 % Schotter nach 6 s")


## Wer aus dem rollenden Van aussteigt, sieht ihn nach etwa zwei Sekunden stehen, auch am Hang.
func test_ohne_fahrer_bremst_er_sanft_und_bleibt_stehen() -> void:
	for e: Array in [[0.0, false], [0.0, true], [0.18, false]]:
		var r := await bench.abandoned(15.0, e[0], e[1])
		var what := "Gefälle %d %%, beladen %s" % [e[0] * 100.0, e[1]]
		assert_between(r.time, 1.4, 2.7, "steht nach s, " + what)
		assert_lt(r.dive, 3.0, "nickt nicht wie bei einer Vollbremsung, " + what)
		assert_lt(r.creep, 0.05, "rollt danach nicht wieder an, " + what)


func test_bei_hohem_tempo_rollt_er_noch_ein_stueck() -> void:
	var r := await bench.abandoned(50.0)
	assert_between(r.dist, 30.0, 55.0, "Auslauf aus 50")
	var free := await bench.abandoned(50.0, 0.0, false, true)
	assert_gt(free.speed, 20.0, "Park & Fly: Mit free_roll bremst nichts")


## Der Gast fuhr und steigt aus: Der Host übernimmt mitten im Rollen und muss ihn anhalten. Wer daneben
## sitzen bleibt, ändert daran nichts.
func test_nach_dem_aussteigen_des_gastes_haelt_der_host_den_van_an() -> void:
	for passenger: int in [0, 7]:
		await bench.fresh()
		var van := bench.van
		van.auto_input = {}
		van.seats.set_all(PackedInt32Array([5, passenger]))
		van.set_simulating(false)
		var pos := van.global_position
		var v := Vector3(0, 0, -15.0 / 3.6)
		for i in 60:
			pos += v * DriveBench.TICK
			van.apply_net_state(pos, Quaternion.IDENTITY, v, 0.0, 1100.0, 0.4)
			await bench.hold(DriveBench.TICK)
		van.seats.leave(5)
		assert_eq(van.seats.authority(), 1, "jetzt rechnet der Host")
		van.set_simulating(true)
		await bench.hold(0.2)
		assert_gt(bench.flat_speed(), 2.5, "übernimmt den Schwung")
		await bench.hold(2.6)
		assert_lt(bench.flat_speed(), 0.1, "steht")


func test_weicher_boden_bremst_schlechter_und_rutscht_eher() -> void:
	var road := await bench.brake_from(50.0)
	bench.surface = Van.Surface.GRASS
	var grass := await bench.brake_from(50.0)
	assert_gt(grass.dist, road.dist * 1.15, "Bremsweg auf Gras")
	bench.surface = Gravel.new()
	await bench.fresh()
	await bench.roll_at(50.0)
	await bench.hold(1.0)
	assert_almost_eq(bench.van.wheels[0].grip, 0.78, 0.001, "Belag darf auch eine Resource sein")
	assert_gt(bench.van.feel.rumble, 0.5, "Schotter rüttelt")


## Im Pedal pulsiert das ABS nur bei einer Vollbremsung auf rutschigem Boden.
func test_abs_spuert_man_nur_auf_rutschigem_boden() -> void:
	assert_eq(await _abs_share(Van.Surface.ASPHALT, 1.0), 0.0, "Vollbremsung auf Asphalt")
	assert_eq(await _abs_share(Gravel.new(), 0.8), 0.0, "auf Schotter nicht ganz durchgetreten")
	assert_gt(await _abs_share(Gravel.new(), 1.0), 0.3, "Vollbremsung auf Schotter")


func _abs_share(surface: Variant, pedal: float) -> float:
	bench.surface = surface
	await bench.fresh(Vector3(0, 0.05, 1000))
	await bench.roll_at(50.0)
	var n := [0, 0]
	await bench.run(8.0, func(_t: float) -> Dictionary: return {"brake": pedal}, func(_t: float) -> bool:
		n[0] += 1
		n[1] += int(bench.van._abs)
		return bench.flat_speed() < 3.0)
	return float(n[1]) / n[0]


## Klappen zu: Weder Handbremswende noch Kuppe wirft etwas aus dem Laderaum.
func test_ladung_bleibt_bei_geschlossenen_klappen_drin() -> void:
	await bench.handbrake_turn(60.0, 0.9, true)
	_all_aboard("nach der Handbremswende")
	await bench.crest(80.0, true)
	_all_aboard("nach der Kuppe")


func _all_aboard(when: String) -> void:
	for c in bench.crates:
		assert_true(bench.van.in_cargo(c.global_position), "%s %s" % [c.data.id, when])
	assert_eq(bench.van.cargo.count, DriveBench.FULL_LOAD.size(), when)


## Ein Mitspieler sieht den Van aus Paketen, die unregelmäßig kommen und mal ausfallen. Van und Ladung
## reisen getrennt. Der Van darf nicht rucken, die Kiste nicht durch den Laderaum wandern.
func test_mitspieler_sieht_ruhige_fahrt_mit_fester_ladung() -> void:
	await bench.fresh(Vector3(0, 0.05, 0), 0.0, true)
	var van := bench.van
	var crate: Prop = bench.crates[0]
	var world := FakeWorld.new()
	world.van = van
	world.props[crate.uid()] = crate
	add_child_autofree(world)
	var sync := WorldSync.new(world)
	world.add_child(sync)
	van.set_simulating(false)
	sync.owners[crate.uid()] = 2
	sync.apply_authority(crate)
	var from := van.global_position
	var home := van.global_transform.affine_inverse() * crate.global_transform
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var next := [0, 0]
	var last := from
	var slow := INF
	var quick := 0.0
	var drift := 0.0
	for i in 600:
		var t := i / 120.0
		# Paket vom Zeitpunkt t − Laufzeit; Laufzeit 20 bis 80 ms
		var late := rng.randf_range(0.02, 0.08)
		if i >= next[0]:
			next[0] = i + rng.randi_range(3, 7)
			van.apply_net_state(from + Vector3(0, 0, -23.0 * (t - late)), Quaternion.IDENTITY, Vector3(0, 0, -23.0), 0.0, 2000.0, 0.5)
		if i >= next[1]:
			next[1] = i + rng.randi_range(5, 9)
			sync._set_target(crate.uid(), home.origin, home.basis.get_rotation_quaternion(), Vector3(0, 0, -23.0), true)
		await get_tree().physics_frame
		if t > 1.5:
			var v := (van.global_position - last).length() * 120.0
			slow = minf(slow, v)
			quick = maxf(quick, v)
			drift = maxf(drift, van.to_local(crate.global_position).distance_to(home.origin))
		last = van.global_position
	assert_between(slow, 17.0, 23.5, "kleinstes sichtbares Tempo")
	assert_between(quick, 22.5, 29.0, "größtes sichtbares Tempo")
	assert_lt(drift, 0.02, "Kiste liegt fest im Laderaum")
	assert_almost_eq(van.feel.speed, 23.0, 1.5, "Kamera und Figur rechnen mit dem sichtbaren Tempo")


class FakeWorld:
	extends Node
	var van: Van
	var local_blob: Blob = null
	var props := {}

	func prop(uid: int) -> Prop:
		return props.get(uid)

	func all_props() -> Array:
		return props.values()
