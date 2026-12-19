extends GutTest
## Zusammenfassung der Frame-Zeiten für --perf.


func test_leer() -> void:
	assert_eq(int(FrameStats.new().summary().frames), 0)


func test_mittel_perzentil_und_ruckler() -> void:
	var f := FrameStats.new()
	for i in 99:
		f.add(16.0)
	f.add(50.0)
	var s := f.summary()
	assert_eq(int(s.frames), 100)
	assert_almost_eq(float(s.avg_ms), 16.34, 0.01)
	assert_almost_eq(float(s.max_ms), 50.0, 0.001)
	assert_eq(int(s.hitches), 1)
	assert_almost_eq(float(s.p99_ms), 50.0, 0.001)
	assert_string_contains(f.text(), "1 Ruckler")
