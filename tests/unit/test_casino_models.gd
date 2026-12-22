extends GutTest
## Casino „The Lucky Token“: Modelle und Budget, Walzen zeigen das verlangte Fach, ein Dreh endet richtig,
## und im Raum bleiben Tür und Plätze vor den Automaten frei.

const MACHINE_BUDGET := 9000
const HOUSE_BUDGET := 45000
const PARTS := {
	&"SlotMachine": ["Reel0", "Reel1", "Reel2", "Lever", "Button", "Lamp", "Bulbs", "Screen", "Line"],
	&"Shell": [], &"Glass": [], &"Glow": [], &"BulbsOut": [], &"Coin": [], &"Inside": [], &"Lamps": [], &"BulbsIn": [],
	&"Visor": [], &"BowTie": [],
}
## Aufgeblasener Blob (1,35-fach), auf den Boden gestellt
const BLOB_RADIUS := 0.52 * 1.35
const BLOB_HEIGHT := 1.69 * 1.35


func test_datei_laedt_und_alle_teile_sind_da() -> void:
	for model: StringName in PARTS:
		assert_true(ModelShelf.has(SlotMachineVisual.FILE, model), "Modell %s" % model)
		var node: Node3D = autofree(ModelShelf.take(SlotMachineVisual.FILE, model))
		for part: String in PARTS[model]:
			assert_not_null(node.get_node_or_null(part), "%s/%s" % [model, part])


func test_dreiecke_im_budget() -> void:
	var machine: Node3D = autofree(ModelShelf.take(SlotMachineVisual.FILE, &"SlotMachine"))
	assert_between(_triangles(machine), 2000, MACHINE_BUDGET, "Dreiecke Automat")
	var house := 0
	for model: StringName in PARTS:
		if model != &"SlotMachine":
			house += _triangles(autofree(ModelShelf.take(SlotMachineVisual.FILE, model)))
	assert_between(house, 10000, HOUSE_BUDGET, "Dreiecke Gebäude mit Einrichtung")


## Zusammengefasste Flächen: nichts geht verloren, und gleiche Walzen teilen sich ein Netz.
func test_farben_sind_zu_einer_flaeche_zusammengefasst() -> void:
	var raw: Node3D = autofree(ModelShelf.take(SlotMachineVisual.FILE, &"SlotMachine"))
	var a := _machine()
	var b := SlotMachineVisual.new(Color("3f9f62"), "Andere Farbe")
	add_child_autofree(b)
	for part: String in ["SlotMachine", "Reel0", "Reel1", "Reel2", "Lever"]:
		var old := (raw if part == "SlotMachine" else raw.get_node(part)) as MeshInstance3D
		var mine := (a.get_child(0) if part == "SlotMachine" else a.get_child(0).get_node(part)) as MeshInstance3D
		var other := (b.get_child(0) if part == "SlotMachine" else b.get_child(0).get_node(part)) as MeshInstance3D
		assert_eq(mine.mesh.get_surface_count(), 1, "%s ist eine Fläche" % part)
		assert_eq(mine.mesh.get_faces().size(), old.mesh.get_faces().size(), "%s behält alle Dreiecke" % part)
		assert_eq(mine.mesh == other.mesh, part != "SlotMachine", "%s geteilt" % part)


func test_automat_hat_die_verlangten_masse() -> void:
	var box := _bounds(autofree(ModelShelf.take(SlotMachineVisual.FILE, &"SlotMachine")))
	assert_almost_eq(box.position.y, 0.0, 0.01, "steht auf dem Boden")
	assert_between(box.size.x, 0.65, 0.95, "Breite samt Hebel")
	assert_between(box.size.y, 1.65, 1.85, "Höhe")
	assert_between(box.size.z, 0.6, 0.8, "Tiefe")


func test_jede_walze_zeigt_jedes_fach() -> void:
	var m := _machine()
	for stop in SlotMachineVisual.SLOTS:
		m.set_stops(PackedInt32Array([stop, (stop + 3) % 10, (stop + 7) % 10]))
		assert_false(m.is_spinning())
		for reel in SlotMachineVisual.REELS:
			var want: int = [stop, (stop + 3) % 10, (stop + 7) % 10][reel]
			assert_eq(m.shown_stop(reel), want, "Walze %d, Fach %d" % [reel, want])
			# Unabhängig von shown_stop: Das Fach muss nach vorn (−Z) zeigen. Fach s sitzt bei
			# s * 36° nach oben gedreht auf der Walze.
			var up := want * TAU / SlotMachineVisual.SLOTS
			var out := Vector3(0, sin(up), -cos(up)).rotated(Vector3.RIGHT, (m.find_child("Reel%d" % reel, true, false) as Node3D).rotation.x)
			assert_almost_eq(out.dot(Vector3.FORWARD), 1.0, 0.0001, "Walze %d, Fach %d vorn" % [reel, want])


## Die Bilder im Modell sitzen wirklich in der Reihenfolge von STRIP: Fächer mit gleichem Bild haben
## dieselben Farben, das Einhorn gibt es nur in Fach 0.
func test_bilder_passen_zur_belegung() -> void:
	var reel := (autofree(ModelShelf.take(SlotMachineVisual.FILE, &"SlotMachine")) as Node3D).get_node("Reel0") as MeshInstance3D
	var looks: Array[Dictionary] = []
	for i in SlotMachineVisual.SLOTS:
		looks.append({})
	for s in reel.mesh.get_surface_count():
		var mat := reel.mesh.surface_get_material(s).resource_name
		var points: PackedVector3Array = reel.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = reel.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX]
		for t in range(0, index.size(), 3):
			var c := (points[index[t]] + points[index[t + 1]] + points[index[t + 2]]) / 3.0
			if Vector2(c.y, c.z).length() < 0.15:
				continue   # Seitenflächen
			var slot := posmod(roundi(atan2(c.y, -c.z) / (TAU / SlotMachineVisual.SLOTS)), SlotMachineVisual.SLOTS)
			looks[slot][mat] = int(looks[slot].get(mat, 0)) + 1
	for a in SlotMachineVisual.SLOTS:
		for b in range(a + 1, SlotMachineVisual.SLOTS):
			var same := SlotMachineVisual.STRIP[a] == SlotMachineVisual.STRIP[b]
			assert_eq(looks[a].keys().all(func(k: String) -> bool: return looks[b].has(k)) and looks[a].size() == looks[b].size(), same,
					"Fach %d und %d: %s/%s" % [a, b, SlotMachineVisual.STRIP[a], SlotMachineVisual.STRIP[b]])


func test_dreh_endet_auf_den_faechern_und_meldet_sich_einmal() -> void:
	for case: Array in [[[3, 6, 9], 0], [[0, 0, 2], 0], [[2, 6, 2], 10], [[0, 0, 0], 100]]:
		var m := _machine()
		watch_signals(m)
		var stops := PackedInt32Array(case[0])
		m.spin(stops, case[1])
		assert_true(m.is_spinning())
		# Kurz vor dem Ende dreht noch etwas, kurz danach steht alles
		_run(m, SlotMachineVisual.duration(stops) - 0.05)
		assert_signal_not_emitted(m, "finished")
		_run(m, 0.15)
		assert_false(m.is_spinning(), "Dreh %s zu Ende" % [stops])
		assert_signal_emit_count(m, "finished", 1)
		assert_signal_emitted_with_parameters(m, "finished", [case[1]])
		assert_signal_emit_count(m, "reel_stopped", 3)
		for reel in 3:
			assert_eq(m.shown_stop(reel), stops[reel], "Walze %d nach %s" % [reel, stops])
		_run(m, 10.0)
		assert_signal_emit_count(m, "finished", 1, "auch nach der Gewinnanzeige nur einmal")
		assert_false(m.is_processing(), "in Ruhe rechnet nichts")


func test_dritte_walze_zappelt_nur_bei_zwei_gleichen_grossen() -> void:
	assert_true(SlotMachineVisual.is_tease(PackedInt32Array([0, 0, 5])), "zwei Einhörner")
	assert_true(SlotMachineVisual.is_tease(PackedInt32Array([2, 6, 5])), "zwei GPUs aus verschiedenen Fächern")
	assert_false(SlotMachineVisual.is_tease(PackedInt32Array([1, 4, 7])), "Lüfter sind klein")
	assert_false(SlotMachineVisual.is_tease(PackedInt32Array([0, 2, 0])))
	assert_almost_eq(SlotMachineVisual.duration(PackedInt32Array([1, 4, 7])), SlotMachineVisual.SPIN_TIME, 0.001)


func test_neuer_dreh_waehrend_des_alten() -> void:
	var m := _machine()
	m.spin(PackedInt32Array([1, 2, 3]), 0)
	_run(m, 1.0)
	m.spin(PackedInt32Array([7, 8, 9]), 0)
	_run(m, 2.3)
	for reel in 3:
		assert_eq(m.shown_stop(reel), 7 + reel)


func test_casino_hat_drei_automaten_von_links_nach_rechts() -> void:
	var c := _casino()
	assert_eq(c.machines.size(), 3)
	assert_eq(c.machines[0].title, "GPU Fever")
	assert_eq(c.machines[1].title, "Unicorn Rush")
	assert_eq(c.machines[2].title, "Burn Rate")
	for i in 3:
		assert_true(c.machine_transform(i).is_equal_approx(c.global_transform.affine_inverse() * c.machines[i].global_transform), "Lage %d" % i)
		if i > 0:   # wer hereinkommt, schaut nach +Z und hat links +X
			assert_lt(c.machine_transform(i).origin.x, c.machine_transform(i - 1).origin.x)


func test_schriften_haben_text_und_platz() -> void:
	var c := _casino()
	for part: String in ["Shell", "Innen/Inside"]:
		var labels := c.get_node(part).get_children().filter(func(n: Node) -> bool: return n is Label3D)
		assert_gt(labels.size(), 3, "Schriften an %s" % part)
		for l: Label3D in labels:
			assert_ne(l.text, "")


func test_parzelle_und_tueroeffnung() -> void:
	assert_lte(Casino.SIZE.x, 12.0)
	assert_lte(Casino.SIZE.y, 10.0)
	assert_gte(Casino.DOOR.x, 1.8)
	assert_gte(Casino.DOOR.y, 2.4)
	var c := _casino()
	for part: String in ["Shell", "BulbsOut", "Coin", "Innen/Inside"]:
		var node := c.get_node(part) as Node3D
		var box := node.transform * _bounds(node)
		assert_between(box.position.x, -Casino.SIZE.x * 0.5, 0.0, "%s links" % part)
		assert_lte(box.end.x, Casino.SIZE.x * 0.5, "%s rechts" % part)
		assert_gte(box.position.z, Casino.FRONT - 0.001, "%s vorn" % part)
		assert_lte(box.end.z, Casino.FRONT + Casino.SIZE.y, "%s hinten" % part)


## Ein aufgeblasener Blob kommt von der Straße durch die Tür bis vor jeden Automaten.
func test_wege_und_plaetze_sind_frei() -> void:
	var c := _casino()
	await wait_physics_frames(3)
	for z in [-1.0, -0.5, 0.0, 0.3, 1.0, 2.0, 3.0, 4.0, 5.0]:
		assert_true(_free(c, Vector3(0, Casino.FLOOR_Y, z)), "Weg bei z = %.1f" % z)
	for i in 3:
		var at := c.player_transform(i).origin
		assert_true(_free(c, at, 0.52, 1.69), "Platz vor Automat %d" % i)
		for back: float in [0.35, 0.8, 1.4]:
			assert_true(_free(c, at - Vector3(0, 0, back)), "%.2f m hinter dem Platz %d" % [back, i])
	# Gegenprobe: Wand, Tresen und Automat halten auf
	assert_false(_free(c, Vector3(3.0, Casino.FLOOR_Y, 0.1)), "Vorderwand")
	assert_false(_free(c, Vector3(-3.6, Casino.FLOOR_Y, 4.0)), "Tresen")
	assert_false(_free(c, c.machine_transform(1).origin), "Automat")


func test_boden_traegt_innen_und_auf_dem_vorplatz() -> void:
	var c := _casino()
	await wait_physics_frames(3)
	var space := c.get_world_3d().direct_space_state
	for at in [Vector3(0, 1, -1.4), Vector3(0, 1, 0.1), Vector3(0, 1, 5.0), Vector3(5.0, 1, 5.0)]:
		var q := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 3.0, 1)
		var hit := space.intersect_ray(q)
		assert_almost_eq((hit.get("position", Vector3.DOWN * 9.0) as Vector3).y, Casino.FLOOR_Y, 0.002, "Boden bei %s" % at)


# --- Hilfen ---------------------------------------------------------------------------------------

func _machine() -> SlotMachineVisual:
	var m := SlotMachineVisual.new(Color("8a5bd0"), "Test")
	add_child_autofree(m)
	return m


func _casino() -> Casino:
	var c := Casino.new()
	add_child_autofree(c)
	return c


## Zeit im Raster von 60 Bildern vorspulen, ohne echte Bilder abzuwarten.
func _run(m: SlotMachineVisual, seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		if m.is_processing():
			m._process(1.0 / 60.0)


func _free(c: Casino, at: Vector3, radius := BLOB_RADIUS, height := BLOB_HEIGHT) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = height
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1
	q.transform = Transform3D(Basis(), c.to_global(at + Vector3(0, height * 0.5 + 0.03, 0)))
	return c.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _meshes(node: Node) -> Array[MeshInstance3D]:
	return ModelLib.meshes(node)


func _triangles(node: Node) -> int:
	var n := 0
	for mi in _meshes(node):
		for s in mi.mesh.get_surface_count():
			n += (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return n


func _bounds(node: Node3D) -> AABB:
	var box := AABB()
	for mi in _meshes(node):
		var xf := Transform3D()
		var at: Node = mi
		while at != node:
			xf = (at as Node3D).transform * xf
			at = at.get_parent()
		var b := xf * mi.mesh.get_aabb()
		box = b if box.size == Vector3.ZERO else box.merge(b)
	return box
