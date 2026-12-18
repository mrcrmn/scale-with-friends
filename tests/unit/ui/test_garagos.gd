extends GutTest
## Baut jede Laptop-App mit echten Spieldaten einmal auf (fängt Laufzeitfehler in den Apps ab).


func before_each() -> void:
	Game.start()
	var s := Game.sim
	s.add_server(1, &"server_racklord_2u", 0)
	s.add_gpu(2, 1, &"gpu_verdia", 80.0)
	Game.command(AppCommands.order(&"fan_frostbyte", 1))
	for i in 40:
		s.step(60.0)
	Game.feed.push_events(s.take_events())
	Game._snap_dirty = true


func after_each() -> void:
	Game.stop()


func _os() -> GaragOS:
	var os := GaragOS.new()
	add_child_autofree(os)
	return os


func test_alle_apps_bauen() -> void:
	var os := _os()
	for a: Array in os.apps:
		os.open(a[0])
		assert_eq(os.app, a[0])
		assert_eq(os._body_holder.get_child_count(), 1, "App %s hat einen Inhalt" % a[0])
		assert_eq(os._header_title.text, Fmt.t(a[2]))


func test_training_und_preise() -> void:
	var os := _os()
	var models: Array = Game.snapshot().models
	assert_true(os.run(AppCommands.start_training(models[0].id)), "Training startet")
	os.open(&"models")
	assert_eq(os._body_holder.get_child_count(), 1)
	os.state["cart"] = {models[0].id: 1}
	os.state.erase("cart")
	os.set_state("shop_filter", &"gpu")
	os.open(&"shop")
	assert_eq(os._body_holder.get_child_count(), 1)


func test_fehlgeschlagener_befehl_gibt_toast() -> void:
	var os := _os()
	assert_false(os.run(AppCommands.return_order(999999)))
	assert_eq(os._toast_box.get_child_count(), 1)
