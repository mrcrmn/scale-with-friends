extends GutTest
## Baut jeden Telefon-Bildschirm mit echten Spieldaten auf und prüft die Sperren beim Zücken.

const Fixture := preload("res://tests/unit/ui/ui_fixture.gd")


func before_each() -> void:
	Fixture.start_game()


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


## Große Karte: Darunter steht nichts mehr, das rollen könnte. Zurück führt erst zur Liste, dann nach Hause.
func test_karte_gross_und_klein() -> void:
	InputDevice.shared().pad = false
	var p := _phone()
	p.open(&"map")
	assert_false(p.map_big, "mit der Maus wie bisher")
	p._size_map(true)
	await wait_process_frames(3)
	var bar := p._scroll.get_v_scroll_bar()
	assert_lte(bar.max_value, bar.page + 1.0, "die Seite rollt nicht")
	var view: MapView = p.find_children("*", "MapView", true, false)[0]
	assert_eq(view.size.y, Phone.MAP_BIG.y)
	p.back()
	assert_eq([p.screen, p.map_big], [&"map", false])
	p.back()
	assert_eq(p.screen, &"home")
	InputDevice.shared().pad = true
	p.open(&"map")
	assert_true(p.map_big, "mit dem Pad gleich groß")
	p._find_me()
	assert_true(p.map_big)
	InputDevice.shared().pad = false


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
