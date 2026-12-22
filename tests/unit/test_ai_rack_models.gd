extends GutTest
## Modelle der schlüsselfertigen KI-Racks und ihrer Transportkiste (assets/models/ai_racks.glb).

const FILE := "ai_racks.glb"
const FANS := {&"airack_hive": 5, &"airack_cathedral": 3, &"airack_wafer": 3, &"airack_colossus": 6}
const SLOT := Vector3(1.4, 2.6, 1.3)           ## Stellplatz in der Halle
const CRATE := Vector3(1.6, 2.8, 1.5)
const BUDGET := 35000
const LIFT := 0.0026                           ## näher dürfen zwei Farben nicht übereinanderliegen
const SPECK := 0.0006                          ## m², darunter liegen nur verdeckte Kleinteile


func test_alle_teile_sind_da() -> void:
	for id: StringName in FANS:
		var parts := _parts(_take(id))
		var want := [String(id), "%s_leds" % id, "%s_glow" % id]
		for i in int(FANS[id]):
			want.append("%s_fan_%d" % [id, i + 1])
		var names := parts.keys()
		names.sort()
		want.sort()
		assert_eq(names, want, "Teile von %s" % id)
	var crate := _parts(_take(&"airack_crate_base"))
	for part: String in ["base", "front", "back", "left", "right", "top", "straps"]:
		assert_has(crate, "airack_crate_%s" % part)


func test_racks_passen_auf_den_stellplatz() -> void:
	for id: StringName in FANS:
		_fits(id, SLOT)
	_fits(&"airack_crate_base", CRATE)


## Der Schrank steht in der Kiste auf der Palette, ohne Wände oder Deckel zu berühren.
func test_jedes_rack_passt_in_die_kiste() -> void:
	var crate := _take(&"airack_crate_base")
	var parts := _parts(crate)
	var deck := float((crate.get_meta("extras", {}) as Dictionary).get("floor", 0.0))
	assert_between(deck, 0.05, 0.3, "Höhe der Palette")
	var room := AABB(Vector3(_box(parts["airack_crate_left"]).end.x, deck, _box(parts["airack_crate_back"]).end.z), Vector3.ZERO)
	room = room.expand(Vector3(_box(parts["airack_crate_right"]).position.x, _box(parts["airack_crate_top"]).position.y, _box(parts["airack_crate_front"]).position.z))
	for id: StringName in FANS:
		var box := _bounds(_take(id))
		box.position.y += deck
		assert_true(room.encloses(box), "%s %s in %s" % [id, box, room])


## Wände klappen um ihre Unterkante, der Deckel dreht sich um seine Mitte.
func test_kistenwaende_haben_ihr_scharnier_unten() -> void:
	var parts := _parts(_take(&"airack_crate_base"))
	for part: String in ["front", "back", "left", "right"]:
		var mi: MeshInstance3D = parts["airack_crate_%s" % part]
		assert_almost_eq(mi.mesh.get_aabb().position.y, 0.0, 0.002, "Unterkante %s" % part)
	var lid := (parts["airack_crate_top"] as MeshInstance3D).mesh.get_aabb().get_center()
	assert_lt(Vector2(lid.x, lid.z).length(), 0.01, "Deckel mittig")


func test_dreiecke_im_budget() -> void:
	for id: StringName in FANS:
		assert_between(_triangles(_take(id)), 5000, BUDGET, "Dreiecke %s" % id)
	assert_between(_triangles(_take(&"airack_crate_base")), 1000, BUDGET, "Dreiecke Kiste")


## Unbekannte Namen würden in ModelLib weiß; im Quelltext steht jeder Name als Fall des match.
func test_alle_materialien_sind_bekannt() -> void:
	var source := FileAccess.get_file_as_string("res://core/model_lib.gd")
	for id: StringName in FANS.keys() + [&"airack_crate_base"]:
		for mi in ModelLib.meshes(_take(id)):
			for key in _keys(mi):
				assert_string_contains(source, "\"%s\"" % key)


## Das Spiel färbt Statuslichter und Leuchtflächen nach Last und Störung: Sie teilen kein Material mit dem Gehäuse.
func test_lichter_haben_eigene_materialien() -> void:
	for id: StringName in FANS:
		var parts := _parts(_take(id))
		assert_eq(_keys(parts["%s_leds" % id]), ["ai_led"] as Array[String])
		var glow := _keys(parts["%s_glow" % id])
		assert_has(glow, "ai_glow_%s" % String(id).trim_prefix("airack_"))
		for key: String in glow + (["ai_led"] as Array[String]):
			assert_true((ModelLib.material(key) as StandardMaterial3D).emission_enabled, "%s leuchtet" % key)
			for part: String in parts:
				if not part.ends_with("_glow") and not part.ends_with("_leds"):
					assert_does_not_have(_keys(parts[part]), key, part)


func test_luefter_drehen_um_ihre_achse() -> void:
	for id: StringName in FANS:
		var parts := _parts(_take(id))
		for i in int(FANS[id]):
			var fan: MeshInstance3D = parts["%s_fan_%d" % [id, i + 1]]
			var box := fan.mesh.get_aabb()
			var middle := box.get_center()
			assert_lt(Vector2(middle.x, middle.y).length(), 0.01, "%s sitzt auf der Achse" % fan.name)
			assert_lt(box.size.z, minf(box.size.x, box.size.y), "%s dreht um Z" % fan.name)
			assert_gt(float((fan.get_meta("extras", {}) as Dictionary).get("spin", 0.0)), 0.0, "Drehzahl %s" % fan.name)


## Typenschild und Display: [x, y, z, Drehung um y, Neigung um x, Breite, Höhe], vorn am Schrank.
func test_typenschild_und_display_liegen_vorn() -> void:
	for id: StringName in FANS:
		var model := _take(id)
		var box := _bounds(model)
		for key: String in ["plate", "display"]:
			var at: Array = (model.get_meta("extras", {}) as Dictionary).get(key, [])
			assert_eq(at.size(), 7, "%s an %s" % [key, id])
			if at.size() == 7:
				assert_true(box.has_point(Vector3(at[0], at[1], at[2])), "%s am Schrank %s" % [key, id])
				assert_gt(float(at[2]), 0.3, "%s vorn" % key)
				assert_gt(minf(at[5], at[6]), 0.05, "%s groß genug" % key)


## Zwei Farben fast in derselben Ebene flimmern (Z-Fighting).
func test_keine_farben_in_derselben_ebene() -> void:
	for id: StringName in FANS.keys() + [&"airack_crate_base"]:
		var hits := _overlaps(_take(id))
		for pair: String in hits:
			assert_lt(float(hits[pair]), SPECK, "%s: %s" % [id, pair])


# --- Hilfen ----------------------------------------------------------------------

func _take(id: StringName) -> MeshInstance3D:
	var model := ModelShelf.take(FILE, id)
	assert_not_null(model, "Modell %s" % id)
	return autofree(model)


func _parts(model: MeshInstance3D) -> Dictionary:
	var out := {}
	for mi in ModelLib.meshes(model):
		out[String(mi.name)] = mi
	return out


func _keys(mi: MeshInstance3D) -> Array[String]:
	var out: Array[String] = []
	for s in mi.mesh.get_surface_count():
		out.append(mi.mesh.surface_get_material(s).resource_name.trim_prefix("swf_"))
	return out


func _triangles(model: MeshInstance3D) -> int:
	var n := 0
	for mi in ModelLib.meshes(model):
		n += int(mi.mesh.get_faces().size() / 3.0)
	return n


## Lage eines Teils im Modell; die Knoten hängen nicht im Baum.
func _pose(mi: Node3D) -> Transform3D:
	var up := mi.get_parent() as Node3D
	return _pose(up) * mi.transform if up else mi.transform


## Aus den Punkten, denn die Hülle eines gedrehten Lüfters wäre zu groß.
func _box(mi: MeshInstance3D) -> AABB:
	var pose := _pose(mi)
	var points := mi.mesh.get_faces()
	var box := AABB(pose * points[0], Vector3.ZERO)
	for p in points:
		box = box.expand(pose * p)
	return box


func _bounds(model: MeshInstance3D) -> AABB:
	var box := _box(model)
	for mi in ModelLib.meshes(model):
		box = box.merge(_box(mi))
	return box


func _fits(id: StringName, room: Vector3) -> void:
	var box := _bounds(_take(id))
	assert_almost_eq(box.position.y, 0.0, 0.002, "%s steht auf dem Boden" % id)
	assert_lte(box.end.y, room.y, "Höhe %s" % id)
	for axis: int in [Vector3.AXIS_X, Vector3.AXIS_Z]:
		assert_lte(maxf(-box.position[axis], box.end[axis]), room[axis] * 0.5, "%s ragt nicht über den Platz (Achse %d)" % [id, axis])


## {"Farbe unter Farbe": m²} gleich gerichteter Flächen, die sich mit weniger als LIFT Abstand überdecken.
func _overlaps(model: MeshInstance3D) -> Dictionary:
	var by := {}                                # gerundete Normale → [[Ecken, Normale, Material, Abstand vom Ursprung]]
	for mi in ModelLib.meshes(model):
		if "_fan_" in String(mi.name):
			continue
		var pose := _pose(mi)
		var keys := _keys(mi)
		for s in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = pose * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for i in range(0, idx.size(), 3):
				var tri: Array[Vector3] = [v[idx[i]], v[idx[i + 1]], v[idx[i + 2]]]
				var n := (tri[2] - tri[0]).cross(tri[1] - tri[0])
				if n.length() < 0.00004:
					continue
				n = n.normalized()
				var slot := Vector3i((n * 40.0).round())
				if not by.has(slot):
					by[slot] = []
				by[slot].append([tri, n, keys[s], n.dot(tri[0])])
	var hits := {}
	for slot: Vector3i in by:
		_overlaps_facing(by[slot], hits)
	return hits


func _overlaps_facing(tris: Array, hits: Dictionary) -> void:
	tris.sort_custom(func(a: Array, b: Array) -> bool: return a[3] < b[3])
	var up: Vector3 = tris[0][1]
	var right := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	var fore := up.cross(right)
	var flat: Array[PackedVector2Array] = []
	var rects: Array[Rect2] = []
	for t: Array in tris:
		var o := PackedVector2Array()
		for p: Vector3 in t[0]:
			o.append(Vector2(p.dot(right), p.dot(fore)))
		flat.append(o)
		rects.append(Rect2(o[0], Vector2.ZERO).expand(o[1]).expand(o[2]))
	for i in tris.size():
		for j in range(i + 1, tris.size()):
			# Leicht gekippte Flächen liegen an der Überdeckung näher oder weiter als am Ursprung: grob vorsortieren
			if tris[j][3] - tris[i][3] > 0.09:
				break
			if tris[i][2] == tris[j][2] or not rects[i].intersects(rects[j]) or (tris[i][1] as Vector3).dot(tris[j][1]) < 0.9995:
				continue
			for piece in Geometry2D.intersect_polygons(flat[i], flat[j]):
				var at := right * piece[0].x + fore * piece[0].y
				if absf(_height(tris[j], at, up) - _height(tris[i], at, up)) > LIFT:
					continue
				var pair := "%s unter %s" % [tris[i][2], tris[j][2]]
				hits[pair] = float(hits.get(pair, 0.0)) + _area(piece)


## Höhe der Fläche über dem Punkt at, gemessen entlang up.
func _height(tri: Array, at: Vector3, up: Vector3) -> float:
	var n: Vector3 = tri[1]
	return (float(tri[3]) - n.dot(at)) / n.dot(up)


func _area(poly: PackedVector2Array) -> float:
	var sum := 0.0
	for k in range(1, poly.size() - 1):
		sum += (poly[k] - poly[0]).cross(poly[k + 1] - poly[0])
	return absf(sum) * 0.5
