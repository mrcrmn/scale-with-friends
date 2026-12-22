class_name TowBench
extends DriveBench
## Prüfstand mit Anhänger: dieselben Eingaben wie an der Tastatur, dazu Messwerte für Knick, Schlingern,
## Abstand am Haken und Räder in der Luft. Benutzt von tests/unit/test_trailer.gd und tools/drive_bench.gd.

var trailer: Trailer


func hitched(at := Vector3(0, 0.05, 0), yaw := 0.0, loaded := false) -> void:
	if trailer:
		trailer.unhitch()
		trailer.queue_free()
		trailer = null
	await fresh(at, yaw, loaded)
	trailer = Trailer.new()
	trailer.surface_provider = van.surface_provider
	add_child(trailer)
	trailer.hitch(van, true)
	await hold(0.8)


func tow_at(kmh: float) -> void:
	trailer.linear_velocity = -van.global_basis.z * (kmh / 3.6)
	await roll_at(kmh)


## Knick in Grad
func fold() -> float:
	return rad_to_deg(trailer.fold_to(van))


func _measure(out: Dictionary) -> void:
	out.fold = maxf(out.get("fold", 0.0), absf(fold()))
	out.up = minf(out.get("up", 1.0), minf(upright(), trailer.global_basis.y.y))
	out.gap = maxf(out.get("gap", 0.0), trailer.gap(van))
	out.lift = maxi(out.get("lift", 0), 4 - trailer.wheels_down())
	out.beta = maxf(out.get("beta", 0.0), absf(beta()))


func pull_away(loaded := false, seconds := 14.0) -> Dictionary:
	await hitched(Vector3(0, 0.05, 1400), 0.0, loaded)
	var out := {"t50": INF, "vmax": 0.0}
	await run(seconds, func(_t: float) -> Dictionary: return {"throttle": 1.0}, func(t: float) -> bool:
		if van.km_h() >= 50.0 and out.t50 == INF:
			out.t50 = t
		out.vmax = maxf(out.vmax, van.km_h())
		_measure(out)
		return false)
	return out


func tow_stop(kmh: float) -> Dictionary:
	await hitched(Vector3(0, 0.05, 1000))
	await tow_at(kmh)
	var from := van.global_position
	var out := {}
	await run(14.0, func(_t: float) -> Dictionary: return {"brake": 1.0}, func(_t: float) -> bool:
		_measure(out)
		return flat_speed() < 0.4)
	out.dist = from.distance_to(van.global_position)
	return out


## Bei Tempo kurz am Lenkrad gerissen: Wie weit pendelt er, und ist nach settle Sekunden Ruhe?
func sway(kmh: float, settle := 4.0) -> Dictionary:
	await hitched(Vector3(0, 0.05, 1300))
	await tow_at(kmh)
	var out := {"rest": 0.0}
	await run(settle, func(t: float) -> Dictionary:
		return {"throttle": cruise(kmh), "steer": 1.0 if t < 0.35 else (-1.0 if t < 0.7 else 0.0)}
	, func(t: float) -> bool:
		_measure(out)
		if t > settle - 0.8:
			out.rest = maxf(out.rest, absf(fold()))
		return false)
	out.speed = flat_speed() * 3.6
	return out


func tow_lock(kmh: float, seconds := 4.0) -> Dictionary:
	await hitched()
	await tow_at(kmh)
	var out := {}
	await run(seconds, func(_t: float) -> Dictionary: return {"throttle": cruise(kmh), "steer": 1.0}, func(_t: float) -> bool:
		_measure(out)
		return false)
	out.radius = flat_speed() / maxf(deg_to_rad(absf(yaw_rate())), 0.001)
	return out


## Rückwärts geradeaus, ohne zu lenken: Wie weit kommt man, ehe er einknickt?
func back_straight(seconds := 8.0) -> Dictionary:
	await hitched()
	var from := van.global_position
	var out := {"pace": 0.0}
	await run(seconds, func(_t: float) -> Dictionary: return {"brake": 0.6}, func(_t: float) -> bool:
		_measure(out)
		out.pace = maxf(out.pace, flat_speed())
		return false)
	out.way = from.distance_to(van.global_position)
	return out


## Rückwärts um die Ecke wie ein Mensch: erst gegenlenken, dann dem Anhänger folgen, bis er 90° gedreht ist.
func back_corner(degrees := 90.0) -> Dictionary:
	await hitched()
	var out := {"time": INF}
	var yaw0 := trailer.global_rotation.y
	await run(40.0, func(_t: float) -> Dictionary:
		var turned := rad_to_deg(angle_difference(yaw0, trailer.global_rotation.y))
		var want := clampf((degrees - turned) * 0.9, -28.0, 28.0)
		var f := rad_to_deg(Trailer._yaw_of(trailer.bearing()))
		var err := want - f
		return {"brake": 0.45, "steer": clampf(-err * 0.09, -1.0, 1.0)}
	, func(t: float) -> bool:
		_measure(out)
		var turned := rad_to_deg(angle_difference(yaw0, trailer.global_rotation.y))
		if absf(turned - degrees) < 6.0 and absf(fold()) < 12.0:
			out.time = t
			return true
		return false)
	out.turned = rad_to_deg(angle_difference(yaw0, trailer.global_rotation.y))
	return out


## Rückwärts mit vollem Einschlag bis zum Anschlag: klappt ein, ohne dass etwas durcheinanderfliegt.
func jackknife(seconds := 9.0) -> Dictionary:
	await hitched()
	var out := {"spin": 0.0}
	await run(seconds, func(_t: float) -> Dictionary: return {"brake": 1.0, "steer": 1.0}, func(_t: float) -> bool:
		_measure(out)
		out.spin = maxf(out.spin, trailer.angular_velocity.length())
		return false)
	return out


func tow_hill(grade: float, seconds := 8.0) -> Dictionary:
	clear()
	ribbon(600.0, func(s: float) -> float: return s * grade)
	await fresh(Vector3(0, 40.0 * grade + 0.1, -40))
	van.global_transform = Transform3D(Basis(Vector3.RIGHT, atan(grade)), Vector3(0, 40.0 * grade + 0.05, -40))
	trailer = Trailer.new()
	add_child(trailer)
	trailer.hitch(van, true)
	await hold(1.0)
	var z0 := van.global_position.z
	var out := {}
	await run(3.0, func(_t: float) -> Dictionary: return {"throttle": 0.0})
	out.idle_roll = absf(van.global_position.z - z0)
	z0 = van.global_position.z
	await run(seconds, func(_t: float) -> Dictionary: return {"throttle": 1.0}, func(_t: float) -> bool:
		_measure(out)
		return false)
	out.way = z0 - van.global_position.z
	out.kmh = van.km_h()
	trailer.unhitch()
	trailer.queue_free()
	trailer = null
	clear()
	ground()
	return out


func tow_crest(kmh: float) -> Dictionary:
	clear()
	ribbon(500.0, func(s: float) -> float:
		return 0.0 if s < 60.0 or s > 84.0 else 0.55 * (1.0 - cos((s - 60.0) / 24.0 * TAU)))
	await hitched(Vector3(0, 0.05, -20))
	await tow_at(kmh)
	var out := {}
	await run(5.0, func(_t: float) -> Dictionary: return {"throttle": cruise(kmh)}, func(_t: float) -> bool:
		_measure(out)
		return false)
	out.wide = absf(van.global_position.x)
	clear()
	ground()
	return out


## Steht er mit gezogener Handbremse ganz still? Größte Bewegung in mm über seconds
func still(seconds := 6.0) -> Dictionary:
	await hitched()
	van.auto_input = {}
	await hold(1.0)
	var p := trailer.global_position
	var q := trailer.global_basis.get_rotation_quaternion()
	var out := {"mm": 0.0, "deg": 0.0}
	await run(seconds, func(_t: float) -> Dictionary: return {"throttle": 0.0}, func(_t: float) -> bool:
		out.mm = maxf(out.mm, trailer.global_position.distance_to(p) * 1000.0)
		out.deg = maxf(out.deg, rad_to_deg(q.angle_to(trailer.global_basis.get_rotation_quaternion())))
		return false)
	return out
