extends GutTest
## Bar „The Stand-up“: Modelle und Budget, Schriften, freie Wege, Wurfbahn, Platz für Billardtisch und
## Whiteboard. Die Ringe der Dartscheibe im Modell sind dieselben wie in den Regeln.

const BUDGET := 95000
const PARTS: Array[StringName] = [&"Shell", &"Outside", &"Glass", &"Glow", &"Bulbs", &"Room", &"Inside", &"Lamps",
	&"Cap", &"Apron", &"Dartboard", &"Dart"]
## Aufgeblasener Blob (1,35-fach), auf den Boden gestellt
const BLOB_RADIUS := 0.52 * 1.35
const BLOB_HEIGHT := 1.69 * 1.35


func test_datei_laedt_und_bleibt_im_budget() -> void:
	var sum := 0
	for model in PARTS:
		assert_true(ModelShelf.has(Bar.MODELS, model), "Modell %s" % model)
		sum += _triangles(autofree(ModelShelf.take(Bar.MODELS, model)))
	assert_between(sum, 30000, BUDGET, "Dreiecke")
	assert_lt(_triangles(autofree(ModelShelf.take(Bar.MODELS, &"Dart"))), 1000, "ein Pfeil")


func test_schriften_haben_text_und_platz() -> void:
	var b := _bar()
	for part: String in ["Outside", "Innen/Inside"]:
		var labels := b.get_node(part).get_children().filter(func(n: Node) -> bool: return n is Label3D)
		assert_gte(labels.size(), 4, "Schriften an %s" % part)
		for l: Label3D in labels:
			assert_ne(l.text, "", l.name)


## Vorderseite bei z = 0, Mitte auf dem Ursprung, die Farbringe da, wo die Regeln sie erwarten.
func test_scheibe_passt_zu_den_regeln() -> void:
	var board: MeshInstance3D = autofree(ModelShelf.take(Bar.MODELS, &"Dartboard"))
	var box := board.get_aabb()
	assert_almost_eq(box.get_center().x, 0.0, 0.01)
	assert_almost_eq(box.get_center().y, 0.0, 0.01)
	var wide := FileAccess.get_file_as_string("res://tools/blender/bar_darts.py")
	for line: String in ["BULL_R, OUTER_R = 0.013, 0.031", "TRIPLE = (0.134, 0.156)", "DOUBLE = (0.216, 0.238)", "EDGE = 0.310"]:
		assert_string_contains(wide, line)
	assert_eq([DartBoard.BULL_R, DartBoard.OUTER_R, DartBoard.TRIPLE_IN, DartBoard.TRIPLE_OUT, DartBoard.DOUBLE_IN, DartBoard.DOUBLE_OUT, DartBoard.EDGE],
		[0.013, 0.031, 0.134, 0.156, 0.216, 0.238, 0.310])


func test_wege_sind_frei() -> void:
	var b := _bar()
	await wait_physics_frames(3)
	for z: float in [-2.3, -1.2, -0.3, 0.2, 1.2, 2.4, 3.6, 4.8, 5.9]:
		assert_true(_free(b, Vector3(2.25, Bar.FLOOR_Y, z)), "Weg von der Tür bei z = %.1f" % z)
	for x in Bar.STOOLS:                                     # beim letzten steht der Ofen daneben
		assert_true(_free(b, Vector3(minf(x, 5.2), Bar.FLOOR_Y, Bar.STOOL_Z - 0.95), 0.52, 1.69), "vor dem Hocker bei x = %.2f" % x)
	for at: Vector2 in [Vector2(1.0, 5.3), Vector2(-0.4, 5.0), Vector2(-1.5, 6.2), Vector2(-1.6, 1.4), Vector2(-3.4, 2.0)]:
		assert_true(_free(b, Vector3(at.x, Bar.FLOOR_Y, at.y)), "Weg bei %s" % at)
	# Gegenprobe
	assert_false(_free(b, Vector3(4.6, Bar.FLOOR_Y, 0.1)), "Vorderwand")
	assert_false(_free(b, Vector3(3.6, Bar.FLOOR_Y, 8.5)), "Tresen")


func test_wurfbahn_ist_frei() -> void:
	var b := _bar()
	await wait_physics_frames(3)
	for behind: float in [0.1, 0.8, 1.2]:
		for side: float in [-0.35, 0.0, 0.35]:
			var at := Bar.DARTS * Vector3(side, 0, DartLane.LINE + behind)
			at.y = Bar.FLOOR_Y
			assert_true(_free(b, at), "Platz %.1f m hinter der Linie, %.2f daneben" % [behind, side])
	var ray := PhysicsRayQueryParameters3D.create(b.to_global(Bar.DARTS * Vector3(0, 0, DartLane.LINE)), b.to_global(Bar.DARTS * Vector3(0, 0, 0.05)), 1)
	assert_true(b.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), "nichts hängt vor der Scheibe")
	assert_true(DartLane.behind_line(Bar.DARTS.affine_inverse() * Vector3(-3.9, 0.02, 3.2)))


## 5 × 4 m um die Mitte, lange Seite entlang X: Hier stellt der Billardtisch sich selbst hin.
func test_platz_fuer_den_billardtisch() -> void:
	var b := _bar()
	await wait_physics_frames(3)
	var shape := BoxShape3D.new()
	shape.size = Vector3(Bar.POOL_ROOM.x - 0.05, 1.9, Bar.POOL_ROOM.y - 0.05)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1
	q.transform = b.global_transform * Bar.POOL * Transform3D(Basis(), Vector3(0, 1.0, 0))
	assert_eq(b.get_world_3d().direct_space_state.intersect_shape(q, 4).size(), 0)
	assert_almost_eq(Bar.POOL.origin.y, Bar.FLOOR_Y, 0.001)


func test_platz_fuer_das_whiteboard() -> void:
	var b := _bar()
	await wait_physics_frames(3)
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.7, 1.2, 0.1)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1
	q.transform = b.global_transform * Bar.BOARD * Transform3D(Basis(), Vector3(0, 0, 0.12))
	assert_eq(b.get_world_3d().direct_space_state.intersect_shape(q, 4).size(), 0, "nichts hängt davor")
	for side: float in [-0.5, 0.0, 0.5]:
		var at := Bar.BOARD * Vector3(side, 0, 1.12)
		at.y = Bar.FLOOR_Y
		assert_true(_free(b, at, 0.52, 1.69), "Platz zum Malen %.1f m neben der Mitte" % side)


func test_boden_traegt_innen_und_auf_der_terrasse() -> void:
	var b := _bar()
	await wait_physics_frames(3)
	var space := b.get_world_3d().direct_space_state
	for at: Vector3 in [Vector3(2.2, 1, -1.4), Vector3(2.2, 1, 0.1), Vector3(1.0, 1, 5.0), Vector3(-4.2, 1, 8.6)]:
		var from := b.to_global(at)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3.0, 1))
		assert_almost_eq((hit.get("position", Vector3.DOWN * 9.0) as Vector3).y, Bar.FLOOR_Y, 0.002, "Boden bei %s" % at)


func test_barkeeper_bleibt_hinter_dem_tresen() -> void:
	for i in 200:
		assert_between(Bar.keeper_goal(i * 3.7), Bar.KEEPER_X.x, Bar.KEEPER_X.y)
	assert_true(Bar.KEEPER_ROOM.has_point(Vector3(Bar.KEEPER_X.x, 1.0, Bar.KEEPER_Z)))
	assert_true(Bar.KEEPER_ROOM.has_point(Vector3(Bar.KEEPER_X.y, 1.0, Bar.KEEPER_Z)))


# --- Hilfen ---------------------------------------------------------------------------------------

func _bar() -> Bar:
	var b := Bar.new()
	add_child_autofree(b)
	return b


func _free(b: Bar, at: Vector3, radius := BLOB_RADIUS, height := BLOB_HEIGHT) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = height
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1
	q.transform = Transform3D(Basis(), b.to_global(at + Vector3(0, height * 0.5 + 0.03, 0)))
	return b.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _triangles(node: Node) -> int:
	var n := 0
	for mi in ModelLib.meshes(node):
		for s in mi.mesh.get_surface_count():
			n += (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return n


func test_aussenlampen_leuchten_nur_nachts() -> void:
	var bar := Bar.new()
	autofree(bar)
	var out := bar.get_node("Outside") as MeshInstance3D
	var glass := 0
	for s in out.mesh.get_surface_count():
		glass += 1 if out.get_active_material(s) == PorchLights.glass() else 0
	assert_eq(glass, 1, "das Lampenglas ist nicht mit eingebacken")


## Spitze nach −z, der bunte Flug hinten am Schaft: Hand, Flug und Scheibe verlassen sich darauf.
func test_pfeil_hat_die_spitze_vorn_und_den_flug_hinten() -> void:
	var dart: MeshInstance3D = autofree(ModelShelf.take(Bar.MODELS, &"Dart"))
	var steel := _span_z(dart, "swf_bar_steel")
	var flight := _span_z(dart, "swf_tint")
	assert_lt(steel.y, 0.0, "Stahlspitze vorn")
	assert_gt(flight.x, 0.03, "Flug hinter dem Griff")


func _span_z(mi: MeshInstance3D, material: String) -> Vector2:
	var span := Vector2(INF, -INF)
	for s in mi.mesh.get_surface_count():
		if mi.mesh.surface_get_material(s).resource_name == material:
			for p: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				span = Vector2(minf(span.x, p.z), maxf(span.y, p.z))
	return span
