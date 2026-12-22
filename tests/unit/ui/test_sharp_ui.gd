extends GutTest
## Schrift und Icons folgen der echten Pixeldichte, Layout und Klicks bleiben gleich.


func test_alle_icons_sind_vektoren() -> void:
	for f in ResourceLoader.list_directory("res://assets/ui/icons"):
		if f.ends_with(".svg"):
			assert_true(load("res://assets/ui/icons/" + f) is DPITexture, "%s als DPITexture importieren" % f)


func test_icon_kommt_in_der_gezeichneten_groesse() -> void:
	assert_eq(UiKit.icon_tex("gpu").get_size(), Vector2(24, 24))
	assert_eq(UiKit.icon_tex("gpu", 40).get_size(), Vector2(40, 40))
	assert_same(UiKit.icon_tex("gpu", 40), UiKit.icon_tex("gpu", 40), "nur einmal gerastert")
	var r: TextureRect = autofree(UiKit.icon("gpu", 18))
	assert_eq(r.texture.get_size(), Vector2(18, 18))


## Wie der Laptop: doppelte Auflösung, Oberfläche weiter in logischen Punkten
func test_hoehere_aufloesung_aendert_weder_layout_noch_klicks() -> void:
	var vp := SubViewport.new()
	vp.disable_3d = true
	vp.size = GaragOS.SIZE * 2
	vp.size_2d_override = GaragOS.SIZE
	vp.size_2d_override_stretch = true
	add_child_autofree(vp)
	var b := Button.new()
	b.position = Vector2(1000, 600)
	b.size = Vector2(100, 40)
	vp.add_child(b)
	await wait_process_frames(2)
	assert_almost_eq(vp.get_oversampling(), 2.0, 0.01, "Schrift wird doppelt so fein gerastert")
	assert_eq(vp.get_visible_rect().size, Vector2(GaragOS.SIZE))
	watch_signals(b)
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = Vector2(1050, 620)
		e.global_position = e.position
		vp.push_input(e, true)
	assert_signal_emitted(b, "pressed")
