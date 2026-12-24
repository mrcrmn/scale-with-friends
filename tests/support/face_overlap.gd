class_name FaceOverlap
extends RefCounted
## Sucht in einem Modell Flächen verschiedener Farbe, die (fast) in derselben Ebene übereinanderliegen
## und in dieselbe Richtung zeigen. Die Grafikkarte kann sie nicht sortieren: Sie flimmern (Z-Fighting).
## Was ein anderes Teil dicht davor verdeckt, zählt nicht; das sieht niemand.

const SMALL := 0.00000005        ## m²: kleinere Dreiecke übergeht die Suche
const COVER := 0.05              ## m: so weit davor darf das verdeckende Teil liegen
const PARALLEL := 0.9995


## {"Farbe unter Farbe": {"area" m², "at" die größte Stelle, "n" wohin sie zeigt, "most" ihre Fläche}}; lift = Abstand (m), ab dem es nicht mehr flimmert.
static func find(root: Node3D, lift: float, skip := "") -> Dictionary:
	var all: Array[Dictionary] = []
	for mi: MeshInstance3D in ModelLib.meshes(root):
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue                 # Schattennetze (ShadeNet) zeigt keine Kamera
		if skip == "" or not skip in String(mi.name):
			_collect(mi, all)
	var by := {}                 # gerundete Normale → Dreiecke
	for t in all:
		var slot := Vector3i((t.n * 40.0).round())
		if not by.has(slot):
			by[slot] = []
		by[slot].append(t)
	var hits := {}
	for slot: Vector3i in by:
		_facing(by[slot], all, lift, hits)
	return hits


static func _collect(mi: MeshInstance3D, out: Array[Dictionary]) -> void:
	var pose := _pose(mi)
	for s in mi.mesh.get_surface_count():
		var arrays := mi.mesh.surface_get_arrays(s)
		var mat := mi.mesh.surface_get_material(s)
		var v: PackedVector3Array = pose * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0, idx.size(), 3):
			var a := v[idx[i]]
			var b := v[idx[i + 1]]
			var c := v[idx[i + 2]]
			var n := (c - a).cross(b - a)
			if n.length() * 0.5 < SMALL:
				continue
			n = n.normalized()
			out.append({"tri": [a, b, c], "n": n, "mat": mat.resource_name.trim_prefix("swf_") if mat else "", "d": n.dot(a)})


static func _facing(tris: Array, all: Array[Dictionary], lift: float, hits: Dictionary) -> void:
	tris.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.d < b.d)
	var up: Vector3 = tris[0].n
	var right := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	var fore := up.cross(right)
	var flat: Array[PackedVector2Array] = []
	var rects: Array[Rect2] = []
	for t: Dictionary in tris:
		var o := PackedVector2Array()
		for p: Vector3 in t.tri:
			o.append(Vector2(p.dot(right), p.dot(fore)))
		flat.append(o)
		rects.append(Rect2(o[0], Vector2.ZERO).expand(o[1]).expand(o[2]))
	for i in tris.size():
		for j in range(i + 1, tris.size()):
			# Leicht gekippte Flächen liegen an der Überdeckung näher oder weiter als am Ursprung: grob vorsortieren
			if tris[j].d - tris[i].d > lift + 0.09:
				break
			if tris[i].mat == tris[j].mat or not rects[i].intersects(rects[j]) or (tris[i].n as Vector3).dot(tris[j].n) < PARALLEL:
				continue
			for piece in Geometry2D.intersect_polygons(flat[i], flat[j]):
				var area := _area(piece)
				if area < SMALL:
					continue
				var mid := Vector2.ZERO
				for p in piece:
					mid += p / piece.size()
				var at := right * mid.x + fore * mid.y
				var hi := _height(tris[i], at, up)
				var hj := _height(tris[j], at, up)
				if absf(hj - hi) > lift or _covered(at + up * maxf(hi, hj), up, lift, all):
					continue
				var pair := "%s unter %s" % ([tris[i].mat, tris[j].mat] if hj >= hi else [tris[j].mat, tris[i].mat])
				if not hits.has(pair):
					hits[pair] = {"area": 0.0, "most": 0.0}
				hits[pair].area += area
				if area > hits[pair].most:
					hits[pair].merge({"most": area, "at": at + up * hi, "n": up}, true)


## Liegt dicht vor dieser Stelle noch etwas? Dann ist sie verdeckt.
static func _covered(at: Vector3, up: Vector3, lift: float, all: Array[Dictionary]) -> bool:
	for t in all:
		var hit: Variant = Geometry3D.segment_intersects_triangle(at + up * (lift + 0.0001), at + up * COVER, t.tri[0], t.tri[1], t.tri[2])
		if hit != null:
			return true
	return false


## Höhe der Fläche über dem Punkt at, gemessen entlang up.
static func _height(tri: Dictionary, at: Vector3, up: Vector3) -> float:
	var n: Vector3 = tri.n
	return (float(tri.d) - n.dot(at)) / n.dot(up)


static func _area(poly: PackedVector2Array) -> float:
	var sum := 0.0
	for k in range(1, poly.size() - 1):
		sum += (poly[k] - poly[0]).cross(poly[k + 1] - poly[0])
	return absf(sum) * 0.5


## Lage eines Teils im Modell; die Knoten müssen nicht im Baum hängen.
static func _pose(mi: Node3D) -> Transform3D:
	var up := mi.get_parent() as Node3D
	return _pose(up) * mi.transform if up else mi.transform
