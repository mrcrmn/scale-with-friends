extends GutTest
## Fallblatt-Anzeige: Die Klappen drehen sich vorwärts zum neuen Text und kommen immer an.


func _settle(f: FlapText) -> float:
	var t := 0.0
	while f.busy() and t < 5.0:
		f.step(1.0 / 60.0)
		t += 1.0 / 60.0
	return t


func test_fester_platz_fuer_jedes_zeichen() -> void:
	var f := FlapText.new(6)
	assert_eq(f.text(), "      ")
	f.set_text("ABC", true)
	assert_eq(f.text(), "ABC   ")
	f.set_text("ABCDEFGHI", true)
	assert_eq(f.text(), "ABCDEF")
	assert_false(f.busy())


func test_blaettert_zum_neuen_text() -> void:
	var f := FlapText.new(20)
	f.set_text("LAST   MARCO   34.3M")
	assert_true(f.busy())
	assert_lt(_settle(f), 1.0)
	assert_eq(f.text(), "LAST   MARCO   34.3M")
	f.set_text("LAST   ZOE      9.9M")
	assert_lt(_settle(f), 1.0)
	assert_eq(f.text(), "LAST   ZOE      9.9M")
	assert_false(f.step(1.0))


## Namen dürfen Zeichen haben, die auf keinem Blatt stehen.
func test_fremde_zeichen_haengen_nicht() -> void:
	var f := FlapText.new(8)
	f.set_text("JÖRG_鱼")
	assert_lt(_settle(f), 1.0)
	assert_eq(f.text(), "JÖRG_鱼  ")
	f.set_text("ANNA")
	assert_lt(_settle(f), 2.5)
	assert_eq(f.text(), "ANNA    ")
