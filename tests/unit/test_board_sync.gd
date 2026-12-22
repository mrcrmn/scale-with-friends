extends GutTest
## Whiteboards im Spielstand: Bild und Ablagen kommen gleich zurück, alte und kaputte Stände schaden
## nicht, und ein Stift, der wieder auf der Ablage liegt, taucht nicht ein zweites Mal auf.

var sync: BoardSync


func before_each() -> void:
	sync = autofree(BoardSync.new(null))
	for key: StringName in [&"garage", &"hall"]:
		var b := Whiteboard.new(key, key == &"hall", sync.boards.size())
		b.boards = sync
		add_child_autofree(b)
		sync.boards.append(b)
		sync._stamp.append(0)
		sync._tidy_at.append(BoardSync.TIDY_FROM)
	sync.start_pictures()


func _sums() -> Array:
	return sync.boards.map(func(b: Whiteboard) -> int: return b.feed.log.checksum())


func test_bild_und_ablage_ueberstehen_den_spielstand() -> void:
	var before := _sums()
	assert_ne(before[0], before[1], "jedes Board hat sein eigenes Startbild")
	sync.boards[0].tray.give(2, 77)
	var d := SaveGame.decode(SaveGame.encode({"version": 1, "world": {"boards": sync.state()}}))
	sync.boards[0].tray.take_back(77)
	sync.boards[0].feed.log.clear()
	sync.boards[1].feed.log.clear()
	sync.apply_state((d.world as Dictionary).boards)
	assert_eq(_sums(), before)
	assert_eq(sync.boards[0].tray.slot_of(77), 2)


func test_alter_oder_kaputter_stand_laesst_das_startbild_stehen() -> void:
	var before := _sums()
	for d: Variant in [null, 5, {}, {"list": 3}, {"list": [null, "x", {"key": "keller"}]}]:
		sync.apply_state(d)
		assert_eq(_sums(), before, str(d))


func test_stift_gibt_es_nur_einmal() -> void:
	sync.boards[1].tray.give(1, 12)
	var pen := {"id": "stift_blau", "uid": 12}
	var stale := {"id": "stift_rot", "uid": 13}
	var other := {"id": "cuttermesser", "uid": 14}
	assert_true(sync.is_real(pen))
	assert_false(sync.is_real(stale), "liegt längst wieder auf der Ablage")
	assert_true(sync.is_real(other))
	assert_true(sync.is_real({}))
	var inv := sync.clean_inventory({"hotbar": [pen, stale, {}, other], "backpack": [stale, other], "selected": 1})
	assert_eq(inv.hotbar, [pen, {}, {}, other], "Plätze der Hotbar verrutschen nicht")
	assert_eq(inv.backpack, [other])
	assert_eq(inv.selected, 1)
	assert_eq(sync.clean_inventory({}), {})
