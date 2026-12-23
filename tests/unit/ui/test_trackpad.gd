extends GutTest
## Rollen mit erzeugten Eingaben auf dem ganzen Weg: vom Fenster durch den 3D-Bildschirm des Laptops in
## GaragOS, und auf der Karte im Telefon.

const Fixture := preload("res://tests/unit/ui/ui_fixture.gd")

var laptop: Laptop


func before_each() -> void:
	Controls.ensure()
	Fixture.start_game()


func after_each() -> void:
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	Game.stop()


# --- Laptop -------------------------------------------------------------------------

## Laptop, vor dem gerade jemand sitzt: Die Kamera steht schon vor dem Display.
func _sit_down(app: StringName) -> void:
	laptop = Laptop.new()
	add_child_autofree(laptop)
	laptop.user = autofree(Blob.new())
	laptop._cam = Camera3D.new()
	laptop._cam.top_level = true
	laptop._cam.fov = Laptop.CAM_FOV
	laptop.add_child(laptop._cam)
	laptop._cam.global_transform = laptop._docked_transform()
	laptop._docked = true
	laptop.os.open(app)
	await wait_process_frames(3)


## Fensterpunkt, an dem dieser Punkt von GaragOS zu sehen ist (Umkehrung von Laptop._to_os)
func _window_at(os_point: Vector2) -> Vector2:
	var vis := laptop.get_viewport().get_visible_rect().size
	var uv := os_point / Vector2(GaragOS.SIZE)
	var p := laptop._screen.global_transform * Vector3((uv.x - 0.5) * Laptop.SCREEN.x, (0.5 - uv.y) * Laptop.SCREEN.y, 0.0)
	var local := laptop._cam.global_transform.affine_inverse() * p
	var half := tan(deg_to_rad(laptop._cam.fov) * 0.5)
	var ndc := Vector2(local.x / -local.z / half * vis.y / vis.x, -local.y / -local.z / half)
	return (ndc + Vector2.ONE) * 0.5 * vis


func _pan(at: Vector2, delta: Vector2) -> InputEventPanGesture:
	var e := InputEventPanGesture.new()
	e.position = at
	e.delta = delta
	return e


func _wheel(at: Vector2, button: MouseButton, factor := 1.0) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.position = at
	e.global_position = at
	e.button_index = button
	e.pressed = true
	e.factor = factor
	return e


func test_laptop_rollt_mit_geste_und_feinem_mausrad() -> void:
	await _sit_down(&"shop")
	var scroll := laptop.os._scroll
	var mid := _window_at(scroll.get_global_rect().get_center())
	assert_almost_eq(laptop._to_os(mid) as Vector2, scroll.get_global_rect().get_center(), Vector2.ONE)
	for i in 10:
		laptop._input(_pan(mid, Vector2(0.02, 0.2)))
	var by_hand := scroll.scroll_vertical
	assert_almost_eq(float(by_hand), WheelScroll.glide(Vector2(0.02, 0.2)).y * 10.0, 1.0, "Trackpad auf dem Mac")
	for i in 40:
		laptop._input(_wheel(mid, MOUSE_BUTTON_WHEEL_DOWN, 0.05))
	assert_almost_eq(float(scroll.scroll_vertical), by_hand + WheelScroll.NOTCH * 2.0, 2.0, "Trackpad unter Windows")
	laptop._input(_pan(_window_at(Vector2(-400, 300)), Vector2(0, -50)))
	assert_gt(scroll.scroll_vertical, by_hand, "neben dem Display passiert nichts")


func test_rollen_ueber_einem_regler_verstellt_ihn_nicht() -> void:
	await _sit_down(&"compute")
	var sliders := laptop.os._body_holder.find_children("*", "HSlider", true, false)
	assert_gt(sliders.size(), 0)
	var sl: HSlider = sliders[0]
	var before := sl.value
	var at := _window_at(sl.get_global_rect().get_center())
	laptop._input(_wheel(at, MOUSE_BUTTON_WHEEL_UP))
	laptop._input(_wheel(at, MOUSE_BUTTON_WHEEL_DOWN, 0.1))
	laptop._input(_pan(at, Vector2(3, 1)))
	assert_eq(sl.value, before)


# --- Karte im Telefon ---------------------------------------------------------------

func _map() -> Phone:
	var p := Phone.new()
	add_child_autofree(p)
	p.open(&"map")
	await wait_process_frames(2)
	return p


func _view(p: Phone) -> MapView:
	return p._body.find_children("*", "MapView", true, false)[0]


func test_karte_mit_zwei_fingern_verschieben() -> void:
	var p := await _map()
	var v := _view(p)
	var at := v.get_global_rect().get_center()
	var start := v._center
	get_viewport().push_input(_pan(at, Vector2(1.0, 0.5)), true)
	assert_gt(v._center.x, start.x, "nach Osten")
	assert_gt(v._center.y, start.y, "und nach Süden")
	assert_eq(p.map_look, v._center, "das Telefon merkt sich die Stelle")
	assert_eq(p._scroll.scroll_vertical, 0, "die Seite dahinter rollt nicht mit")
	var x := v._center.x
	get_viewport().push_input(_wheel(at, MOUSE_BUTTON_WHEEL_LEFT, 0.5), true)
	assert_lt(v._center.x, x, "waagerechtes Rad")
	# Nach dem Neuaufbau steht sie noch dort, der Knopf holt sie zurück
	var there := p.map_look
	p._refresh(true)
	await wait_process_frames(2)
	assert_eq(_view(p)._center, there)
	p.open(&"map")
	await wait_process_frames(2)
	assert_eq(_view(p).look, Vector2.INF)


func test_karte_mit_der_maus_ziehen() -> void:
	var v := _view(await _map())
	var start := v._center
	var e := InputEventMouseMotion.new()
	e.position = v.get_global_rect().get_center()
	e.global_position = e.position
	e.relative = Vector2(-40, 0)
	v._gui_input(e)
	assert_eq(v._center, start, "ohne Taste nicht")
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	v._gui_input(e)
	assert_gt(v._center.x, start.x, "nach links gezogen, weiter östlich")


func test_karte_zoomt_je_raste_eine_stufe() -> void:
	var p := await _map()
	var v := _view(p)
	assert_eq(v.zoom_i, 1)
	for i in 8:
		v._gui_input(_wheel(Vector2.ZERO, MOUSE_BUTTON_WHEEL_UP, 0.05))
	assert_eq(v.zoom_i, 1, "feines Rollen springt nicht durch die Stufen")
	v._gui_input(_wheel(Vector2.ZERO, MOUSE_BUTTON_WHEEL_UP))
	assert_eq(v.zoom_i, 2)
	var pinch := InputEventMagnifyGesture.new()
	pinch.factor = 0.9
	for i in 3:
		v._gui_input(pinch)
	assert_eq(v.zoom_i, 1, "zusammenziehen zeigt mehr")


func test_am_kartenrand_ist_schluss() -> void:
	var px := Vector2(350, 350)
	assert_eq(MapView.panned(Vector2(0.9, 0.5), Vector2(9999, 0), 2.5, px), Vector2(0.8, 0.5))
	assert_eq(MapView.panned(Vector2(0.3, 0.6), Vector2(80, 80), 1.0, px), Vector2(0.5, 0.5), "ganze Karte")
	assert_almost_eq(MapView.panned(Vector2(0.5, 0.5), Vector2(35, 0), 2.0, px), Vector2(0.55, 0.5), Vector2.ONE * 0.001)
