extends GutTest
## Kraft aus dem Weg der Schultertaste: mehr Druck, mehr Kraft, schlagartig loslassen löst aus.

var pull: TriggerPull


func before_each() -> void:
	pull = TriggerPull.new()
	pull.step(0.0, 1.0 / 60.0)


## Taste in dieser Zeit von a nach b bewegen; Kraft beim Auslösen oder −1
func _move(a: float, b: float, seconds: float, fps := 60.0) -> float:
	var n := maxi(roundi(seconds * fps), 1)
	for i in n:
		var shot := pull.step(lerpf(a, b, (i + 1.0) / n), 1.0 / fps)
		if shot >= 0.0:
			return shot
	return -1.0


func test_mehr_druck_mehr_kraft() -> void:
	var last := 0.0
	for way: float in [0.3, 0.5, 0.7, 0.95]:
		assert_eq(_move(way - 0.2, way, 0.3), -1.0)
		assert_gt(pull.power, last)
		last = pull.power
	assert_almost_eq(last, 1.0, 0.001, "am Anschlag volle Kraft")


func test_schlagartig_loslassen_stoesst_mit_der_gehaltenen_kraft() -> void:
	for fps: float in [30.0, 60.0, 120.0]:
		for way: float in [0.2, 0.5, 1.0]:
			for seconds: float in [0.01, 0.06, 0.12]:
				if way / seconds < TriggerPull.SNAP:
					continue   # so gemächlich ist es kein Loslassen, siehe unten
				before_each()
				_move(0.0, way, 0.4, fps)
				_move(way, way, 0.5, fps)
				assert_almost_eq(_move(way, 0.0, seconds, fps), TriggerPull.strength(way), 0.08, "Weg %.1f in %.2f s bei %d Bildern" % [way, seconds, fps])


func test_langsam_nachgeben_senkt_nur_die_kraft() -> void:
	_move(0.0, 0.9, 0.4)
	assert_eq(_move(0.9, 0.4, 0.5), -1.0)
	assert_almost_eq(pull.power, TriggerPull.strength(0.4), 0.001)
	assert_eq(_move(0.4, 0.0, 0.5), -1.0, "ganz losgelassen ohne Stoß")
	assert_eq(pull.power, 0.0)


func test_zittern_loest_nicht_aus() -> void:
	_move(0.0, 0.6, 0.3)
	for i in 200:
		assert_eq(pull.step(0.6 + 0.04 * sin(i * 2.1), 1.0 / 60.0), -1.0)


func test_nach_stoss_und_abbruch_erst_loslassen() -> void:
	_move(0.0, 0.8, 0.3)
	pull.cancel()
	assert_eq(_move(0.8, 0.0, 0.03), -1.0, "abgebrochen: Loslassen stößt nicht")
	assert_eq(_move(0.0, 0.8, 0.3), -1.0)
	assert_gt(_move(0.8, 0.0, 0.03), 0.5, "danach wieder")
