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


# --- Einstellung ---------------------------------------------------------------------------------

func test_choice_is_saved_and_unknown_words_fall_back() -> void:
	const FILE := "user://_test_reflect.cfg"
	var s := FxSettings.new()
	assert_eq(s.reflections, ReflectChoice.DEFAULT)
	s.reflections = ReflectChoice.Mode.RAYTRACED
	s.write(FILE)
	var back := FxSettings.new()
	back.read(FILE)
	assert_eq(back.reflections, ReflectChoice.Mode.RAYTRACED, "der Wunsch bleibt, auch wenn der Treiber ihn heute nicht kann")
	var file := ConfigFile.new()
	file.set_value("fx", "reflections", "holodeck")
	file.save(FILE)
	back.read(FILE)
	assert_eq(back.reflections, ReflectChoice.DEFAULT)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))


func test_panel_offers_raytracing_only_when_the_driver_can() -> void:
	var before := FxSettings.shared().reflections
	var panel := SettingsPanel.new()
	add_child(panel)
	var can := Reflections.can_trace()
	assert_false(can, "ohne Grafikkarte kein Raytracing")
	assert_eq(panel._choices.size(), 3)
	assert_true((panel._choices[ReflectChoice.Mode.RAYTRACED] as Button).disabled)
	assert_ne((panel._choices[ReflectChoice.Mode.RAYTRACED] as Button).tooltip_text, "", "mit Grund")
	assert_false((panel._choices[ReflectChoice.Mode.SIMPLE] as Button).disabled)
	panel._reflect(ReflectChoice.Mode.OFF)
	assert_eq(FxSettings.shared().reflections, ReflectChoice.Mode.OFF)
	assert_eq(panel._choices.size(), 3, "alle drei bleiben stehen")
	FxSettings.shared().reflections = before
	panel.free()


func test_pool_lies_flat_and_faces_up() -> void:
	var pool := PoolWater.new(Transform3D(Basis(Vector3.UP, 0.7), Vector3(3, 1, 2)))
	add_child_autofree(pool)
	var at := pool.surface.plane()
	assert_almost_eq(at.basis.z, Vector3.UP, Vector3.ONE * 0.001)
	assert_almost_eq(at.origin.y, 1.0 + PoolWater.LEVEL, 0.001)
	assert_gt(at.basis.determinant(), 0.0, "nicht gespiegelt")
	assert_almost_eq(pool.surface.size.x, PoolWater.RADIUS * 2.0, 0.001)


func test_wall_in_between_saves_the_picture() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	var s := MirrorSurface.new(Vector2(0.5, 1.2), ShaderMaterial.new())
	s.position = Vector3(500, 1, 0)
	root.add_child(s)
	Garage.solid(root, Vector3(6, 6, 0.2), Vector3(500, 1, 3))
	await wait_physics_frames(3)
	assert_true(s.behind_wall(Vector3(500, 1, 6)))
	s._check_at = -1000
	assert_false(s.behind_wall(Vector3(500, 1, 2)), "davor ist nichts im Weg")
	s._check_at = -1000
	assert_false(s.behind_wall(Vector3(510, 1, 6)), "an der Wand vorbei")


func test_mirror_sun_follows_the_real_one() -> void:
	var sun := DirectionalLight3D.new()
	add_child_autofree(sun)
	sun.rotation = Vector3(-0.8, 0.4, 0)
	sun.light_energy = 2.3
	var view := PlanarView.new()
	view.light_by([sun])
	add_child(view)
	assert_eq(sun.layers, MirrorSun.LAYER_REAL, "die echte Sonne liegt auf eigener Ebene")
	assert_eq(view.camera.cull_mask & MirrorSun.LAYER_REAL, 0, "die Spiegelkamera sieht sie nicht")
	assert_eq(view.camera.cull_mask & MirrorLamps.LAYER_REAL, 0, "auch nicht die Lampen, für die ein Zwilling leuchtet")
	assert_ne(view.camera.cull_mask & MirrorSun.LAYER, 0)
	view.suns[0].follow()
	assert_true(view.suns[0].visible)
	assert_almost_eq(view.suns[0].global_basis.z, sun.global_basis.z, Vector3.ONE * 0.001)
	assert_eq(view.suns[0].light_energy, sun.light_energy)
	view.rest()
	assert_false(view.suns[0].visible, "sonst schiene die Sonne doppelt")
	view.free()
	assert_eq(sun.layers, 1)


func test_sky_picture_runs_backwards() -> void:
	assert_almost_eq(RayView.sky_uv(Vector3.UP).y, 0.0, 0.001)
	assert_almost_eq(RayView.sky_uv(Vector3.FORWARD).x, 0.0, 0.001)
	assert_almost_eq(RayView.sky_uv(Vector3.LEFT).x, 0.25, 0.001)
	assert_almost_eq(RayView.sky_uv(Vector3.RIGHT).x, 0.75, 0.001)


func test_sky_is_read_again_when_the_clock_jumps() -> void:
	var noon := Vector3.UP
	assert_true(RayView.sky_jumped(Vector3.ZERO, noon), "beim ersten Mal immer")
	assert_false(RayView.sky_jumped(noon, noon.rotated(Vector3.RIGHT, deg_to_rad(1.0))), "die Uhr läuft nur weiter")
	assert_true(RayView.sky_jumped(noon, noon.rotated(Vector3.RIGHT, deg_to_rad(60.0))), "vorgespult")


## Der Himmel hinter den Strahlen kommt aus einem etwas größeren Bild derselben Kamera.
func test_sky_picture_is_found_by_direction() -> void:
	var plane := Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3(4, 0.3, -2))
	var size := Vector2(1.4, 1.1)
	var eye := Vector3(3.2, 1.7, 0.4)
	var rows := RaySky.rows(plane, size, eye)
	for p: Vector2 in [Vector2.ZERO, Vector2(0.7, 0.55), Vector2(-0.3, 0.2), Vector2(0.5, -0.5)]:
		var way := (plane * Vector3(p.x, p.y, 0) - MirrorView.image(plane, eye)).normalized()
		var at := Vector3(rows[0].x, rows[0].y, rows[0].z).dot(way)
		var down := Vector3(rows[1].x, rows[1].y, rows[1].z).dot(way)
		var w := Vector3(rows[2].x, rows[2].y, rows[2].z).dot(way)
		assert_almost_eq(Vector2(at, down) / w, MirrorView.uv(p, size), Vector2.ONE * 0.001, str(p))


func test_blob_keeps_its_shadow_layer_through_the_mirror() -> void:
	var m: BlobModel = autofree(BlobModel.new(Color.CORAL))
	var mi: MeshInstance3D = ModelLib.meshes(m)[0]
	var lamp := 1 << (House42.SHADE_LAYER - 1)
	mi.layers |= lamp                       # Nr. 42 betreten
	m.show_in_mirror()
	assert_eq(mi.layers, BlobModel.LAYER_SELF, "nur im Spiegel, sonst sähe man sich von innen")
	m.show_in_mirror()
	m.set_shadow_only(true)
	assert_eq(mi.layers, 1 | lamp, "wirft in Nr. 42 danach wieder Schatten")
