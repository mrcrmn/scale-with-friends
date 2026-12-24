extends GutTest
## Bildqualität: wie viele Bildpunkte die 3D-Ansicht rechnet, Einstellung und Startargument.

const FULL_MAC := Vector2i(3600, 2338)


func after_each() -> void:
	RenderQuality._screen = false


func test_small_windows_stay_as_they_are() -> void:
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		assert_eq(RenderQuality.share(size, RenderQuality.Level.BALANCED), 1.0, "%s" % size)
	assert_eq(RenderQuality.share(Vector2i(1920, 1080), RenderQuality.Level.FAST), 1.0)
	assert_eq(RenderQuality.share(Vector2i.ZERO, RenderQuality.Level.FAST), 1.0, "minimiertes Fenster")


func test_big_screens_stop_at_the_limit() -> void:
	for level: RenderQuality.Level in [RenderQuality.Level.FAST, RenderQuality.Level.BALANCED]:
		var s := RenderQuality.share(FULL_MAC, level)
		assert_between(s, RenderQuality.LEAST, RenderQuality.WORTH)
		assert_almost_eq(FULL_MAC.x * FULL_MAC.y * s * s, RenderQuality.PIXELS[level], 0.05e6)
	assert_eq(RenderQuality.share(FULL_MAC, RenderQuality.Level.SHARP), 1.0, "Sharp rechnet alles")
	assert_eq(RenderQuality.share(Vector2i(7680, 4320), RenderQuality.Level.FAST), RenderQuality.LEAST, "8K: nie unter die Hälfte")


func test_higher_levels_never_look_worse() -> void:
	for size: Vector2i in [Vector2i(1920, 1080), Vector2i(3024, 1964), FULL_MAC, Vector2i(3840, 2160)]:
		assert_true(RenderQuality.share(size, RenderQuality.Level.FAST) <= RenderQuality.share(size, RenderQuality.Level.BALANCED))
		assert_true(RenderQuality.share(size, RenderQuality.Level.BALANCED) <= RenderQuality.share(size, RenderQuality.Level.SHARP))
	assert_false(RenderQuality.corners(RenderQuality.Level.FAST))
	assert_true(RenderQuality.corners(RenderQuality.Level.BALANCED))


func test_scaler_fits_the_driver() -> void:
	assert_eq(RenderQuality.scaler("metal"), Viewport.SCALING_3D_MODE_METALFX_SPATIAL)
	for driver in ["vulkan", "d3d12"]:
		assert_eq(RenderQuality.scaler(driver), Viewport.SCALING_3D_MODE_FSR, driver)


func test_someone_at_the_laptop_gets_every_pixel() -> void:
	var view := SubViewport.new()
	add_child_autofree(view)
	RenderQuality.on_screen(view, true)
	assert_true(RenderQuality._screen)
	assert_eq(view.scaling_3d_scale, 1.0)
	RenderQuality.on_screen(null, false)
	assert_false(RenderQuality._screen, "auch wenn die Kamera schon weg ist")


func test_choice_is_saved_and_unknown_words_fall_back() -> void:
	const FILE := "user://_test_quality.cfg"
	var s := FxSettings.new()
	assert_eq(s.quality, RenderQuality.DEFAULT)
	s.quality = RenderQuality.Level.FAST
	s.write(FILE)
	var back := FxSettings.new()
	back.read(FILE)
	assert_eq(back.quality, RenderQuality.Level.FAST)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))
	assert_eq(RenderQuality.parse("ultra"), RenderQuality.DEFAULT)
	assert_eq(RenderQuality.parse(" Sharp "), RenderQuality.Level.SHARP)


func test_panel_changes_it_at_once() -> void:
	var before := FxSettings.shared().quality
	var panel := SettingsPanel.new()
	add_child(panel)
	var fast: Array = panel.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Fast")
	assert_eq(fast.size(), 1)
	(fast[0] as Button).pressed.emit()
	assert_eq(FxSettings.shared().quality, RenderQuality.Level.FAST)
	assert_eq(get_tree().root.msaa_3d, Viewport.MSAA_2X)
	FxSettings.shared().quality = before
	RenderQuality.apply(get_tree().root)
	assert_eq(get_tree().root.msaa_3d, Viewport.MSAA_4X)
	panel.free()
