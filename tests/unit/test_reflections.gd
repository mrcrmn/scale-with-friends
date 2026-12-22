extends GutTest
## Spiegelungen: Geometrie des Spiegelfensters und Auswahl des Verfahrens.

const SIZE := Vector2(0.6, 1.3)


func _plane() -> Transform3D:
	# Wie der Garagenspiegel: an der rechten Wand, Blick nach -X
	return Transform3D(Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0)), Vector3(3.4, 0.95, -1.45))


func _pool() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3(11.6, 0.3, 9.3))


func test_plane_axes_are_right_handed() -> void:
	for p: Transform3D in [_plane(), _pool()]:
		assert_almost_eq(p.basis.determinant(), 1.0, 0.001)
		assert_almost_eq(MirrorView.camera(p, p * Vector3(0.2, 0.1, 2)).basis.determinant(), 1.0, 0.001)


func test_image_lies_behind_the_glass() -> void:
	var eye := Vector3(1.4, 1.2, -0.8)
	assert_almost_eq(MirrorView.depth(_plane(), eye), 2.0, 0.001)
	assert_almost_eq(MirrorView.image(_plane(), eye), Vector3(5.4, 1.2, -0.8), Vector3.ONE * 0.001)
	assert_lt(MirrorView.depth(_plane(), Vector3(4.0, 1, 0)), 0.0, "von hinten ist die Tiefe negativ")


## Ein Punkt im Raum muss in der schiefen Kamera dort landen, wo sein Lichtstrahl das Glas trifft.
func test_camera_and_uv_agree() -> void:
	for plane: Transform3D in [_plane(), _pool()]:
		var eye := plane * Vector3(0.35, 0.5, 1.8)
		var room := plane * Vector3(-0.6, -0.3, 2.5)
		var from := MirrorView.image(plane, eye)
		var cam := MirrorView.camera(plane, eye)
		var f := MirrorView.frustum(plane, SIZE, eye)
		var proj := Projection.create_frustum_aspect(f[0], SIZE.x / SIZE.y, f[1], f[2], 50.0)
		var clip := proj * _homogeneous(cam.affine_inverse() * room)
		var seen := Vector2(clip.x / clip.w * 0.5 + 0.5, 0.5 - clip.y / clip.w * 0.5)
		# derselbe Punkt über das Glas gerechnet
		var a := plane.affine_inverse() * from
		var b := plane.affine_inverse() * room
		var on := a.lerp(b, -a.z / (b.z - a.z))
		assert_almost_eq(seen, MirrorView.uv(Vector2(on.x, on.y), SIZE), Vector2.ONE * 0.002)


func _homogeneous(v: Vector3) -> Vector4:
	return Vector4(v.x, v.y, v.z, 1.0)


func test_near_plane_sits_on_the_glass() -> void:
	var f := MirrorView.frustum(_plane(), SIZE, Vector3(1.4, 0.95, -1.45), 0.01)
	assert_almost_eq(f[2], 2.01, 0.001)
	assert_gt(f[0], SIZE.y, "etwas weiter im Raum ist das Fenster größer")
	assert_almost_eq(f[1], Vector2.ZERO, Vector2.ONE * 0.001)
	assert_gt(MirrorView.frustum(_plane(), SIZE, Vector3(3.4, 0.95, -1.45))[2], 0.0, "Auge auf dem Glas")


func test_distance_counts_to_the_edge() -> void:
	assert_almost_eq(MirrorView.distance(_plane(), SIZE, Vector3(1.4, 0.95, -1.45)), 2.0, 0.001)
	assert_almost_eq(MirrorView.distance(_plane(), SIZE, Vector3(3.4, 0.95, -0.15)), 1.0, 0.001)


func test_words_and_fallback() -> void:
	assert_eq(ReflectChoice.parse("Raytraced"), ReflectChoice.Mode.RAYTRACED)
	assert_eq(ReflectChoice.parse(" off "), ReflectChoice.Mode.OFF)
	assert_eq(ReflectChoice.parse("quatsch"), ReflectChoice.DEFAULT)
	assert_eq(ReflectChoice.parse("", ReflectChoice.Mode.OFF), ReflectChoice.Mode.OFF)


func test_raytracing_needs_the_driver() -> void:
	var m := ReflectChoice.Mode
	assert_eq(ReflectChoice.effective(m.RAYTRACED, false), m.SIMPLE)
	assert_eq(ReflectChoice.effective(m.RAYTRACED, true), m.RAYTRACED)
	assert_eq(ReflectChoice.effective(m.OFF, true), m.OFF)
	assert_false(ReflectChoice.allowed(m.RAYTRACED, false))
	assert_true(ReflectChoice.allowed(m.SIMPLE, false))


func test_picture_size_follows_the_distance() -> void:
	var close := ReflectChoice.pixels(SIZE, 1.0, 75.0, 1080.0)
	var far := ReflectChoice.pixels(SIZE, 7.0, 75.0, 1080.0)
	assert_gt(close.y, far.y)
	assert_almost_eq(float(close.x) / close.y, SIZE.x / SIZE.y, 0.03, "Seitenverhältnis bleibt")
	assert_lte(ReflectChoice.pixels(SIZE, 0.0, 75.0, 2160.0).y, ReflectChoice.LEVELS[-1], "nach oben begrenzt")
	# An der Grenze einer Stufe bleibt das Bild beim Zurückgehen so groß, wie es war
	var edge := 0.0
	for i in 400:
		edge = 1.0 + i * 0.01
		if ReflectChoice.pixels(SIZE, edge, 75.0, 1080.0).y < close.y:
			break
	assert_eq(ReflectChoice.pixels(SIZE, edge, 75.0, 1080.0, close.y).y, close.y)
	assert_lt(ReflectChoice.pixels(SIZE, edge * 1.4, 75.0, 1080.0, close.y).y, close.y)


func test_strength_fades_out() -> void:
	assert_eq(ReflectChoice.strength(1.0, 9.0), 1.0)
	assert_eq(ReflectChoice.strength(9.0, 9.0), 0.0)
	assert_between(ReflectChoice.strength(8.0, 9.0), 0.01, 0.99)


func test_nearest_surfaces_win() -> void:
	var list: Array[Dictionary] = [
		{"distance": 5.0, "reach": 9.0, "facing": true, "seen": true},
		{"distance": 1.0, "reach": 9.0, "facing": false, "seen": true},
		{"distance": 2.0, "reach": 9.0, "facing": true, "seen": true},
		{"distance": 1.5, "reach": 9.0, "facing": true, "seen": false},
		{"distance": 12.0, "reach": 9.0, "facing": true, "seen": true},
	]
	assert_eq(ReflectChoice.pick(list, 1), [2] as Array[int])
	assert_eq(ReflectChoice.pick(list, 4), [2, 0] as Array[int])
	assert_eq(ReflectChoice.pick([], 1), [] as Array[int])
