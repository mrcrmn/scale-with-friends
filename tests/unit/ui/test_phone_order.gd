extends GutTest
## Telefon: Buchungen und Lieferungen stehen mit der neuesten zuerst.

const Fixture := preload("res://tests/unit/ui/ui_fixture.gd")


func before_each() -> void:
	Fixture.start_game()


func after_each() -> void:
	Game.stop()


func _labels(p: Phone) -> Array:
	return p._body.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)


func test_neueste_buchung_zuerst() -> void:
	for i in 12:
		Game.sim.ledger.book(-10.0 - i, &"einkauf", "Posten %d" % i, 3000.0 + i)
	Game._snap_dirty = true
	var p := Phone.new()
	add_child_autofree(p)
	p.open(&"bank")
	var texts := _labels(p)
	assert_has(texts, "Posten 11")
	assert_does_not_have(texts, "Posten 0", "ältere rutschen heraus")
	assert_lt(texts.find("Posten 11"), texts.find("Posten 10"))
