extends GutTest
## Pausenmenü: hält die Zeit an, geht mit Esc schrittweise zurück, meldet das Verlassen.


class FakeWorld extends Node3D:
	signal leave_requested(quit: bool)
	var van: Van
	var local_blob: Blob


var world: FakeWorld


func before_each() -> void:
	Controls.ensure()
	Van.ensure_input_actions()
	world = add_child_autofree(FakeWorld.new())


func after_each() -> void:
	get_tree().paused = false


func _menu() -> PauseMenu:
	var m := PauseMenu.new(null, world)
	world.add_child(m)
	m.open()
	return m


func _esc() -> InputEventAction:
	var e := InputEventAction.new()
	e.action = "pause"
	e.pressed = true
	return e


func test_time_stops_and_runs_again() -> void:
	var m := _menu()
	assert_true(get_tree().paused)
	assert_eq(m.process_mode, Node.PROCESS_MODE_ALWAYS)
	m.close()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(get_tree().paused)


func test_esc_leaves_the_keys_first() -> void:
	var m := _menu()
	m._show_keys(true)
	m._input(_esc())
	assert_false(m.is_queued_for_deletion(), "erst zurück zum Menü")
	assert_true(m._buttons.visible)
	m._input(_esc())
	assert_true(m.is_queued_for_deletion())


func test_leaving_is_reported() -> void:
	watch_signals(world)
	_menu()._leave(true)
	assert_signal_emitted_with_parameters(world, "leave_requested", [true])


func test_every_key_in_the_help_does_something() -> void:
	for r: Array in KeyHelp.FOOT + KeyHelp.VAN + KeyHelp.PAD_FOOT + KeyHelp.PAD_VAN + KeyHelp.PAD_MENU:
		for action: String in r[2]:
			assert_true(InputMap.has_action(action), "%s: %s" % [r[1], action])
