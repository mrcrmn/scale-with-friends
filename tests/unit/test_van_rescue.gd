extends GutTest
## Van befreien: Festhängen erkennen, Platz auf der Straße finden, R antippen oder halten.

const DT := 0.05

var net: RoadNetwork


func before_all() -> void:
	net = ValleyLayout.new().roads


func _run(r: VanRescue, seconds: float, pace: float, up: float, wheels: int, gas := 0.0, brake := 0.0) -> bool:
	for i in roundi(seconds / DT):
		r.step(DT, pace, up, wheels, gas, brake)
	return r.stuck


func test_parked_or_driving_is_not_stuck() -> void:
	var r := VanRescue.new()
	assert_false(_run(r, 10.0, 0.0, 1.0, 4), "geparkt")
	assert_false(_run(r, 10.0, 12.0, 1.0, 2, 1.0), "Sprung in voller Fahrt")
	assert_false(_run(r, 10.0, 0.0, 1.0, 4, 1.0, 1.0), "Burnout auf der Bremse")


func test_hanging_tipped_or_spinning_is_stuck() -> void:
	assert_true(_run(VanRescue.new(), 3.0, 0.1, 0.95, 2), "hängt auf der Hecke")
	assert_true(_run(VanRescue.new(), 3.0, 0.0, 0.0, 0), "liegt auf der Seite")
	assert_true(_run(VanRescue.new(), 3.0, 0.2, 1.0, 4, 1.0), "Gas ohne Bewegung")
	assert_false(_run(VanRescue.new(), 1.0, 0.1, 0.95, 2), "erst nach einer Weile")


func test_hint_stays_until_he_moves() -> void:
	var r := VanRescue.new()
	_run(r, 3.0, 0.2, 1.0, 4, 1.0)
	assert_true(_run(r, 1.0, 0.0, 1.0, 4, 0.0), "Gas losgelassen, hängt noch")
	assert_false(_run(r, 0.2, 3.0, 1.0, 4), "fährt wieder")


func test_spot_is_on_the_right_lane_upright() -> void:
	var from := Transform3D(Basis(Vector3.FORWARD, 1.2) * Basis(Vector3.UP, PI * 0.5), Vector3(-5.0, 1.5, 8.0))
	var xf := VanRescue.spot(net, from, func(_x: Transform3D) -> bool: return true)
	var hit := net.nearest(xf.origin.x, xf.origin.z)
	assert_true(hit.road >= 0, "auf einer Straße")
	assert_lt(float(hit.dist), float(net.roads[hit.road].half), "innerhalb der Fahrbahn")
	assert_gt(xf.basis.y.y, 0.95, "aufrecht")
	assert_gt((-xf.basis.z).dot(-from.basis.z), 0.0, "schaut etwa wie vorher")
	assert_almost_eq(xf.origin.y, net.height_on(hit.road, hit.s) + VanRescue.LIFT, 0.05)
	assert_lt(xf.origin.distance_to(from.origin), 40.0, "in der Nähe")
	var right := xf.basis.x
	var mid := net.point_at(hit.road, hit.s)
	assert_gt(right.dot(xf.origin - Vector3(mid.x, xf.origin.y, mid.y)), 0.5, "rechte Spur")


func test_blocked_spot_moves_along_the_road() -> void:
	var from := Transform3D(Basis(), Vector3(-5.0, 0.5, 8.0))
	var first := VanRescue.spot(net, from, func(_x: Transform3D) -> bool: return true)
	var next := VanRescue.spot(net, from, func(x: Transform3D) -> bool: return x.origin.distance_to(first.origin) > 5.0)
	assert_between(first.origin.distance_to(next.origin), 5.0, 20.0)
	var none := VanRescue.spot(net, from, func(_x: Transform3D) -> bool: return false)
	assert_eq(none, first, "alles belegt: trotzdem auf die Straße")


func test_far_from_any_road_still_finds_one() -> void:
	var xf := VanRescue.spot(net, Transform3D(Basis(), Vector3(400.0, 60.0, -300.0)), func(_x: Transform3D) -> bool: return true)
	assert_true(net.nearest(xf.origin.x, xf.origin.z).road >= 0)


func test_tap_and_hold() -> void:
	var h := HoldPress.new(1.0)
	h.step(DT, true)
	h.step(DT, true)
	assert_eq(h.step(DT, false), HoldPress.TAP)
	var held := 0
	for i in 40:
		held += 1 if h.step(DT, true) == HoldPress.HELD else 0
	assert_eq(held, 1, "löst nur einmal aus")
	assert_eq(h.step(DT, false), HoldPress.NOTHING, "Loslassen nach dem Halten zählt nicht als Tippen")
	h.step(DT, true)
	h.cancel()
	assert_eq(h.step(DT, false), HoldPress.NOTHING, "abgebrochen")
