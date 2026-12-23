class_name GroundMesh
extends RefCounted
## Sammelt Bänder für paved.gdshader und Markierungen für marks.gdshader (Aufbau der Ecken steht dort).
## Ein Band ist eine Folge von Querreihen; jede Reihe hat gleich viele Ecken.

enum Rim { HARD, GRASS, SHOULDER, GUTTER }

const FAR := 30.0                ## „kein Rand in der Nähe“

var verts := PackedVector3Array()
var normals := PackedVector3Array()
var tangents := PackedFloat32Array()
var colors := PackedColorArray()
var uvs := PackedVector2Array()
var uvs2 := PackedVector2Array()
var indices := PackedInt32Array()
var _color := Color()
var _row := 0                    ## Ecken je Reihe
var _last := -1                  ## erste Ecke der vorigen Reihe


## Belag für die folgenden Reihen. lane = Mitte der Fahrspur neben der Achse (0 = keine Spuren).
func paint(surface: StringName, age: float, rim: Rim, lane := 0.0) -> void:
	_color = Color((Surfaces.index(surface) + 0.5) / 32.0, age, (float(rim) + 0.5) / 8.0, lane / 8.0)
	_last = -1


## Markierung für die folgenden Reihen (statt eines Belags): edge ist dann in jeder Ecke das halbe Maß.
func brush(kind: int, look: Vector3) -> void:
	_color = _mark_color(kind, look)
	_last = -1


static func _mark_color(kind: int, look: Vector3) -> Color:
	return Color((kind + 0.5) / 32.0, look.x, look.y, look.z)


## Neue Reihe: points quer von links nach rechts, uv je Ecke Meter quer und längs, edge je Ecke
## Abstand zum Rand (seitlich, Ende). across = Querrichtung (x, z).
func row(points: PackedVector3Array, norms: PackedVector3Array, uv: PackedVector2Array, edge: PackedVector2Array, across: Vector2) -> void:
	var first := verts.size()
	_row = points.size()
	verts.append_array(points)
	normals.append_array(norms)
	uvs.append_array(uv)
	uvs2.append_array(edge)
	for i in _row:
		colors.append(_color)
		tangents.append_array([across.x, 0.0, across.y, 1.0])
	if _last >= 0:
		for i in _row - 1:
			_quad(_last + i, _last + i + 1, first + i + 1, first + i)
	_last = first


## Fächer um eine Mitte (runde Ecken und Straßenenden); die Reihe rim läuft außen herum.
func fan(mid: Vector3, mid_edge: float, rim: PackedVector3Array, uv_of: Callable) -> void:
	var first := verts.size()
	for i in rim.size() + 1:
		var p := mid if i == 0 else rim[i - 1]
		verts.append(p)
		normals.append(Vector3.UP)
		uvs.append(uv_of.call(p))
		uvs2.append(Vector2(mid_edge if i == 0 else 0.0, FAR))
		colors.append(_color)
		tangents.append_array([1.0, 0.0, 0.0, 1.0])
	for i in rim.size() - 1:
		_triangle(first, first + 1 + i, first + 2 + i)
	_last = -1


## Fläche aus Dreiecken (Einmündungen); edge = Abstand jeder Ecke zum Rand.
func faces(points: PackedVector3Array, tris: PackedInt32Array, uv_of: Callable, edge: PackedVector2Array) -> void:
	var first := verts.size()
	verts.append_array(points)
	uvs2.append_array(edge)
	for p in points:
		normals.append(Vector3.UP)
		uvs.append(uv_of.call(p))
		colors.append(_color)
		tangents.append_array([1.0, 0.0, 0.0, 1.0])
	for i in range(0, tris.size(), 3):
		_triangle(first + tris[i], first + tris[i + 1], first + tris[i + 2])
	_last = -1


## Markierung: Viereck aus vier Ecken im Uhrzeigersinn ab links hinten, Lage in Metern um die Mitte.
## along: Teilstück eines längeren Strichs (von–bis längs der Mitte), sonst das ganze Viereck.
func mark(kind: int, corners: PackedVector3Array, size: Vector2, look: Vector3, right: Vector3, normal := Vector3.UP, along := Vector2.ZERO) -> void:
	if along == Vector2.ZERO:
		along = Vector2(-size.y, size.y)
	var first := verts.size()
	for i in 4:
		_point(kind, corners[i], Vector2(-size.x if i == 0 or i == 3 else size.x, along.x if i < 2 else along.y), size, look, right, normal)
	_quad(first, first + 1, first + 2, first + 3)


## Gefüllte konvexe Fläche.
func shape(kind: int, corners: PackedVector3Array, look: Vector3, right: Vector3, normal: Vector3) -> void:
	var first := verts.size()
	for c in corners:
		_point(kind, c, Vector2.ZERO, Vector2(FAR, FAR), look, right, normal)
	for i in range(1, corners.size() - 1):
		_triangle(first, first + i, first + i + 1)


func _point(kind: int, at: Vector3, uv: Vector2, size: Vector2, look: Vector3, right: Vector3, normal: Vector3) -> void:
	verts.append(at)
	normals.append(normal)
	uvs.append(uv)
	uvs2.append(size)
	colors.append(_mark_color(kind, look))
	tangents.append_array([right.x, right.y, right.z, 1.0])


func _quad(a: int, b: int, c: int, d: int) -> void:
	_triangle(a, b, c)
	_triangle(a, c, d)


## Vorderseite nach oben (Godot: im Uhrzeigersinn).
func _triangle(a: int, b: int, c: int) -> void:
	var up := (verts[c] - verts[a]).cross(verts[b] - verts[a]).dot(normals[a])
	indices.append_array([a, b, c] if up > 0.0 else [a, c, b])


func is_empty() -> bool:
	return indices.is_empty()


## Alle Ecken und Dreiecke als einfache Felder, und zurück (WorldBake).
func fields() -> Array:
	return [verts, normals, tangents, colors, uvs, uvs2, indices]


static func of(from: Array) -> GroundMesh:
	var g := GroundMesh.new()
	g.verts = from[0]
	g.normals = from[1]
	g.tangents = from[2]
	g.colors = from[3]
	g.uvs = from[4]
	g.uvs2 = from[5]
	g.indices = from[6]
	return g


func instance(mat: Material, label: String) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uvs2
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = label
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
