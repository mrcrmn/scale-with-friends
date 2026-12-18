extends GutTest
## Tests für die Zahlen- und Zeitformate der Apps.


func test_geld() -> void:
	assert_eq(Fmt.money(12345.4), "€12,345")
	assert_eq(Fmt.money(-80.0), "-€80")
	assert_eq(Fmt.money_signed(250.0), "+€250")
	assert_eq(Fmt.price(9.99), "€9.99")


func test_kompakt() -> void:
	assert_eq(Fmt.compact(950.0), "950")
	assert_eq(Fmt.compact(12300.0), "12.3k")
	assert_eq(Fmt.compact(2500000.0), "2.5M")


func test_dauer() -> void:
	assert_eq(Fmt.duration(0.5), "30 min")
	assert_eq(Fmt.duration(INF), "—")
	assert_string_contains(Fmt.duration(30.0), "d")


func test_uhrzeit() -> void:
	assert_eq(Fmt.clock(14.0 + 5.0 / 60.0), "14:05")
