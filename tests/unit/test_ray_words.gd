extends GutTest
## Schrift als Netz für das Raytracing (RayWords), ohne Grafikkarte.


func _label(text: String) -> Label3D:
	var l := Shapes.label(text)
	add_child_autofree(l)
	return l


func test_letters_lie_where_the_label_draws_them() -> void:
	for setup: Array in [["GARAGE", HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Vector2.ZERO],
			["Two\nlines here", HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, Vector2(30, -12)],
			["Right", HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_BOTTOM, Vector2.ZERO]]:
		var l := _label(setup[0])
		l.horizontal_alignment = setup[1]
		l.vertical_alignment = setup[2]
		l.offset = setup[3]
		await wait_process_frames(2)
		var real := l.get_aabb()
		var ours := RayWords.build(l, 2).get_aabb()
		gut.p("%s: Schild %s, Netz %s" % [setup[0].c_escape(), real, ours])
		assert_almost_eq(ours.get_center().x, real.get_center().x, 0.03, setup[0])
		assert_almost_eq(ours.get_center().y, real.get_center().y, 0.05, setup[0])
		assert_almost_eq(ours.size.x, real.size.x, 0.05, setup[0])


func test_same_sign_shares_its_mesh() -> void:
	var words := RayWords.new()
	assert_same(words.mesh(_label("FREE"), 2), words.mesh(_label("FREE"), 2))
	assert_not_same(words.mesh(_label("FREE"), 2), words.mesh(_label("SOLD"), 2))


func test_rim_lies_behind_the_letters() -> void:
	var l := _label("A")
	var full := RayWords.build(l, 2)
	assert_eq(full.get_surface_count(), 2)
	assert_eq(RayWords.colors(l, 2).size(), 2)
	assert_lt(full.surface_get_arrays(0)[Mesh.ARRAY_VERTEX][0].z, full.surface_get_arrays(1)[Mesh.ARRAY_VERTEX][0].z)
	assert_eq(RayWords.build(l, 1).get_surface_count(), 1)
	assert_eq((RayWords.colors(l, 1)[0] as StandardMaterial3D).albedo_color, l.modulate)


func test_small_or_turning_signs_stay_away() -> void:
	var l := _label("SMALL PRINT")
	assert_eq(RayWords.detail(l, 2.0), 2)
	assert_eq(RayWords.detail(l, 60.0), 0, "zu klein")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	assert_eq(RayWords.detail(l, 2.0), 0, "Namensschild")
	assert_eq(RayWords.detail(_label("  "), 2.0), 0, "leer")


func test_letters_stay_light() -> void:
	var l := _label("The quick brown fox jumps over the lazy dog 0123456789")
	var n: int = RayWords.build(l, 1).surface_get_array_len(0)
	gut.p("%d Ecken" % n)
	assert_lt(n, 54 * 300)


func _area(t: PackedVector2Array) -> float:
	var sum := 0.0
	for i in range(0, t.size(), 3):
		sum += absf((t[i + 1] - t[i]).cross(t[i + 2] - t[i])) * 0.5
	return sum


func test_holes_stay_open_and_crossing_outlines_fill_once() -> void:
	var ring: Array[PackedVector2Array] = [PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(10, 10), Vector2(0, 10)]),
			PackedVector2Array([Vector2(2, 2), Vector2(2, 8), Vector2(8, 8), Vector2(8, 2)])]
	assert_almost_eq(_area(RayWords.cut(ring, 0.1)), 64.0, 0.01, "Loch gegen den Umlauf")
	var cross: Array[PackedVector2Array] = [PackedVector2Array([Vector2(4, 0), Vector2(6, 0), Vector2(6, 10), Vector2(4, 10)]),
			PackedVector2Array([Vector2(0, 4), Vector2(10, 4), Vector2(10, 6), Vector2(0, 6)])]
	assert_almost_eq(_area(RayWords.cut(cross, 0.1)), 36.0, 0.01, "zwei Balken übereinander")


## Alle Schriften des Spiels: jedes Zeichen bekommt Fläche, keines ragt über seinen Platz hinaus.
func test_every_font_of_the_game_can_be_cut() -> void:
	for file: String in ["", "res://assets/fonts/Fredoka.ttf", "res://assets/fonts/Nunito.ttf", "res://assets/fonts/JetBrainsMono.ttf"]:
		var l := _label("")
		l.font = load(file) if file else null
		for c in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyzäöüß0123456789&%$@!?#+=":
			l.text = c
			var t := RayWords.outline(l)
			var area := _area(t)
			assert_between(area, 40.0, 64.0 * 64.0, "%s in %s" % [c, file.get_file()])
	assert_push_error_count(0)


func test_line_break_leaves_no_mark() -> void:
	var one := _area(RayWords.outline(_label("This is not"))) + _area(RayWords.outline(_label("a meeting room")))
	assert_almost_eq(_area(RayWords.outline(_label("This is not\na meeting room"))), one, 1.0)
	assert_almost_eq(_area(RayWords.outline(_label("This is not \n\ta meeting room"))), one, 1.0)
