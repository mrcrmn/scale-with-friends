extends GutTest
## Licht nach Sonnenstand.


func test_nacht_beginnt_nach_sonnenuntergang() -> void:
	assert_eq(DayNight.night_amount(0.5), 0.0)
	assert_eq(DayNight.night_amount(0.0), 0.0, "Sonne am Horizont ist noch Abend")
	assert_between(DayNight.night_amount(-0.07), 0.3, 0.7)
	assert_eq(DayNight.night_amount(-0.2), 1.0)


func test_mittag_wird_abgeblendet() -> void:
	assert_eq(DayNight.noon_amount(0.3), 0.0, "Morgen und Abend bleiben, wie sie sind")
	assert_eq(DayNight.noon_amount(0.9), 1.0)
	assert_lt(DayNight.EXPOSURE_NOON, DayNight.EXPOSURE)
