class_name DriveBench
extends Node3D
## Prüfstand für das Fahrverhalten: stellt einen Van auf eine Teststrecke, fährt feste Manöver ab
## und gibt Messwerte zurück (Längen in m, Zeiten in s, Winkel in Grad, Tempo in km/h).
## Benutzt von tests/unit/test_van_handling.gd und tools/drive_bench.gd (Tabelle auf der Konsole).
##
## Gefahren wird wie an der Tastatur: ganze Eingaben (0 oder 1), die der Van selbst glättet.

const G := 9.81
const TICK := 1.0 / 120.0
const DOWN := Vector3(0, -9.81, 0)
## Ladung „voll“: Kiste und Platz im Laderaum (lokal), zusammen 260 kg
const FULL_LOAD := [
	[&"kiste_monolith", Vector3(-0.45, 0.6, 0.72)], [&"kiste_monolith", Vector3(0.45, 0.6, 0.72)],
	[&"kiste_server", Vector3(-0.45, 0.6, 1.72)], [&"kiste_server", Vector3(0.45, 0.6, 1.72)],
	[&"kiste_server", Vector3(-0.45, 0.92, 1.72)], [&"kiste_server", Vector3(0.45, 0.92, 1.72)],
]

var van: Van
var crates: Array[Node3D] = []
var surface: Variant = 0            ## Belag für alle Räder (0 = Asphalt)
var trace: Callable                 ## func(t: float): je Physikschritt, z. B. für Bilder

var _track: Array[Node] = []
var _uid := 90000


## Zeitraffer für GUT: n-mal so viele Physikschritte je Sekunde bei gleicher Schrittweite.
static func hurry(n: int) -> void:
	Engine.physics_ticks_per_second = 120 * n
	Engine.time_scale = float(n)
	Engine.max_physics_steps_per_frame = 8 * n


## Boden: glatte Platte, dazu wahlweise ein Hindernis je Manöver.
func ground(size := Vector2(1600, 3000)) -> void:
	_solid(BoxShape3D.new(), Vector3(size.x, 2, size.y), Vector3(0, -1, 0))


func _solid(shape: BoxShape3D, size: Vector3, pos: Vector3, basis := Basis()) -> StaticBody3D:
	shape.size = size
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	add_child(body)
	body.global_transform = Transform3D(basis, pos)
	_track.append(body)
	return body


## Streifen quer zur Fahrt (entlang -Z), dessen Höhe eine Funktion der Strecke s ist.
func ribbon(length: float, height: Callable, width := 60.0) -> void:
	var faces := PackedVector3Array()
	var n := ceili(length / 0.5)
	for i in n:
		var a := length * i / n
		var b := length * (i + 1) / n
		var p := [Vector3(-width, height.call(a), -a), Vector3(width, height.call(a), -a),
			Vector3(width, height.call(b), -b), Vector3(-width, height.call(b), -b)]
		for k: int in [0, 2, 1, 0, 3, 2]:
			faces.append(p[k])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	add_child(body)
	_track.append(body)


## Neuer Van an diesem Ort, Klappen zu, Federn eingeschwungen. at.z negativ = weiter vorn.
func fresh(at := Vector3(0, 0.05, 0), yaw := 0.0, loaded := false) -> void:
	if van:
		van.queue_free()
	for c in crates:
		c.queue_free()
	crates.clear()
	await _tick()
	van = Van.new()
	van.surface_provider = func(_p: Vector3, _c: Object = null) -> Variant: return surface
	add_child(van)
	van.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
	for p: int in Van.Flap.values():
		van.set_panel(p, false, true)
	if loaded:
		for e: Array in FULL_LOAD:
			_uid += 1
			var prop := Prop.create(ItemInstance.new(ItemDB.get_item(e[0]), _uid))
			add_child(prop)
			prop.global_transform = van.global_transform * Transform3D(Basis(), e[1] + Vector3.UP * (prop.data.size.y * 0.5 + 0.03))
			crates.append(prop)
	van.reset_physics_interpolation()
	van.auto_input = {"handbrake": 1.0}
	await hold(1.5 if loaded else 1.0)


func clear() -> void:
	for n: Node in _track:
		n.queue_free()
	_track.clear()


func _tick() -> void:
	await get_tree().physics_frame


func hold(seconds: float) -> void:
	for i in roundi(seconds / TICK):
		await _tick()


## Fährt seconds lang; control(t) liefert die Eingaben, watch(t) misst mit und kann mit true beenden.
func run(seconds: float, control: Callable, watch := Callable()) -> float:
	var n := roundi(seconds / TICK)
	for i in n:
		var t := i * TICK
		van.auto_input = control.call(t)
		await _tick()
		if trace.is_valid():
			trace.call(t)
		if watch.is_valid() and watch.call(t):
			return t
	return seconds


## Van rollt schon mit diesem Tempo (spart das Beschleunigen), Räder und Gang passen dazu.
func roll_at(kmh: float) -> void:
	var v := kmh / 3.6
	van.linear_velocity = -van.global_basis.z * v
	for c in crates:
		(c as RigidBody3D).linear_velocity = van.linear_velocity
	for w in van.wheels:
		w.omega = v / w.radius
	var g := 1
	while g < van.gearbox.ratios.size() and van.gearbox.rpm_at(v, g) > 3600.0:
		g += 1
	van.gear = g
	van.speed = v
	van.auto_input = {"throttle": 0.3}
	await hold(0.35)


# --- Messgrößen --------------------------------------------------------------------------------

func flat_speed() -> float:
	return Vector2(van.linear_velocity.x, van.linear_velocity.z).length()


## Schwimmwinkel: Winkel zwischen Blick- und Fahrtrichtung.
func beta() -> float:
	var v := van.linear_velocity
	if flat_speed() < 1.5:
		return 0.0
	return rad_to_deg(atan2(v.dot(van.global_basis.x), v.dot(-van.global_basis.z)))


func pitch() -> float:
	return rad_to_deg(asin(clampf(-van.global_basis.z.y, -1.0, 1.0)))


func roll() -> float:
	return rad_to_deg(asin(clampf(van.global_basis.x.y, -1.0, 1.0)))


func upright() -> float:
	return van.global_basis.y.y


func yaw_rate() -> float:
	return rad_to_deg(van.angular_velocity.dot(Vector3.UP))


func wheels_down() -> int:
	var n := 0
	for w in van.wheels:
		n += int(w.grounded)
	return n


## Gas so, dass er das Tempo hält (für Kreis und Slalom).
func cruise(kmh: float) -> float:
	return clampf((kmh / 3.6 - van.speed) * 0.6 + 0.25, 0.0, 1.0)


# --- Manöver -----------------------------------------------------------------------------------

func accelerate(loaded := false, seconds := 30.0) -> Dictionary:
	await fresh(Vector3(0, 0.05, 1400), 0.0, loaded)
	var out := {"t50": INF, "t100": INF, "vmax": 0.0, "squat": 0.0}
	var rest := pitch()
	await run(seconds, func(_t: float) -> Dictionary: return {"throttle": 1.0}, func(t: float) -> bool:
		var k := van.km_h()
		if k >= 50.0 and out.t50 == INF:
			out.t50 = t
		if k >= 100.0 and out.t100 == INF:
			out.t100 = t
		out.vmax = maxf(out.vmax, k)
		out.squat = maxf(out.squat, pitch() - rest)
		return false)
	return out


func brake_from(kmh: float, loaded := false) -> Dictionary:
	await fresh(Vector3(0, 0.05, 1000), 0.0, loaded)
	var rest := pitch()
	await roll_at(kmh)
	var from := van.global_position
	var v0 := flat_speed()
	var out := {"dist": 0.0, "dive": 0.0, "yaw": 0.0}
	out.time = await run(12.0, func(_t: float) -> Dictionary: return {"brake": 1.0}, func(_t: float) -> bool:
		out.dive = maxf(out.dive, rest - pitch())
		return flat_speed() < 0.4)
	out.dist = from.distance_to(van.global_position)
	out.decel = v0 * v0 / (2.0 * out.dist) / G
	out.yaw = absf(rad_to_deg(van.global_rotation.y))
	return out


## Lenkung sofort voll einschlagen und halten: Ansprechen, Kurvenradius, Rutschen, Wanken.
func full_lock(kmh: float, loaded := false, seconds := 3.0) -> Dictionary:
	await fresh(Vector3(0, 0.05, 0), 0.0, loaded)
	await roll_at(kmh)
	var out := {"beta": 0.0, "roll": 0.0, "lift": 0, "up": 1.0, "t63": INF, "yaw_peak": 0.0}
	var rates := PackedFloat32Array()
	await run(seconds, func(_t: float) -> Dictionary: return {"throttle": cruise(kmh), "steer": 1.0}, func(_t: float) -> bool:
		rates.append(absf(yaw_rate()))
		out.beta = maxf(out.beta, absf(beta()))
		out.roll = maxf(out.roll, absf(roll()))
		out.up = minf(out.up, upright())
		out.lift = maxi(out.lift, 4 - wheels_down())
		return false)
	var steady := 0.0
	var last := rates.slice(rates.size() - 60)
	for r in last:
		steady += r / last.size()
	for i in rates.size():
		out.yaw_peak = maxf(out.yaw_peak, rates[i])
		if out.t63 == INF and rates[i] >= steady * 0.63:
			out.t63 = i * TICK
	out.yaw = steady
	out.radius = flat_speed() / maxf(deg_to_rad(steady), 0.001)
	out.lat = flat_speed() * deg_to_rad(steady) / G
	out.speed = flat_speed() * 3.6
	return out


## Kurz an die Lenkung getippt (eine Spurkorrektur): Wie weit dreht er, wie lange schwingt er nach?
func tap(kmh: float, press := 0.12, loaded := false) -> Dictionary:
	await fresh(Vector3(0, 0.05, 600), 0.0, loaded)
	await roll_at(kmh)
	var out := {"peak": 0.0}
	var yaw0 := van.global_rotation.y
	await run(1.6, func(t: float) -> Dictionary: return {"throttle": cruise(kmh), "steer": 1.0 if t < press else 0.0}, func(_t: float) -> bool:
		out.peak = maxf(out.peak, absf(yaw_rate()))
		return false)
	out.turn = absf(rad_to_deg(angle_difference(yaw0, van.global_rotation.y)))
	out.rest = absf(yaw_rate())
	return out


## Aus dem Volleinschlag loslassen: Nach wie vielen Sekunden fährt er wieder geradeaus?
func let_go(kmh: float, loaded := false) -> Dictionary:
	await fresh(Vector3(0, 0.05, 600), 0.0, loaded)
	await roll_at(kmh)
	await run(1.5, func(_t: float) -> Dictionary: return {"throttle": cruise(kmh), "steer": 1.0})
	var before := absf(yaw_rate())
	var out := {"before": before, "straight": INF, "swing": 0.0}
	var way := signf(yaw_rate())
	await run(2.5, func(_t: float) -> Dictionary: return {"throttle": cruise(kmh)}, func(t: float) -> bool:
		if absf(yaw_rate()) > before * 0.1:
			out.straight = INF
		elif out.straight == INF:
			out.straight = t
		out.swing = maxf(out.swing, -yaw_rate() * way)
		return false)
	return out


## Fuß vom Gas: Tempo nach 5 Sekunden Rollen.
func coast(kmh: float) -> Dictionary:
	await fresh(Vector3(0, 0.05, 600))
	await roll_at(kmh)
	await run(5.0, func(_t: float) -> Dictionary: return {"throttle": 0.0})
	return {"after": flat_speed() * 3.6}


## Kreis mit 40 m Radius, langsam schneller werden, bis er die Spur nicht mehr hält.
func circle(loaded := false, radius := 40.0) -> Dictionary:
	await fresh(Vector3(radius, 0.05, 0), 0.0, loaded)
	await roll_at(25.0)
	var out := {"speed": 0.0, "lat": 0.0, "beta": 0.0, "roll": 0.0, "up": 1.0, "steer_slow": 0.0, "steer_fast": 0.0, "tail": 0.0}
	await run(40.0, func(t: float) -> Dictionary:
		# Linkskreis um den Ursprung: Winkel zur Bahn voraus, ab +x entgegen dem Uhrzeigersinn
		var p := van.global_position
		var ahead := clampf(van.speed * 0.45, 4.0, 14.0) / radius
		var a := atan2(-p.z, p.x) + ahead
		var goal := Vector3(cos(a), 0, -sin(a)) * radius
		var to := van.to_local(goal)
		return {"steer": clampf(atan2(to.x, -to.z) * 3.2, -1.0, 1.0), "throttle": cruise(25.0 + t * 1.8)}
	, func(t: float) -> bool:
		var r := Vector2(van.global_position.x, van.global_position.z).length()
		if t > 2.0 and t < 4.0:
			out.steer_slow = absf(van.steer_input)
		if r - radius > 3.0 or absf(beta()) > 45.0 or upright() < 0.6:
			out.tail = absf(beta())
			return true
		if absf(r - radius) < 1.5:
			var v := flat_speed()
			out.speed = maxf(out.speed, v * 3.6)
			out.lat = maxf(out.lat, v * v / r / G)
			out.steer_fast = absf(van.steer_input)
			out.beta = maxf(out.beta, absf(beta()))
			out.roll = maxf(out.roll, absf(roll()))
		out.up = minf(out.up, upright())
		return false)
	return out


## Slalom durch Pylonen (Abstand gap), Lenkung wie an der Tastatur: ganz links oder ganz rechts.
func slalom(kmh: float, loaded := false, gap := 18.0) -> Dictionary:
	await fresh(Vector3(0, 0.05, 400), 0.0, loaded)
	await roll_at(kmh)
	var z0 := van.global_position.z - 8.0
	var out := {"beta": 0.0, "roll": 0.0, "up": 1.0, "lift": 0, "passed": 0, "wide": 0.0}
	await run(9.0, func(_t: float) -> Dictionary:
		var s := z0 - van.global_position.z
		var side := 1.0 if posmod(floori(s / gap + 0.5), 2) == 0 else -1.0
		var goal := Vector3(side * 1.9, 0, van.global_position.z - maxf(van.speed * 0.55, 5.0))
		var a := van.to_local(goal)
		var want := atan2(a.x, -a.z)
		return {"steer": 0.0 if absf(want) < 0.03 else clampf(want * 6.0, -1.0, 1.0), "throttle": cruise(kmh)}
	, func(_t: float) -> bool:
		out.beta = maxf(out.beta, absf(beta()))
		out.roll = maxf(out.roll, absf(roll()))
		out.up = minf(out.up, upright())
		out.lift = maxi(out.lift, 4 - wheels_down())
		out.wide = maxf(out.wide, absf(van.global_position.x))
		var n := floori((z0 - van.global_position.z) / gap)
		out.passed = maxi(out.passed, n)
		return out.up < 0.5 or absf(beta()) > 90.0 or n >= 7)
	out.speed = flat_speed() * 3.6
	return out


## In der Kurve vom Gas (oder auf die Bremse): Wie stark dreht er ein, fängt er sich?
func lift_off(kmh: float, braking := false, loaded := false) -> Dictionary:
	await fresh(Vector3(0, 0.05, 0), 0.0, loaded)
	await roll_at(kmh)
	await run(1.6, func(_t: float) -> Dictionary: return {"throttle": 0.8, "steer": 0.6})
	var before := absf(yaw_rate())
	var out := {"before": before, "peak": 0.0, "beta": 0.0, "up": 1.0}
	await run(1.5, func(_t: float) -> Dictionary: return {"throttle": 0.0, "brake": 1.0 if braking else 0.0, "steer": 0.6}, func(_t: float) -> bool:
		out.peak = maxf(out.peak, absf(yaw_rate()))
		out.beta = maxf(out.beta, absf(beta()))
		out.up = minf(out.up, upright())
		return flat_speed() < 2.0)
	out.gain = out.peak / maxf(before, 1.0)
	return out


## Handbremswende: einlenken, Handbremse ziehen, loslassen, Gas geben, Lenkung loslassen.
func handbrake_turn(kmh: float, pull := 0.9, loaded := false) -> Dictionary:
	await fresh(Vector3(0, 0.05, 0), 0.0, loaded)
	await roll_at(kmh)
	var out := {"beta": 0.0, "up": 1.0, "caught": INF, "slowest": 999.0}
	var turned := [0.0]
	await run(4.0, func(t: float) -> Dictionary:
		if t < 0.25:
			return {"steer": 1.0, "throttle": 0.0}
		if t < 0.25 + pull:
			return {"steer": 1.0, "handbrake": 1.0}
		return {"throttle": 0.8}
	, func(t: float) -> bool:
		turned[0] += yaw_rate() * TICK
		out.beta = maxf(out.beta, absf(beta()))
		out.up = minf(out.up, upright())
		out.slowest = minf(out.slowest, flat_speed() * 3.6)
		if t > 0.25 + pull:
			if absf(beta()) > 6.0:
				out.caught = INF
			elif out.caught == INF:
				out.caught = t - 0.25 - pull
		return false)
	out.turned = absf(turned[0])
	return out


## Drift halten: Handbremse antippen, dann wie ein Mensch gegenlenken und Gas geben.
func drift(kmh: float, surface_grip := false) -> Dictionary:
	await fresh(Vector3(0, 0.05, 0), 0.0, false)
	await roll_at(kmh)
	var out := {"time": 0.0, "beta": 0.0, "end": 0.0, "up": 1.0}
	await run(5.0, func(t: float) -> Dictionary:
		if t < 0.7:
			return {"steer": 1.0, "handbrake": 1.0 if t > 0.2 else 0.0}
		var b := beta()
		if t < 3.0:
			return {"throttle": 0.9, "steer": 1.0 if absf(b) < 18.0 else (-1.0 if absf(b) > 32.0 else 0.0), "handbrake": 1.0 if absf(b) < 12.0 else 0.0}
		return {"throttle": 0.5, "steer": 0.0}
	, func(_t: float) -> bool:
		if absf(beta()) > 10.0:
			out.time += TICK
		out.beta = maxf(out.beta, absf(beta()))
		out.up = minf(out.up, upright())
		return false)
	out.end = absf(beta())
	return out


## Bordstein (12 cm) mit Winkel angle schräg überfahren.
func curb(kmh: float, angle := 0.0, height := 0.12, loaded := false) -> Dictionary:
	var step := _solid(BoxShape3D.new(), Vector3(200, height, 100), Vector3(0, height * 0.5, -60))
	await fresh(Vector3(0, 0.05, 4), 0.0, loaded)
	van.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(angle)), Vector3(12.0 * tan(deg_to_rad(angle)), 0.05, 2))
	await roll_at(kmh)
	var v0 := flat_speed()
	var last := [van.linear_velocity]
	var out := {"jolt": 0.0, "up": 1.0, "over": false, "yaw": 0.0}
	await run(2.5, func(_t: float) -> Dictionary: return {"throttle": 0.25}, func(_t: float) -> bool:
		var v := van.linear_velocity
		out.jolt = maxf(out.jolt, ((v - (last[0] as Vector3)) / TICK).length() / G)
		last[0] = v
		out.up = minf(out.up, upright())
		return false)
	out.over = van.global_position.z < -10.5
	out.kept = flat_speed() / v0
	out.yaw = absf(rad_to_deg(van.global_rotation.y) - angle)
	step.queue_free()
	_track.erase(step)
	return out


## Drei der tiefsten Schlaglöcher hintereinander unter den rechten Rädern: Rumpelt es, ohne dass der Van
## aus der Spur läuft oder die Ladung kippt?
func potholes(kmh: float, loaded := false) -> Dictionary:
	await fresh(Vector3(0, 0.05, 0), 0.0, loaded)
	await roll_at(kmh)
	var track: float = van.wheels[1].contact.x
	for w in van.wheels:
		track = maxf(track, w.contact.x)
	var first := van.global_position.z - 8.0
	var size := Vector2(RoadWear.HOLE_SIZE.y, RoadWear.HOLE_SIZE.y)
	van.dip_provider = func(p: Vector3, _surface: Variant) -> float:
		var deep := 0.0
		for i in 3:
			deep = maxf(deep, RoadWear.bowl(Vector2(p.x - track, p.z - first + i * 9.0) / size, RoadWear.HOLE_DEPTH.y))
		return deep
	var last := [van.linear_velocity]
	var out := {"jolt": 0.0, "up": 1.0, "roll": 0.0, "wide": 0.0, "tilt": 1.0, "dip": 0.0, "bump": 0.0}
	van.feel.bumped.connect(func(k: float) -> void: out.bump = maxf(out.bump, k))
	var x0 := van.global_position.x
	var v0 := flat_speed()
	await run(36.0 / (kmh / 3.6), func(_t: float) -> Dictionary: return {"throttle": cruise(kmh)}, func(_t: float) -> bool:
		var v := van.linear_velocity
		out.jolt = maxf(out.jolt, ((v - (last[0] as Vector3)) / TICK).length() / G)
		last[0] = v
		for w in van.wheels:
			out.dip = maxf(out.dip, van.dip_provider.call(w.contact, 0))
		out.up = minf(out.up, upright())
		out.roll = maxf(out.roll, absf(roll()))
		out.wide = maxf(out.wide, absf(van.global_position.x - x0))
		for c in crates:
			out.tilt = minf(out.tilt, c.global_basis.y.dot(van.global_basis.y))
		return false)
	out.kept = flat_speed() / v0
	return out


## Kuppe: 24 m lang, 1,1 m hoch. Hebt er ab, landet er sauber?
func crest(kmh: float, loaded := false) -> Dictionary:
	clear()
	var top := 1.1
	ribbon(400.0, func(s: float) -> float:
		return 0.0 if s < 60.0 or s > 84.0 else top * 0.5 * (1.0 - cos((s - 60.0) / 24.0 * TAU)))
	await fresh(Vector3(0, 0.05, -20), 0.0, loaded)
	await roll_at(kmh)
	var out := {"air": 0.0, "up": 1.0, "squeeze": 0.0, "pitch": 0.0, "height": 0.0}
	await run(5.0, func(_t: float) -> Dictionary: return {"throttle": cruise(kmh)}, func(_t: float) -> bool:
		if wheels_down() == 0:
			out.air += TICK
		for w in van.wheels:
			out.squeeze = maxf(out.squeeze, w.compression)
		out.up = minf(out.up, upright())
		out.pitch = maxf(out.pitch, absf(pitch()))
		out.height = maxf(out.height, van.global_position.y)
		return false)
	out.kept = flat_speed() * 3.6 / kmh
	clear()
	ground()
	return out


## Anfahren an der Steigung (0.08 = 8 %). Erst nur Gas, wie an der Ampel; back = Zurückrollen.
func hill(grade: float, loaded := false, seconds := 6.0) -> Dictionary:
	clear()
	ribbon(600.0, func(s: float) -> float: return s * grade)
	var a := atan(grade)
	await fresh(Vector3(0, 40.0 * grade + 0.1, -40), 0.0, false)
	van.global_transform = Transform3D(Basis(Vector3.RIGHT, a), Vector3(0, 40.0 * grade + 0.05, -40))
	await hold(0.5)
	if loaded:
		for e: Array in FULL_LOAD:
			_uid += 1
			var prop := Prop.create(ItemInstance.new(ItemDB.get_item(e[0]), _uid))
			add_child(prop)
			prop.global_transform = van.global_transform * Transform3D(Basis(), e[1] + Vector3.UP * (prop.data.size.y * 0.5 + 0.03))
			crates.append(prop)
		await hold(1.2)
	var z0 := van.global_position.z
	var out := {"back": 0.0, "speed": 0.0, "idle_roll": 0.0}
	# Eine Sekunde ohne Eingaben: Rollt er weg?
	await run(1.0, func(_t: float) -> Dictionary: return {"throttle": 0.0})
	out.idle_roll = van.global_position.z - z0
	z0 = van.global_position.z
	await run(seconds, func(_t: float) -> Dictionary: return {"throttle": 1.0}, func(_t: float) -> bool:
		out.back = maxf(out.back, van.global_position.z - z0)
		return false)
	out.speed = van.speed * 3.6
	clear()
	ground()
	return out


## Der Fahrer springt bei diesem Tempo ab: Wie lange und wie weit rollt der leere Van noch, und steht er
## danach? grade > 0 = bergab, < 0 = bergauf (0.08 = 8 %). free: Park & Fly lässt ihn rollen.
func abandoned(kmh: float, grade := 0.0, loaded := false, free := false) -> Dictionary:
	if grade != 0.0:
		clear()
		ribbon(900.0, func(s: float) -> float: return -s * grade)
	await fresh(Vector3(0, 0.05 - 40.0 * grade, -40), 0.0, loaded)
	if grade != 0.0:
		van.global_transform = Transform3D(Basis(Vector3.RIGHT, -atan(grade)), Vector3(0, 0.05 - 40.0 * grade, -40))
		await hold(0.5)
	await roll_at(kmh)
	van.free_roll = free
	var from := van.global_position
	var v0 := flat_speed()
	var rest := pitch()
	var out := {"time": INF, "dist": 0.0, "dive": 0.0, "jolt": 0.0}
	var last := [v0]
	await run(20.0, func(_t: float) -> Dictionary: return {}, func(t: float) -> bool:
		var v := flat_speed()
		out.dive = maxf(out.dive, absf(pitch() - rest))
		out.jolt = maxf(out.jolt, absf(v - float(last[0])) / TICK / G)
		last[0] = v
		if v < 0.1 and out.time == INF:
			out.time = t
		return out.time < INF and t > out.time + 1.0)
	out.dist = from.distance_to(van.global_position)
	var stood := van.global_position
	await run(3.0, func(_t: float) -> Dictionary: return {})
	out.creep = stood.distance_to(van.global_position)
	out.speed = flat_speed() * 3.6
	if grade != 0.0:
		clear()
		ground()
	return out


## Kosten eines Physikschritts des Vans in Mikrosekunden (Mittel).
func cost(steps := 600) -> float:
	await fresh()
	await roll_at(50.0)
	van.auto_input = {"throttle": 0.5, "steer": 0.3}
	van.set_physics_process(false)
	var sum := 0
	for i in steps:
		await _tick()
		var t := Time.get_ticks_usec()
		van._physics_process(TICK)
		sum += Time.get_ticks_usec() - t
	van.set_physics_process(true)
	return float(sum) / steps
