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


## Der Rollbereich der App-Leiste schneidet ab: Auch der gewachsene Knopf muss hineinpassen.
func test_app_knoepfe_wachsen_ohne_abgeschnitten_zu_werden() -> void:
	var os := _os()
	await wait_process_frames(2)
	for id: StringName in os._app_buttons:
		var b: Button = os._app_buttons[id][0]
		var clip: Node = b.get_parent()
		while not clip is ScrollContainer:
			clip = clip.get_parent()
		var grown := b.size * (GaragOS.DOCK_HOVER - 1.0) / 2.0
		var r := Rect2(b.global_position, b.size).grow_individual(grown.x, grown.y, grown.x, grown.y)
		assert_true((clip as ScrollContainer).get_global_rect().encloses(r), "%s ragt aus der Leiste" % id)


## Klamme Kasse im echten Laptop: Der Rahmen führt über das Dock und die Nachricht zum Unterschreiben.
func test_ueberbrueckung_leuchtet_bis_zur_unterschrift() -> void:
	var os := _os()
	var e: Dictionary = Game.sim.funding.watch_cash(0.0, Funding.BRIDGE_AFTER_H)
	Game.feed.push_events([e])
	Game._snap_dirty = true
	os.open(&"shop")
	assert_eq(os._spot.targets, [os._marks[&"dock:messages"]] as Array[Control])
	os.state["msg_sel"] = "Jemand anderes"
	os.open(&"messages")
	assert_eq(os._spot.targets, [os._marks[&"thread:Auntie Equity"]] as Array[Control], "erst die Nachricht öffnen")
	os.set_state("msg_sel", "Auntie Equity")
	assert_eq(os._spot.targets, [os._marks[&"sign"]] as Array[Control])
	assert_true(os.run(AppCommands.accept_offer()))
	Game._snap_dirty = true
	os._refresh(true)
	assert_does_not_have(os._spot.targets, os._marks[&"dock:messages"], "danach geht es normal weiter")
	assert_false(os.has_mark(&"sign"))
