extends GutTest
## Rack und Simulation bleiben deckungsgleich.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")


func _setup() -> Array:
	return [RackModel.new(), GameSim.new(Fixture.config())]


func test_server_und_gpu_landen_im_pool() -> void:
	var r: Array = _setup()
	var model: RackModel = r[0]
	var sim: GameSim = r[1]
	model.place(10, &"server_racklord_2u", 1, 2, 0.9, 4)
	model.install_gpu(10, 11, 0.75, false, &"gpu_verdia")
	var res := RackSimBridge.sync(model, sim)
	assert_eq(res.added, 2)
	assert_true(sim.pool.servers.has(10))
	assert_eq(int(sim.pool.servers[10].circuit), RackSimBridge.RACK_CIRCUIT)
	assert_true(sim.pool.gpus.has(11))
	assert_almost_eq(float(sim.pool.gpus[11].quality), 75.0, 0.01)


func test_zweimal_abgleichen_aendert_nichts() -> void:
	var r: Array = _setup()
	var model: RackModel = r[0]
	var sim: GameSim = r[1]
	model.place(10, &"server_racklord_2u", 1, 2, 0.9, 4)
	model.install_gpu(10, 11, 0.5)
	RackSimBridge.sync(model, sim)
	var res := RackSimBridge.sync(model, sim)
	assert_eq(res.added, 0)
	assert_eq(res.removed, 0)


func test_ausgebaut_verschwindet_aus_dem_pool() -> void:
	var r: Array = _setup()
	var model: RackModel = r[0]
	var sim: GameSim = r[1]
	model.place(10, &"server_racklord_2u", 1, 2, 0.9, 4)
	model.install_gpu(10, 11, 0.5)
	RackSimBridge.sync(model, sim)
	model.remove(10)
	RackSimBridge.sync(model, sim)
	assert_false(sim.pool.servers.has(10))
	assert_false(sim.pool.gpus.has(11))


func test_snapshot_ersetzt_den_bestand() -> void:
	var r: Array = _setup()
	var model: RackModel = r[0]
	var sim: GameSim = r[1]
	model.place(10, &"server_racklord_2u", 1, 2, 0.9, 4)
	RackSimBridge.sync(model, sim)
	var other := RackModel.new()
	other.place(20, &"server_racklord_2u", 5, 2, 0.6, 4)
	other.install_gpu(20, 21, 0.4, true)
	model.from_dict(other.to_dict())
	RackSimBridge.sync(model, sim)
	assert_eq(sim.pool.servers.keys(), [20])
	assert_true(sim.pool.gpus[21].damaged)


func test_unbekannte_hardware_wird_uebersprungen() -> void:
	var r: Array = _setup()
	var model: RackModel = r[0]
	var sim: GameSim = r[1]
	model.place(10, &"gibt_es_nicht", 1, 2, 0.9, 4)
	model.install_gpu(10, 11, 0.5)
	var res := RackSimBridge.sync(model, sim)
	assert_eq(res.added, 0)
	assert_true(sim.pool.servers.is_empty())


func test_mehrere_racks_an_verschiedenen_standorten() -> void:
	var sim := GameSim.new(Fixture.config_with_hall())
	var garage := RackModel.new()
	var hall := RackModel.new()
	garage.place(10, &"server_racklord_2u", 1, 2, 0.9, 4)
	hall.place(20, &"server_racklord_2u", 1, 2, 0.8, 4)
	hall.install_gpu(20, 21, 0.7)
	var entries := [
		{"model": garage, "circuit": 0, "site": &"garage"},
		{"model": hall, "circuit": 2, "site": &"hall"},
	]
	RackSimBridge.sync_all(entries, sim)
	assert_eq(StringName(sim.pool.servers[10].site), &"garage")
	assert_eq(StringName(sim.pool.servers[20].site), &"hall")
	assert_eq(int(sim.pool.servers[20].circuit), 2)
	assert_true(sim.pool.gpus.has(21))


func test_umzug_von_der_garage_in_die_halle() -> void:
	var sim := GameSim.new(Fixture.config_with_hall())
	var garage := RackModel.new()
	var hall := RackModel.new()
	garage.place(10, &"server_racklord_2u", 1, 2, 0.9, 4)
	garage.install_gpu(10, 11, 0.6)
	var entries := [
		{"model": garage, "circuit": 0, "site": &"garage"},
		{"model": hall, "circuit": 1, "site": &"hall"},
	]
	RackSimBridge.sync_all(entries, sim)
	# Ausbauen, im Van rüberfahren, in der Halle wieder einbauen
	garage.remove(10)
	hall.place(10, &"server_racklord_2u", 3, 2, 0.95, 4)
	hall.install_gpu(10, 11, 0.6)
	RackSimBridge.sync_all(entries, sim)
	assert_eq(sim.pool.servers.size(), 1)
	assert_eq(StringName(sim.pool.servers[10].site), &"hall")
	assert_eq(int(sim.pool.servers[10].circuit), 1)
	assert_true(sim.pool.gpus.has(11))
	assert_eq(int(sim.pool.gpus[11].server), 10)


func test_umstecken_behaelt_server_und_karten() -> void:
	var r: Array = _setup()
	var model: RackModel = r[0]
	var sim: GameSim = r[1]
	model.place(10, &"server_racklord_2u", 1, 2, 0.9, 4)
	model.install_gpu(10, 11, 0.5)
	RackSimBridge.sync(model, sim)
	for circuit: int in [-1, 2, -1, 0]:
		RackSimBridge.sync_all([{"model": model, "circuit": circuit, "site": &"garage"}], sim)
		assert_eq(int(sim.pool.servers[10].circuit), circuit)
		assert_true(sim.pool.gpus.has(11), "die Karte bleibt im Server")
		sim.pool.update_power(sim.sites.grid_of(&"garage"))
		assert_eq(bool(sim.pool.servers[10].powered), circuit >= 0, "Strom nur mit Stecker in der Dose")
		assert_eq(sim.pool.total_ce() > 0.0, circuit >= 0, "Rechenleistung nur mit Strom")
		assert_eq(sim.pool.demand_by_circuit().keys(), [circuit] if circuit >= 0 else [], "ohne Stecker zieht nichts Strom")
