extends GutTest
## Umfahren: Verbiegen und Zerschneiden der Netze.

const FOOT := Vector3(3, 1, -2)


func _box(size := Vector3(0.4, 2.0, 0.4)) -> Dictionary:
	var mesh := BoxMesh.new()
	mesh.size = size
	return {"arrays": mesh.get_mesh_arrays(), "xf": Transform3D(Basis(), Vector3.UP * size.y * 0.5), "mat": null, "tint": Color.RED}


func test_ohne_biegung_bleibt_alles_stehen() -> void:
	var points := PackedVector3Array([FOOT, FOOT + Vector3.UP * 4.0])
	assert_eq(BreakShape.bend(points, FOOT, Vector2.ZERO), points)


func test_mast_kippt_in_fahrtrichtung_und_bleibt_am_boden() -> void:
	var lean := Vector2(0, -1) * deg_to_rad(40.0)
	var out := BreakShape.bend(PackedVector3Array([FOOT, FOOT + Vector3.UP * 0.1, FOOT + Vector3.UP * 5.0]), FOOT, lean)
	assert_eq(out[0], FOOT, "der Fuß bleibt")
	assert_eq(out[1], FOOT + Vector3.UP * 0.1, "der Sockel auch")
	assert_lt(out[2].z, FOOT.z - 2.0, "die Spitze neigt sich nach vorn")
	assert_almost_eq(out[2].x, FOOT.x, 0.001)
	assert_lt(out[2].y, FOOT.y + 5.0)


func test_knick_hat_keine_spruenge() -> void:
	var lean := Vector2(0.6, 0.5)
	var points := PackedVector3Array()
	for i in 200:
		points.append(FOOT + Vector3(0.05, i * 0.01, 0))
	var out := BreakShape.bend(points, FOOT, lean)
	for i in range(1, out.size()):
		assert_between(out[i].distance_to(out[i - 1]), 0.004, 0.016, "bei %.2f m" % (i * 0.01))


func test_schild_oben_folgt_dem_mast() -> void:
	var lean := Vector2(0.4, 0.0)
	var p := FOOT + Vector3(0.3, 2.4, 0.1)
	assert_almost_eq(BreakShape.lift(FOOT, lean) * p, BreakShape.bend(PackedVector3Array([p]), FOOT, lean)[0], Vector3.ONE * 0.0001)


func test_zerteilt_an_der_laengsten_seite() -> void:
	var parts := BreakShape.shatter([_box()], 3, 7)
	assert_eq(parts.size(), 3)
	var sum := 0.0
	for p in parts:
		sum += (p.box as AABB).size.y
		assert_almost_eq((p.box as AABB).size.x, 0.4, 0.001)
	assert_almost_eq(sum, 2.0, 0.001, "zusammen so lang wie vorher")


func test_bruchstuecke_sind_geschlossen_und_zeigen_nach_aussen() -> void:
	for part in BreakShape.shatter([_box()], 2, 3):
		var a: Array = part.faces[null]
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var volume := 0.0
		for t in range(0, v.size(), 3):
			volume -= v[t].dot(v[t + 1].cross(v[t + 2])) / 6.0
			var face := (v[t + 2] - v[t]).cross(v[t + 1] - v[t]).normalized()
			assert_gt(face.dot(n[t]), 0.9, "Fläche und Normale passen zusammen")
		var size: Vector3 = (part.box as AABB).size
		assert_almost_eq(volume, size.x * size.y * size.z, 0.001, "dicht")
		assert_eq((a[Mesh.ARRAY_COLOR] as PackedColorArray)[0], Color.RED)


func test_lose_latten_werden_eigene_teile() -> void:
	# Zwei Latten an einem Pfosten in der Mitte: außen hängt nach dem Schnitt nichts mehr zusammen
	var bits := [_box(Vector3(0.1, 1.0, 0.1))]
	for y: float in [0.3, 0.7]:
		var rail := _box(Vector3(3.0, 0.08, 0.06))
		rail.xf = Transform3D(Basis(), Vector3(0, y, 0))
		bits.append(rail)
	assert_eq(BreakShape.shatter(bits, 1).size(), 1, "ungeschnitten ein Teil")
	var parts := BreakShape.shatter(bits, 3, 5)
	assert_eq(parts.size(), 3, "nicht mehr als bestellt")
	assert_gt((parts[0].box as AABB).size.y, 0.9, "das größte ist der Pfosten mit Lattenstummeln")
	assert_lt((parts[1].box as AABB).size.y, 0.1, "außen eine einzelne Latte")
	for p in parts:
		var box := (p.box as AABB)
		var hull := AABB((p.hull as PackedVector3Array)[0], Vector3.ZERO)
		for v: Vector3 in p.hull:
			hull = hull.expand(v)
		assert_between((p.hull as PackedVector3Array).size(), 4, 52)
		assert_almost_eq(hull.size, box.size.max(Vector3.ONE * BreakShape.THICK), Vector3.ONE * 0.03, "Hülle um das Teil")


func test_ein_stueck_bleibt_ganz() -> void:
	assert_eq(BreakShape.shatter([_box()], 1).size(), 1)
	assert_eq(BreakShape.shatter([], 3).size(), 0)
