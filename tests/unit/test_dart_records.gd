extends GutTest
## Bestmarken der Dartscheibe und der Pfeil in der Hand (Farbe als Zahl fürs Netz).


func test_nur_bessere_marken_zaehlen() -> void:
	var r := DartRecords.new()
	assert_true(r.submit_turn(60, "Ana"))
	assert_false(r.submit_turn(60, "Ben"), "gleich gut ist kein Rekord")
	assert_true(r.submit_turn(140, "Ben"))
	assert_false(r.submit_turn(181, "Mogel"), "mehr als 180 gibt es nicht")
	assert_true(r.submit_finish(21, "Ana"))
	assert_false(r.submit_finish(24, "Ben"), "weniger Pfeile sind besser")
	assert_true(r.submit_finish(9, "Ein sehr langer Name, der nicht passt"))
	assert_eq([r.turn, r.turn_by, r.darts, r.darts_by.length()], [140, "Ben", 9, DartRecords.NAME_LENGTH])


func test_hin_und_zurueck_und_unsinn() -> void:
	var r := DartRecords.new()
	r.submit_turn(100, "Ana")
	r.submit_finish(12, "Ben")
	var back := DartRecords.new()
	back.apply_dict(r.to_dict())
	assert_eq(back.to_dict(), r.to_dict())
	for bad: Variant in [null, 7, {"turn": "x", "darts": []}, {"turn": -5, "darts": -1, "turn_by": "Ana"}]:
		back.apply_dict(bad)
		assert_eq(back.to_dict(), DartRecords.new().to_dict(), str(bad))


func test_pfeil_traegt_die_farbe_durchs_netz() -> void:
	var it := DartItem.item(Color("8fd8d2"))
	var state := WorldSync.held_state(it)
	assert_eq(state[0], DartItem.ID)
	var there := WorldSync.held_item(state)
	assert_eq(there.data.color.to_html(false), "8fd8d2")
	assert_eq(there, it, "gleiche Farbe, gleiches Exemplar")
	assert_ne(DartItem.item(Color.RED).uid, it.uid)
	assert_eq(DartItem.of_code(-1).data.color, Color.WHITE, "fremde Zahl bleibt eine Farbe")
	for i in 60:
		DartItem.of_code(i * 977)
	assert_lte(DartItem._items.size(), 17, "viele Zahlen füllen den Speicher nicht")
