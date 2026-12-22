extends GutTest
## Lose Kabel: enden an beiden Anschlüssen, liegen auf dem Boden und haben ein sauberes Netz.

const A := Vector3(0, 0.05, 0)
const B := Vector3(1.6, 0.06, 0.4)


func test_enden_sitzen_an_den_anschluessen() -> void:
	var path := CableShape.path(A, Vector3.BACK, B, Vector3.FORWARD, 0.0)
	assert_eq(path[0], A)
	assert_eq(path[path.size() - 1], B)


func test_kabel_bleibt_ueber_dem_boden_und_liegt_auf() -> void:
	var path := CableShape.path(A, Vector3.BACK, B, Vector3.FORWARD, 0.01)
	var lying := 0
	for p in path:
		assert_gte(p.y, 0.01 + CableShape.RADIUS - 0.0001)
		if p.y < 0.01 + CableShape.RADIUS + 0.001:
			lying += 1
	assert_gt(lying, 3, "in der Mitte liegt es")


func test_kabel_verlaesst_den_anschluss_in_seiner_richtung() -> void:
	var path := CableShape.path(A, Vector3.BACK, B, Vector3.FORWARD, 0.0)
	var start := path[1] - path[0]
	assert_gt(start.z, absf(start.x) * 0.9)
	assert_gt(CableShape.path(A, Vector3.BACK, A, Vector3.BACK, 0.0).size(), 2, "auch ohne Abstand kein Fehler")


func test_netz_ist_vollstaendig_und_zeigt_nach_aussen() -> void:
	var path := CableShape.path(A, Vector3.BACK, B, Vector3.FORWARD, 0.0)
	var mesh := CableShape.mesh(path)
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	assert_eq(verts.size(), path.size() * CableShape.SIDES)
	assert_eq(index.size(), (path.size() - 1) * CableShape.SIDES * 6)
	# Godot zeichnet Dreiecke im Uhrzeigersinn: das Kreuzprodukt zeigt dann nach innen
	for i in range(0, index.size(), 3):
		var a := verts[index[i]]
		var face := (verts[index[i + 1]] - a).cross(verts[index[i + 2]] - a)
		assert_lt(face.dot(normals[index[i]]), 0.0)


## Das gezogene Kabel (Cable) bekommt seine Form erst im Shader. Die rohen Ecken bleiben trotzdem klein:
## Raytracing und Prüfungen lesen sie so, wie sie im Netz stehen.
func test_rohes_netz_des_gezogenen_kabels_bleibt_am_anschluss() -> void:
	var box := Cable._tube(60).get_aabb()
	assert_lt(box.get_longest_axis_size(), Cable.THICK * 2.5)
