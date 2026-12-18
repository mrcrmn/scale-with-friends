class_name Shapes
## Platzhaltergrafik aus Primitiven: abgerundete Quader, Kugeln, Kapseln, Zylinder.

static var _mesh_cache := {}


## Abgerundeter Quader. Jede Fläche ist ein Gitter, dessen Randpunkte auf eine
## Kugelschale um den inneren Quader projiziert werden: exakte Normalen, keine Nähte.
static func rounded_box_mesh(size: Vector3, radius: float, seg := 3) -> ArrayMesh:
	var key := "rb|%.3f|%.3f|%.3f|%.3f|%d" % [size.x, size.y, size.z, radius, seg]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var h := size * 0.5
	var r := clampf(radius, 0.001, minf(h.x, minf(h.y, h.z)))
	var inner := h - Vector3.ONE * r
	var coords: Array[PackedFloat32Array] = [_axis_coords(inner.x, r, seg), _axis_coords(inner.y, r, seg), _axis_coords(inner.z, r, seg)]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for axis in 3:
		for s: float in [-1.0, 1.0]:
			var u := (axis + 1) % 3
			var w := (axis + 2) % 3
			var cu := coords[u]
			var cw := coords[w]
			var base := verts.size()
			for i in cu.size():
				for j in cw.size():
					var p := Vector3.ZERO
					p[axis] = s * h[axis]
					p[u] = cu[i]
					p[w] = cw[j]
					var c := p.clamp(-inner, inner)
					var n := (p - c).normalized()
					verts.append(c + n * r)
					norms.append(n)
					uvs.append(Vector2(float(i) / (cu.size() - 1), float(j) / (cw.size() - 1)))
			var nw := cw.size()
			for i in cu.size() - 1:
				for j in nw - 1:
					var a := base + i * nw + j
					var b := base + (i + 1) * nw + j
					var c2 := base + (i + 1) * nw + j + 1
					var d := base + i * nw + j + 1
					_tri(verts, norms, idx, a, b, c2)
					_tri(verts, norms, idx, a, c2, d)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mesh_cache[key] = mesh
	return mesh


## Gitterkoordinaten einer Achse: dicht an den Rundungen, flach dazwischen.
static func _axis_coords(inner: float, r: float, seg: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for k in range(seg, 0, -1):
		out.append(-(inner + r * tan(float(k) / seg * PI * 0.25)))
	out.append(-inner)
	if inner > 0.0005:
		out.append(inner)
	for k in range(1, seg + 1):
		out.append(inner + r * tan(float(k) / seg * PI * 0.25))
	return out


## Dreieck im Uhrzeigersinn (Godot-Vorderseite) relativ zur Normalen anlegen.
static func _tri(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, a: int, b: int, c: int) -> void:
	var face := (v[b] - v[a]).cross(v[c] - v[a])
	if face.length_squared() < 1e-14:
		return
	if face.dot(n[a] + n[b] + n[c]) > 0.0:
		idx.append(a)
		idx.append(c)
		idx.append(b)
	else:
		idx.append(a)
		idx.append(b)
		idx.append(c)


# ---------------------------------------------------------------------------
# MeshInstance-Helfer
# ---------------------------------------------------------------------------

static func box(size: Vector3, color: Color, radius := -1.0, glow := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var r := radius if radius >= 0.0 else minf(size.x, minf(size.y, size.z)) * 0.18
	mi.mesh = rounded_box_mesh(size, r, 3 if r > 0.04 else 2)
	mi.material_override = Palette.mat(color, glow)
	return mi


static func sphere(radius: float, color: Color, glow := 0.0) -> MeshInstance3D:
	var key := "sp|%.3f" % radius
	if not _mesh_cache.has(key):
		var m := SphereMesh.new()
		m.radius = radius
		m.height = radius * 2.0
		m.radial_segments = 24
		m.rings = 12
		_mesh_cache[key] = m
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh_cache[key]
	mi.material_override = Palette.mat(color, glow)
	return mi


static func capsule(radius: float, height: float, color: Color) -> MeshInstance3D:
	var key := "cap|%.3f|%.3f" % [radius, height]
	if not _mesh_cache.has(key):
		var m := CapsuleMesh.new()
		m.radius = radius
		m.height = maxf(height, radius * 2.0)
		m.radial_segments = 20
		m.rings = 6
		_mesh_cache[key] = m
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh_cache[key]
	mi.material_override = Palette.mat(color)
	return mi


static func cylinder(radius: float, height: float, color: Color, glow := 0.0) -> MeshInstance3D:
	var key := "cyl|%.3f|%.3f" % [radius, height]
	if not _mesh_cache.has(key):
		var m := CylinderMesh.new()
		m.top_radius = radius
		m.bottom_radius = radius
		m.height = height
		m.radial_segments = 24
		_mesh_cache[key] = m
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh_cache[key]
	mi.material_override = Palette.mat(color, glow)
	return mi


## Torus, z. B. für Reifen oder den Timing-Ring.
static func torus(inner: float, outer: float, color: Color, glow := 0.0) -> MeshInstance3D:
	var key := "tor|%.3f|%.3f" % [inner, outer]
	if not _mesh_cache.has(key):
		var m := TorusMesh.new()
		m.inner_radius = inner
		m.outer_radius = outer
		m.rings = 24
		m.ring_segments = 12
		_mesh_cache[key] = m
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh_cache[key]
	mi.material_override = Palette.mat(color, glow)
	return mi


## Statischer Klotz mit Kollision, z. B. Wände und Möbel.
static func static_box(parent: Node, size: Vector3, pos: Vector3, color: Color, radius := -1.0, rot := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation = rot
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	body.add_child(box(size, color, radius))
	parent.add_child(body)
	return body


static func at(mi: Node3D, pos: Vector3, rot := Vector3.ZERO) -> Node3D:
	mi.position = pos
	mi.rotation = rot
	return mi


static func label(text: String, size := 64, color := Palette.INK) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.004
	l.modulate = color
	l.outline_size = 10
	l.outline_modulate = Palette.WHITE
	l.double_sided = true
	return l
