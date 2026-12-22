extends GutTest
## Kameras im Van: Ausschläge bleiben klein, und ohne Kamerabewegung sitzt der Blick fest.

const EYE := 0.8

var bench: DriveBench
var cam: VanCam


func before_each() -> void:
	Van.ensure_input_actions()
	bench = DriveBench.new()
	add_child_autofree(bench)
	bench.ground()
	await bench.fresh()
	cam = VanCam.new()
	cam.attach(bench.van)


func after_each() -> void:
	cam.detach()
	VanCam._calm = -1


## Fährt, bremst voll in der Kurve und gibt die größte Abweichung vom starren Blick zurück: [m, rad]
func _worst() -> Array:
	var out := [0.0, 0.0]
	bench.surface = Van.Surface.GRASS
	await bench.roll_at(50.0)
	await bench.run(1.2, func(_t: float) -> Dictionary: return {"brake": 1.0, "steer": 1.0}, func(_t: float) -> bool:
		var sx := bench.van.seat_transform(0)
		var still := Transform3D(sx.basis, sx * Vector3(0, EYE, 0.08))
		var now := cam.cockpit(1.0 / 120.0, sx, EYE, 0.0, 0.0)
		out[0] = maxf(out[0], still.origin.distance_to(now.origin))
		out[1] = maxf(out[1], still.basis.get_rotation_quaternion().angle_to(now.basis.get_rotation_quaternion()))
		return false)
	return out


func test_kopf_bewegt_sich_spuerbar_aber_wenig() -> void:
	VanCam._calm = 0
	var r := await _worst()
	assert_between(r[0], 0.01, 0.13, "Meter")
	assert_between(rad_to_deg(r[1]), 1.0, 14.0, "Grad")


func test_ohne_kamerabewegung_sitzt_der_blick_fest() -> void:
	VanCam._calm = 1
	var r := await _worst()
	assert_lt(r[0], 0.001, "Meter")
	assert_lt(rad_to_deg(r[1]), 0.1, "Grad")


func test_aussenkamera_bleibt_hinter_dem_van() -> void:
	VanCam._calm = 0
	await bench.roll_at(60.0)
	var far := [0.0, 99.0]
	await bench.run(2.0, func(_t: float) -> Dictionary: return {"throttle": 0.5, "steer": 1.0}, func(_t: float) -> bool:
		var xf := cam.outside(1.0 / 120.0, bench.van.seat_transform(0), Van.SEATS[0].x, 0.0, 0.0)
		var d := xf.origin.distance_to(bench.van.global_position)
		far[0] = maxf(far[0], d)
		far[1] = minf(far[1], d)
		return false)
	assert_between(far[1], 5.0, 9.0, "nächster Abstand")
	assert_between(far[0], 6.0, 10.5, "weitester Abstand")
