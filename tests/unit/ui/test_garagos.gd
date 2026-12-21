extends GutTest
## Baut jede Laptop-App mit echten Spieldaten einmal auf (fängt Laufzeitfehler in den Apps ab).

const Fixture := preload("res://tests/unit/ui/ui_fixture.gd")


func before_each() -> void:
	Fixture.start_game()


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
