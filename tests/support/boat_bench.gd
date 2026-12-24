class_name BoatBench
extends RefCounted
## Prüfstand für Boote ohne Physikraum: rechnet HullModel und BoatDrive mit einem einfachen starren Körper im
## Takt des Spiels und fährt feste Manöver ab. Benutzt von test_boat_handling.gd und tools/boat_bench.gd.
## Längen in m, Zeiten in s, Tempo in km/h, Winkel in Grad.

const TICK := 1.0 / 120.0
const G := 9.81

var tune: BoatTuning
var hull: HullModel
var drive: BoatDrive
var load := BoatLoad.new()
var xf := Transform3D()
var vel := Vector3.ZERO
var spin := Vector3.ZERO
var stream := Vector2.ZERO
var wind := Vector2.ZERO
var gas := 0.0
var helm := 0.0
var hand := false                ## ruhige Hand am Ruder wie beim Spieler
var legs := 1.0
var t := 0.0
var max_impact := 0.0
var _inertia := Vector3.ONE


func _init(tuning: BoatTuning, people := 1, cargo: Array = [], sea := 0.0) -> void:
	tune = tuning
	hull = HullModel.new(tune)
	drive = BoatDrive.new(tune)
	drive.running = true
	legs = mini(people, maxi(tune.pedals, 1))
	load.weigh(tune, range(people), cargo)
	_inertia = hull.inertia(load.mass)
	Waves.hs = sea
	Waves.time = 0.0
	xf.origin = Vector3(540, 0.05, 420)


func step() -> void:
	Waves.advance(TICK)
	var com := xf * load.com
	hull.step(xf, com, vel, spin, load.mass, stream, wind)
	var prop := xf * tune.prop
	var v := vel + spin.cross(prop - com) - Vector3(stream.x, 0, stream.y)
	drive.step(TICK, gas, drive.steady(TICK, helm, spin.y, kmh() / 3.6) if hand else helm, v.dot(-xf.basis.z), v.dot(xf.basis.x), Waves.height(prop.x, prop.z) - prop.y, legs)
	var f := hull.force + xf.basis * drive.force + Vector3(0, -G * load.mass, 0)
	var m := hull.torque + (xf * drive.at - com).cross(xf.basis * drive.force)
	vel += f / load.mass * TICK
	var local := xf.basis.inverse() * m
	spin += xf.basis * (local / _inertia) * TICK
	com += vel * TICK
	if spin.length() > 0.00001:
		xf.basis = (Basis(spin.normalized(), spin.length() * TICK) * xf.basis).orthonormalized()
	xf.origin = com - xf.basis * load.com
	max_impact = maxf(max_impact, hull.impact)
	t += TICK


func run(seconds: float, each := Callable()) -> void:
	for i in int(seconds / TICK):
		step()
		if each.is_valid():
			each.call()


func kmh() -> float:
	return vel.dot(-xf.basis.z) * 3.6


func trim() -> float:                ## Bug hoch positiv
	return rad_to_deg(asin(clampf(-xf.basis.z.y, -1, 1)))


func heel() -> float:                ## nach rechts geneigt positiv, 180 = kieloben
	if xf.basis.y.y < 0.0:
		return 180.0
	return rad_to_deg(asin(clampf(-xf.basis.x.y, -1, 1)))


## Aus dem Stand beruhigen, dann Vollgas: Zeiten bis 15, 25, 40 km/h, Spitze, Buckel, höchster Bug.
func sprint(seconds := 40.0) -> Dictionary:
	gas = 0.0
	run(6.0)
	var out := {"draft": hull.draft, "ride": xf.origin.y, "rest_trim": trim(), "rest_heel": heel(), "t15": INF, "t25": INF, "t40": INF, "max_trim": -90.0, "plane": INF}
	var t0 := t
	gas = 1.0
	run(seconds, func() -> void:
		var k := kmh()
		for mark: Array in [["t15", 15.0], ["t25", 25.0], ["t40", 40.0]]:
			if k >= mark[1] and out[mark[0]] == INF:
				out[mark[0]] = t - t0
		out.max_trim = maxf(out.max_trim, trim())
		if hull.lifted > 0.5 and out.plane == INF:
			out.plane = k)
	out.top = kmh()
	out.run_trim = trim()
	out.lifted = hull.lifted
	return out


## Ausrollen aus voller Fahrt: Weg und Zeit bis 3 km/h.
func coast(limit := 60.0) -> Dictionary:
	gas = 0.0
	var from := xf.origin
	var t0 := t
	while kmh() > 3.0 and t - t0 < limit:
		step()
	return {"way": from.distance_to(xf.origin), "time": t - t0}


## Volles Ruder: Durchmesser des Kreises, Krängung (positiv = nach innen), Drehrate, Tempo im Kreis.
func circle(power := 1.0, seconds := 30.0) -> Dictionary:
	gas = power
	helm = 1.0
	run(seconds * 0.5)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var turned := [0.0]
	var lean := [0.0, 0]
	var slip := [0.0]
	var box := [lo, hi]
	var before := [atan2(-xf.basis.z.x, -xf.basis.z.z)]
	run(seconds * 0.5, func() -> void:
		var p := Vector2(xf.origin.x, xf.origin.z)
		box[0] = (box[0] as Vector2).min(p)
		box[1] = (box[1] as Vector2).max(p)
		var h := atan2(-xf.basis.z.x, -xf.basis.z.z)
		turned[0] += wrapf(h - before[0], -PI, PI)
		before[0] = h
		lean[0] -= heel()
		slip[0] += rad_to_deg(atan2(hull.drift, maxf(hull.forward, 0.1)))
		lean[1] += 1)
	var size: Vector2 = box[1] - box[0]
	var out := {"width": maxf(size.x, size.y), "heel": lean[0] / lean[1], "slip": slip[0] / lean[1],
		"rate": rad_to_deg(turned[0]) / (seconds * 0.5), "kmh": Vector2(vel.x, vel.z).length() * 3.6}
	helm = 0.0
	return out


## Anstoßen und auspendeln lassen: Eigenfrequenz (Hz) und Abklingen (Verhältnis zweier Ausschläge).
func sway(axis: int, push := 0.5) -> Dictionary:
	gas = 0.0
	run(8.0)
	var rest := heel() if axis == 2 else trim()
	spin += xf.basis * (Vector3(push, 0, 0) if axis == 0 else Vector3(0, 0, push))
	var peaks: Array[float] = []
	var crossings: Array[float] = []
	var last := [0.0, 0.0]
	run(8.0, func() -> void:
		var a := (heel() if axis == 2 else trim()) - rest
		if last[0] != 0.0 and signf(a) != signf(last[0]):
			crossings.append(t)
			peaks.append(last[1])
			last[1] = 0.0
		last[1] = maxf(last[1], absf(a))
		last[0] = a)
	var hz := 0.0
	if crossings.size() >= 3:
		hz = 1.0 / (crossings[2] - crossings[0])
	return {"hz": hz, "first": peaks[0] if peaks else 0.0, "decay": peaks[1] / peaks[0] if peaks.size() > 1 else 0.0}
