class_name SolidBuilder
extends RefCounted
## Baut Körper aus Querschnitten: ein Mesh, das mit einem Aufruf gezeichnet wird (die Farben stecken
## in den Ecken), dazu auf Wunsch die passende Kollision.
## Für Bauwerke, die dem Gelände folgen müssen (Brücken, Mauern, Treppen) und deshalb nicht
## fertig aus Blender kommen können. Flache Normalen, Vorderseiten zeigen immer nach außen.

const LAYER := 1               ## Kollision auf derselben Ebene wie das Gelände

static var _paint: StandardMaterial3D

var _verts := {}               ## Color → Ecken, je drei ein Dreieck
var _normals := {}             ## Color → Normalen dazu
var _faces := PackedVector3Array()
var _shapes: Array[Array] = [] ## [Form, Lage] für einfache Kollision


## Körper aus gleich großen, konvexen Querschnitten (Punkte reihum). solid: mit Kollision.
func loft(rings: Array[PackedVector3Array], color: Color, solid := true) -> void:
	if rings.size() < 2:
		return
	var tris := PackedVector3Array()
	var n := rings[0].size()
	for i in rings.size() - 1:
		for k in n:
			var a := rings[i][k]
			var b := rings[i][(k + 1) % n]
			var c := rings[i + 1][(k + 1) % n]
			var d := rings[i + 1][k]
			tris.append_array([a, b, c, a, c, d])
	var last := rings[rings.size() - 1]
	for k in range(1, n - 1):
		tris.append_array([rings[0][0], rings[0][k + 1], rings[0][k]])
		tris.append_array([last[0], last[k], last[k + 1]])
	_add(tris, color, solid)


## Quader mit Mitte, Größe und Drehung.
func box(center: Vector3, size: Vector3, color: Color, basis := Basis.IDENTITY, solid := true) -> void:
	var h := size * 0.5
	var rings: Array[PackedVector3Array] = []
	for z: float in [-h.z, h.z]:
		var ring := PackedVector3Array()
		for c: Vector2 in [Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)]:
			ring.append(center + basis * Vector3(c.x, c.y, z))
		rings.append(ring)
	loft(rings, color, false)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		_shapes.append([shape, Transform3D(basis, center)])


## Unsichtbarer Quader, der nur anstößt (Geländer, Brüstungen).
func bumper(center: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_shapes.append([shape, Transform3D(basis, center)])


## Rundstab von a nach b (Kabel, Pfosten, Handläufe).
func rod(a: Vector3, b: Vector3, radius: float, color: Color, sides := 6, solid := false) -> void:
	var dir := (b - a).normalized()
	var u := dir.cross(Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.UP).normalized()
	var v := dir.cross(u)
	var rings: Array[PackedVector3Array] = []
	for p: Vector3 in [a, b]:
		var ring := PackedVector3Array()
		for k in sides:
			var t := TAU * k / sides
			ring.append(p + (u * cos(t) + v * sin(t)) * radius)
		rings.append(ring)
	loft(rings, color, solid)


## Viereck mit sichtbarer Seite in Richtung out.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, color: Color, solid := false) -> void:
	var tris := PackedVector3Array([a, b, c, a, c, d])
	if (c - a).cross(b - a).dot(out) < 0.0:
		tris = PackedVector3Array([a, c, b, a, d, c])
	_emit(tris, color, solid)


## Fertige Dreiecke; orientiert sie nach dem Volumen (Körper müssen geschlossen sein).
func _add(tris: PackedVector3Array, color: Color, solid: bool) -> void:
	var volume := 0.0
	var origin := tris[0]
	for i in range(0, tris.size(), 3):
		volume += (tris[i] - origin).dot((tris[i + 1] - origin).cross(tris[i + 2] - origin))
	if volume > 0.0:       # Godot: Vorderseite im Uhrzeigersinn
		for i in range(0, tris.size(), 3):
			var t := tris[i + 1]
			tris[i + 1] = tris[i + 2]
			tris[i + 2] = t
	_emit(tris, color, solid)


func _emit(tris: PackedVector3Array, color: Color, solid: bool) -> void:
	var verts: PackedVector3Array = _verts.get(color, PackedVector3Array())
	var normals: PackedVector3Array = _normals.get(color, PackedVector3Array())
	for i in range(0, tris.size(), 3):
		var nrm := (tris[i + 2] - tris[i]).cross(tris[i + 1] - tris[i])
		if nrm.length_squared() < 1e-10:
			continue
		nrm = nrm.normalized()
		for k in 3:
			verts.append(tris[i + k])
			normals.append(nrm)
			if solid:
				_faces.append(tris[i + k])
	_verts[color] = verts
	_normals[color] = normals


## Knoten mit einem Mesh und der Kollision. Farben aus glow leuchten (je eine eigene Fläche).
func build(label: String, glow := {}) -> Node3D:
	var root := Node3D.new()
	root.name = label
	if not _verts.is_empty():
		var mesh := ArrayMesh.new()
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		for color: Color in _verts:
			if glow.has(color):
				_surface(mesh, _verts[color], _normals[color], PackedColorArray(), Palette.mat(color, glow[color]))
				continue
			verts.append_array(_verts[color])
			normals.append_array(_normals[color])
			var part := PackedColorArray()
			part.resize((_verts[color] as PackedVector3Array).size())
			part.fill(Palette.mat(color).albedo_color)      # samt jeder Umrechnung der Palette
			colors.append_array(part)
		if not verts.is_empty():
			_surface(mesh, verts, normals, colors, _painted())
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = mesh
		root.add_child(mi)
	if not _faces.is_empty() or not _shapes.is_empty():
		var body := StaticBody3D.new()
		body.name = "Kollision"
		body.collision_layer = LAYER
		body.collision_mask = 0
		if not _faces.is_empty():
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(_faces)
			_collider(body, shape, Transform3D.IDENTITY)
		for s in _shapes:
			_collider(body, s[0], s[1])
		root.add_child(body)
	return root


## Modell mit vielen matten Farben zu einer Fläche zusammenlegen (ein Aufruf statt einem je Farbe).
## Leuchtendes und Durchsichtiges bleibt für sich.
static func merged(source: Mesh, materials: Array[Material]) -> ArrayMesh:
	var out := ImporterMesh.new()
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var index := PackedInt32Array()
	for i in source.get_surface_count():
		var a := source.surface_get_arrays(i)
		var mat := materials[i] as StandardMaterial3D
		if mat.emission_enabled or mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			out.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, mat)
			continue
		var first := verts.size()
		verts.append_array(a[Mesh.ARRAY_VERTEX])
		normals.append_array(a[Mesh.ARRAY_NORMAL])
		var part := PackedColorArray()
		part.resize(verts.size() - first)
		part.fill(mat.albedo_color)
		colors.append_array(part)
		for k: int in a[Mesh.ARRAY_INDEX]:
			index.append(first + k)
	if not verts.is_empty():
		all[Mesh.ARRAY_VERTEX] = verts
		all[Mesh.ARRAY_NORMAL] = normals
		all[Mesh.ARRAY_COLOR] = colors
		all[Mesh.ARRAY_INDEX] = index
		out.add_surface(Mesh.PRIMITIVE_TRIANGLES, all, [], {}, _painted())
	out.generate_lods(60.0, 0.0, [])
	return out.get_mesh()


static func _surface(mesh: ArrayMesh, verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, mat: Material) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	if not colors.is_empty():
		arrays[Mesh.ARRAY_COLOR] = colors
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, mat)


## Wie Palette.mat(), nur kommt die Farbe aus den Ecken.
static func _painted() -> StandardMaterial3D:
	if _paint == null:
		_paint = Palette.mat(Color.WHITE).duplicate()
		_paint.albedo_color = Color.WHITE
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
	return _paint


static func _collider(body: StaticBody3D, shape: Shape3D, xf: Transform3D) -> void:
	var c := CollisionShape3D.new()
	c.shape = shape
	c.transform = xf
	body.add_child(c)
