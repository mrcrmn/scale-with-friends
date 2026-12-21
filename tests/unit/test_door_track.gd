extends GutTest
## Tests für die Bahn des Sektionaltors.

const SECTION := 0.47


func test_closed_leaf_stands_upright_behind_the_wall() -> void:
	var t := DoorTrack.new(2.3)
	for i in 4:
		var xf := t.pose(i * SECTION, SECTION)
		assert_almost_eq(xf.origin, Vector3(0, i * SECTION, DoorTrack.DEPTH), Vector3.ONE * 0.0001)
		assert_almost_eq(xf.basis.y, Vector3.UP, Vector3.ONE * 0.0001)
		assert_almost_eq(xf.basis.z, Vector3.BACK, Vector3.ONE * 0.0001)


func test_open_door_clears_the_opening() -> void:
	for h: float in [2.3, 4.0]:
		var t := DoorTrack.new(h)
		var s := 0.0
		while s < h * 1.1:
			assert_gte(t.point(t.travel() + s).y, h, "Tor ragt offen in die Öffnung")
			s += 0.1


func test_top_sections_lie_flat_under_the_ceiling() -> void:
	var t := DoorTrack.new(2.3)
	var xf := t.pose(t.travel() + 3.0 * SECTION, SECTION)
	assert_almost_eq(xf.basis.y, Vector3.FORWARD, Vector3.ONE * 0.001, "Oberkante zeigt nach innen")
	assert_almost_eq(xf.basis.z, Vector3.UP, Vector3.ONE * 0.001, "Außenseite zeigt nach oben")
	assert_lt(xf.origin.y, 2.66, "bleibt unter den Deckenbalken")


func test_path_has_no_jumps() -> void:
	var t := DoorTrack.new(4.0)
	var last := t.point(0.0)
	var s := 0.02
	while s < 8.0:
		var p := t.point(s)
		assert_almost_eq(last.distance_to(p), 0.02, 0.0005)
		last = p
		s += 0.02
