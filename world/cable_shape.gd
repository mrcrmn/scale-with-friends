class_name CableShape
extends RefCounted
## Form eines losen Kabels zwischen zwei Anschlüssen: Es verlässt beide in deren Richtung, hängt
## durch und liegt dazwischen in einem Bogen auf dem Boden. Ohne Szene testbar.

const RADIUS := 0.009
const SIDES := 6
const SAG := 0.3                 ## wie weit das Kabel ohne Boden durchhinge (m)


## Punkte von a nach b. a_dir und b_dir zeigen aus den Anschlüssen heraus, floor_y ist der Boden.
static func path(a: Vector3, a_dir: Vector3, b: Vector3, b_dir: Vector3, floor_y: float, sag := SAG) -> PackedVector3Array:
	var span := a.distance_to(b)
	var pull := clampf(span * 0.5, 0.05, 0.45)
	var a2 := a + a_dir * pull
	var b2 := b + b_dir * pull
	var n := clampi(ceili(span / 0.05), 10, 32)
	var out := PackedVector3Array()
	for i in n + 1:
		var t := float(i) / n
		var p := a.bezier_interpolate(a2, b2, b, t)
		p.y = maxf(p.y - sag * 4.0 * t * (1.0 - t), floor_y + RADIUS)
		out.append(p)
	out[0] = a
	out[n] = b
	return out


## Rundes Netz entlang der Punkte.
static func mesh(points: PackedVector3Array, radius := RADIUS) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var index := PackedInt32Array()
	var up := Vector3.UP
	for i in points.size():
		var dir := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var side := dir.cross(up if absf(dir.dot(up)) < 0.98 else Vector3.RIGHT).normalized()
		up = side.cross(dir).normalized()
		for k in SIDES:
			var angle := TAU * k / SIDES
			var n := up * cos(angle) + side * sin(angle)
			normals.append(n)
			verts.append(points[i] + n * radius)
	for i in points.size() - 1:
		for k in SIDES:
			var a := i * SIDES + k
			var b := i * SIDES + (k + 1) % SIDES
			index.append_array([a, a + SIDES, b, b, a + SIDES, b + SIDES])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out
