extends GutTest
## Spiegelebene für Pfützen und nasse Straßen: Höhe, Nachführen, Ausblenden und Lage der zweiten Kamera.

const FRAME := 1.0 / 60.0


func _hits(heights: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var far := PuddlePlane.PROBES.keys()
	for i in heights.size():
		out.append(Vector2(far[i], heights[i]))
	return out


func _settle(p: PuddlePlane, ground: float, damp: float, seconds := 2.0) -> void:
	for i in int(seconds / FRAME):
		p.follow(FRAME, ground, damp)


# --- Höhe ----------------------------------------------------------------------------------------

func test_level_street() -> void:
	assert_almost_eq(PuddlePlane.level(_hits([21.0, 21.0, 21.0, 21.0, 21.0])), 21.0, 0.0001)


func test_level_lies_within_a_slope() -> void:
	var y := PuddlePlane.level(_hits([0.0, 0.15, 0.3, 0.54, 0.9]))      # 6 % bergauf
	assert_between(y, 0.15, 0.45, "nah vor der Kamera, nicht am fernen Ende")


func test_crates_and_walls_do_not_lift_the_plane() -> void:
	assert_almost_eq(PuddlePlane.level(_hits([0.0, 1.2, 0.0, 2.5, 0.0])), 0.0, 0.0001)


func test_kerb_moves_the_plane_only_a_little() -> void:
	var before := PuddlePlane.level(_hits([0.0, 0.0, 0.0, 0.0, 0.0]))
	var after := PuddlePlane.level(_hits([0.0, 0.0, 0.0, 0.14, 0.14]))
	assert_between(after - before, 0.0, 0.06)


func test_no_plane_on_a_bridge() -> void:
	assert_true(is_nan(PuddlePlane.level(_hits([INF, INF, 5.0, 5.0, 5.0]))))
	assert_almost_eq(PuddlePlane.level(_hits([5.0, 5.0, 5.0, INF, INF])), 5.0, 0.0001, "eine Brücke weiter vorn stört nicht")


func test_no_ground_means_no_plane() -> void:
	assert_true(is_nan(PuddlePlane.level(_hits([NAN, NAN, NAN, NAN, NAN]))))
	assert_almost_eq(PuddlePlane.level(_hits([NAN, 3.0, NAN, 3.0, NAN])), 3.0, 0.0001, "einzelne Lücken stören nicht")


# --- Nachführen ----------------------------------------------------------------------------------

func test_dry_ground_shows_nothing() -> void:
	var p := PuddlePlane.new()
	_settle(p, 0.0, 0.0)
	assert_eq(p.strength, 0.0)
	_settle(p, 0.0, 1.0)
	assert_eq(p.strength, 1.0)
	_settle(p, 0.0, 0.0)
	assert_eq(p.strength, 0.0, "trocknet wieder ab")


func test_plane_starts_on_the_ground_and_fades_in() -> void:
	var p := PuddlePlane.new()
	p.follow(FRAME, 21.0, 1.0)
	assert_eq(p.height, 21.0, "kein Anflug von null")
	assert_between(p.strength, 0.001, 0.2, "blendet ein statt aufzuspringen")


func test_plane_glides_over_a_kerb() -> void:
	var p := PuddlePlane.new()
	_settle(p, 0.0, 1.0)
	var last := p.height
	for i in 60:
		p.follow(FRAME, 0.14, 1.0)
		assert_lt(p.height - last, 0.025, "kein Sprung")
		last = p.height
	assert_almost_eq(p.height, 0.14, 0.005)
	assert_eq(p.strength, 1.0)


func test_a_leap_hides_the_image_before_the_plane_moves() -> void:
	var p := PuddlePlane.new()
	_settle(p, 0.0, 1.0)
	var moved := false
	for i in 120:
		var before := p.height
		p.follow(FRAME, 21.0, 1.0)
		if p.height != before:
			assert_lt(p.strength, 0.1, "die Ebene springt nur unsichtbar")
			moved = true
	assert_true(moved)
	assert_eq(p.height, 21.0)
	assert_eq(p.strength, 1.0)


func test_no_ground_fades_out_in_place() -> void:
	var p := PuddlePlane.new()
	_settle(p, 5.0, 1.0)
	_settle(p, NAN, 1.0)
	assert_eq(p.height, 5.0)
	assert_eq(p.strength, 0.0)


# --- Pfützen neben der Ebene ---------------------------------------------------------------------

func test_off_plane_puddles_fade() -> void:
	assert_eq(PuddlePlane.off_plane(0.0, 3.0), 1.0)
	assert_eq(PuddlePlane.off_plane(0.15, 3.0), 1.0, "ein Bordstein gehört noch dazu")
	assert_eq(PuddlePlane.off_plane(1.0, 3.0), 0.0)
	assert_eq(PuddlePlane.off_plane(-1.0, 3.0), 0.0, "darunter genauso")
	var last := 1.0
	for i in 100:
		var now := PuddlePlane.off_plane(i * 0.01, 3.0)
		assert_between(last - now, 0.0, 0.1, "blendet weich, ohne Kante")
		last = now


func test_far_puddles_may_lie_further_off() -> void:
	assert_eq(PuddlePlane.off_plane(1.2, 30.0), 1.0, "3 % Gefälle auf 40 m bleiben sichtbar")
	assert_lt(PuddlePlane.off_plane(1.2, 5.0), 0.01)


## Shader und Test rechnen mit denselben Zahlen.
func test_shader_uses_the_same_numbers() -> void:
	var code := FileAccess.get_file_as_string("res://world/weather/wet.gdshaderinc")
	for pair: Array in [["PUDDLE_NEAR", PuddlePlane.NEAR], ["PUDDLE_NEAR_PER_M", PuddlePlane.NEAR_PER_M], ["PUDDLE_OUT", PuddlePlane.OUT]]:
		var r := RegEx.create_from_string("const float %s = ([0-9.]+);" % pair[0])
		var hit := r.search(code)
		assert_not_null(hit, pair[0])
		if hit:
			assert_almost_eq(float(hit.get_string(1)), pair[1], 0.0001, pair[0])


# --- Zweite Kamera -------------------------------------------------------------------------------

## Ein Punkt und sein Spiegelbild: Wo das Hauptbild die Pfütze zeigt, steht im zweiten Bild (uv), was sich
## darin spiegelt.
func test_camera_and_uv_agree() -> void:
	var y := 21.3
	var view := Projection.create_perspective(75.0, 16.0 / 9.0, 0.05, 200.0)
	for look: Vector3 in [Vector3(3, -0.4, -8), Vector3(-5, -2, 1), Vector3(0.2, -3, 0.4)]:
		var eye := Transform3D(Basis.looking_at(look, Vector3(0.1, 1, 0).normalized()), Vector3(4, y + 1.6, -7))
		var under := PuddlePlane.camera(eye, y)
		assert_almost_eq(under.basis.determinant(), 1.0, 0.001, "gedreht, nicht gespiegelt")
		assert_almost_eq(under.origin.y, y - 1.6, 0.0001)
		var puddle := eye.origin + look * (1.6 / -look.y)
		var lamp := puddle + Vector3(look.x, -look.y, look.z) * 1.7      # dorthin prallt der Blick ab
		var main := _screen(view, eye, puddle)
		assert_almost_eq(_screen(view, under, lamp), PuddlePlane.uv(main), Vector2.ONE * 0.002)


func _screen(view: Projection, cam: Transform3D, p: Vector3) -> Vector2:
	var c := cam.affine_inverse() * p
	var clip := view * Vector4(c.x, c.y, c.z, 1.0)
	return Vector2(clip.x / clip.w * 0.5 + 0.5, 0.5 - clip.y / clip.w * 0.5)


func test_only_a_look_at_the_ground_needs_an_image() -> void:
	var at := func(degrees: float) -> Basis: return Basis(Vector3.RIGHT, deg_to_rad(degrees))
	assert_true(PuddlePlane.looks_down(at.call(0.0), 75.0))
	assert_true(PuddlePlane.looks_down(at.call(-60.0), 75.0))
	assert_true(PuddlePlane.looks_down(at.call(30.0), 75.0), "am unteren Bildrand liegt noch Straße")
	assert_false(PuddlePlane.looks_down(at.call(50.0), 75.0))


func test_picture_stays_small() -> void:
	assert_eq(PuddleView.pixels(Vector2(1920, 1080)), Vector2i(960, 540))
	assert_eq(PuddleView.pixels(Vector2(3840, 2160)), Vector2i(960, 540), "in 4K nicht größer")
	var odd := PuddleView.pixels(Vector2(1371, 777))
	assert_almost_eq(float(odd.x) / odd.y, 1371.0 / 777.0, 0.01, "Seitenverhältnis bleibt")


func test_view_leaves_out_hands_and_foreign_suns() -> void:
	var v := PuddleView.new()
	for layer: int in [BlobModel.LAYER_HANDS, MirrorSun.LAYER, MirrorSun.LAYER_REAL, PuddlePlane.LAYER_SKIP]:
		assert_eq(v.camera.cull_mask & layer, 0)
	assert_ne(v.camera.cull_mask & PuddleView.LAYER_SUN, 0)
	assert_ne(v.camera.cull_mask & MirrorLamps.LAYER_REAL, 0, "Lampen fehlen nicht, nur weil gerade ein Spiegel läuft")
	assert_eq(v.render_target_update_mode, SubViewport.UPDATE_DISABLED, "ruht, bis es nass ist")
	v.soft.free()
