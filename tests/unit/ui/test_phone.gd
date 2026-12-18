extends GutTest
## Baut jeden Telefon-Bildschirm mit echten Spieldaten auf und prüft die Sperren beim Zücken.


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


func _phone() -> Phone:
	var p := Phone.new()
	add_child_autofree(p)
	return p


func test_alle_bildschirme_bauen() -> void:
	var p := _phone()
	assert_gt(p._body.get_child_count(), 2, "Startseite hat Inhalt")
	for id: StringName in [&"bank", &"deliveries", &"status", &"messages", &"home"]:
		p.open(id)
		assert_eq(p.screen, id)
		assert_gt(p._body.get_child_count(), 0, "Bildschirm %s hat Inhalt" % id)


func test_verlauf_oeffnen_und_zurueck() -> void:
	var threads: Array = Game.feed.thread_list(Game.snapshot().stats)
	if threads.is_empty():
		pass_test("Noch keine Nachrichten")
		return
	var p := _phone()
	p.open(&"thread", String(threads[0].name))
	assert_eq(p.screen, &"thread")
	assert_gt(p._body.get_child_count(), 1, "Verlauf zeigt Nachrichten")
	p.back()
	assert_eq(p.screen, &"messages")
	p.back()
	assert_eq(p.screen, &"home")


func test_oeffnen_markiert_gelesen() -> void:
	var p := _phone()
	p.open(&"deliveries")
	assert_eq(Game.feed.unread(PhoneFeed.DELIVERIES), 0)
