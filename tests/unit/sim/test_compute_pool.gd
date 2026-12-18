extends GutTest
## Tests für den Rechenpool.

const T40 := {"ce": 10.0, "idle_kw": 0.03, "max_kw": 0.3, "failure_rate": 0.006}


func _pool() -> ComputePool:
	var p := ComputePool.new()
	p.add_server(1, 0.25, 0)
	p.add_gpu(10, 1, T40, 100.0)
	p.add_gpu(11, 1, T40, 0.0)
	return p


func test_ohne_strom_keine_leistung() -> void:
	var p := _pool()
	assert_eq(p.total_ce(), 0.0)
	p.update_power(PowerGrid.new())
	assert_almost_eq(p.total_ce(), 10.0 + 7.5, 0.001, "Pfusch-Einbau kostet ein Viertel")


func test_drosselung_und_schaden() -> void:
	var p := _pool()
	p.update_power(PowerGrid.new())
	assert_almost_eq(p.total_ce(0.5), 8.75, 0.001)
	assert_almost_eq(ComputePool.quality_factor(100.0, true), 0.5, 0.001)


func test_strombedarf_haengt_an_auslastung() -> void:
	var p := _pool()
	p.utilization = 0.0
	assert_almost_eq(float(p.demand_by_circuit()[0]), 0.25 + 0.06, 0.001)
	p.utilization = 1.0
	assert_almost_eq(float(p.demand_by_circuit()[0]), 0.25 + 0.6, 0.001)
	p.set_circuit(1, -1)
	assert_true(p.demand_by_circuit().is_empty(), "ausgesteckt zieht nichts")


func test_allokation_wird_normiert() -> void:
	var p := ComputePool.new()
	p.set_allocation(2.0, 1.0, 1.0)
	assert_almost_eq(float(p.alloc[&"inference"]), 0.5, 0.0001)
	p.set_allocation(0.0, 0.0, 0.0)
	assert_almost_eq(float(p.alloc[&"inference"]), 1.0, 0.0001)


func test_ausfaelle_bei_hitze_haeufiger() -> void:
	var rng := RandomNumberGenerator.new()
	var cool := 0
	var hot := 0
	for run in 200:
		rng.seed = run
		var a := _pool()
		a.update_power(PowerGrid.new())
		cool += a.roll_failures(240.0, 1.0, rng).size()
		rng.seed = run
		var b := _pool()
		b.update_power(PowerGrid.new())
		hot += b.roll_failures(240.0, 3.0, rng).size()
	assert_gt(hot, cool)
	var p := _pool()
	p.update_power(PowerGrid.new())
	p.gpus[10].failed = true
	assert_almost_eq(p.total_ce(), 7.5, 0.001, "ausgefallene GPU rechnet nicht")
	assert_eq(p.working_gpus(), 1)


func test_server_entfernen_nimmt_gpus_mit() -> void:
	var p := _pool()
	p.remove_server(1)
	assert_true(p.gpus.is_empty())


func test_speichern_und_laden() -> void:
	var p := _pool()
	var q := ComputePool.new()
	q.load_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	q.update_power(PowerGrid.new())
	assert_almost_eq(q.total_ce(), 17.5, 0.001)
