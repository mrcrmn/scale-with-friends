class_name BoatBody
## Kollision der fahrbaren Boote: ein hohler Kasten aus wenigen Formen, damit Ladung drin liegen bleibt und
## der Rumpf am Steg abgleitet. Den Grund spürt das Boot nicht hierüber, sondern über Boat._ground().

## Kästen je Boot: Mitte, Größe, Neigung (Grad um x, y, z)
const BOXES := {
	&"dinghy": [
		[Vector3(0, 0.02, 0.15), Vector3(1.1, 0.12, 2.9), Vector3.ZERO],
		[Vector3(0, 0.30, 1.62), Vector3(1.1, 0.42, 0.08), Vector3.ZERO],
		[Vector3(0, 0.72, 1.80), Vector3(0.28, 0.44, 0.36), Vector3.ZERO],
		[Vector3(0, 0.34, 0.30), Vector3(1.0, 0.06, 0.24), Vector3.ZERO],
	],
	&"workboat": [
		[Vector3(0, 0.20, 1.35), Vector3(2.3, 0.18, 4.1), Vector3.ZERO],
		[Vector3(0, -0.10, 1.35), Vector3(1.7, 0.42, 4.0), Vector3.ZERO],
		[Vector3(-1.21, 0.36, 1.40), Vector3(0.12, 0.92, 4.1), Vector3.ZERO],
		[Vector3(1.21, 0.36, 1.40), Vector3(0.12, 0.92, 4.1), Vector3.ZERO],
		[Vector3(0, 0.36, 3.42), Vector3(2.4, 0.92, 0.12), Vector3.ZERO],
		[Vector3(0, 0.90, -1.02), Vector3(1.84, 1.24, 0.96), Vector3.ZERO],
		[Vector3(0, 0.50, 0.30), Vector3(0.86, 0.42, 0.62), Vector3.ZERO],
		[Vector3(-0.93, 0.50, 0.38), Vector3(0.44, 0.40, 0.74), Vector3.ZERO],
		[Vector3(0.93, 0.50, 0.38), Vector3(0.44, 0.40, 0.74), Vector3.ZERO],
		[Vector3(0, 2.42, -0.46), Vector3(2.02, 0.08, 1.72), Vector3.ZERO],
	],
	&"pedalo": [
		[Vector3(0, 0.27, 0.12), Vector3(1.84, 0.10, 3.3), Vector3.ZERO],
		[Vector3(-0.42, 0.37, 0.05), Vector3(0.5, 0.14, 0.5), Vector3.ZERO],
		[Vector3(0.42, 0.37, 0.05), Vector3(0.5, 0.14, 0.5), Vector3.ZERO],
		[Vector3(-0.42, 0.40, 1.10), Vector3(0.5, 0.16, 0.5), Vector3.ZERO],
		[Vector3(0.42, 0.40, 1.10), Vector3(0.5, 0.16, 0.5), Vector3.ZERO],
		[Vector3(0, 0.95, -1.42), Vector3(0.34, 1.3, 0.42), Vector3(-12, 0, 0)],
	],
}
## Rundstäbe: Anfang, Ende, Radius
const TUBES := {
	&"dinghy": [
		[Vector3(-0.70, 0.215, 1.85), Vector3(-0.70, 0.215, -0.5), 0.2], [Vector3(0.70, 0.215, 1.85), Vector3(0.70, 0.215, -0.5), 0.2],
		[Vector3(-0.70, 0.22, -0.5), Vector3(-0.42, 0.32, -1.5), 0.2], [Vector3(0.70, 0.22, -0.5), Vector3(0.42, 0.32, -1.5), 0.2],
		[Vector3(-0.42, 0.32, -1.5), Vector3(0.0, 0.385, -1.82), 0.19], [Vector3(0.42, 0.32, -1.5), Vector3(0.0, 0.385, -1.82), 0.19],
	],
	&"pedalo": [
		[Vector3(-0.6, 0.02, 1.75), Vector3(-0.6, 0.06, -1.75), 0.2], [Vector3(0.6, 0.02, 1.75), Vector3(0.6, 0.06, -1.75), 0.2],
	],
}
## Bug des Arbeitsboots: Hülle um diese Punkte (rechte Seite, links gespiegelt)
const BOW: Array[Vector3] = [Vector3(1.24, 0.82, -0.6), Vector3(1.08, -0.04, -0.6), Vector3(0.1, -0.42, -0.6), Vector3(1.10, 1.0, -1.8), Vector3(0.84, 0.08, -1.8),
	Vector3(0.74, 1.16, -2.8), Vector3(0.46, 0.30, -2.8), Vector3(0.32, 1.30, -3.45), Vector3(0.10, 0.62, -3.6), Vector3(0.05, 1.36, -3.78)]


static func build(boat: RigidBody3D, id: StringName) -> void:
	for e: Array in BOXES.get(id, []):
		var box := BoxShape3D.new()
		box.size = e[1]
		_add(boat, box, Transform3D(Basis.from_euler(e[2] * (PI / 180.0)), e[0]))
	for e: Array in TUBES.get(id, []):
		var a: Vector3 = e[0]
		var b: Vector3 = e[1]
		var tube := CapsuleShape3D.new()
		tube.radius = e[2]
		tube.height = a.distance_to(b) + 2.0 * tube.radius
		_add(boat, tube, Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5))
	if id == &"workboat":
		var points := PackedVector3Array(BOW)
		for p in BOW:
			points.append(Vector3(-p.x, p.y, p.z))
		var bow := ConvexPolygonShape3D.new()
		bow.points = points
		_add(boat, bow, Transform3D())


static func _add(boat: RigidBody3D, shape: Shape3D, xf: Transform3D) -> void:
	var c := CollisionShape3D.new()
	c.shape = shape
	c.transform = xf
	boat.add_child(c)
