class_name RoadPilot
extends RefCounted
## Einfacher Autopilot für Tests (--drive): lenkt den Van auf einen Punkt ein Stück voraus auf
## der nächsten Straße, in der Richtung, in die er gerade schaut, und bremst vor Kurven. An
## Übergängen (Main Street → Lakeshore Road) übernimmt die nächste Straße von selbst.

const LOOKAHEAD := 14.0       ## so weit voraus liegt der Zielpunkt, wenn das Tempo keine Rolle spielt
const REACH := Vector2(7.0, 18.0)   ## in Fahrt: kürzer in der Kurve, weiter bei Tempo
const GAIN := 3.0              ## passt zur Lenkung, die bei Tempo weniger einschlägt (SteeringModel)
const SIGHT := 60.0            ## so weit schaut er nach Kurven
const SIDE_GRIP := 4.5         ## Querbeschleunigung in Kurven (m/s²)
const BRAKING := 4.0
const STRIDE := 4.0            ## Schrittweite beim Vorausschauen


## Eingaben für den Van: Lenkung, Gas (höchstens gas) und Bremse. y = Höhe des Vans: Unter einer
## Brücke zählt nur die untere Straße.
static func controls(net: RoadNetwork, pos: Vector3, fwd: Vector2, speed: float, gas: float) -> Dictionary:
	var p := Vector2(pos.x, pos.z)
	var here := _here(net, p, fwd, pos.y)
	var out := {"steer": _steer_to(_around(net, p, _aim_from(net, here, clampf(speed * 0.95, REACH.x, REACH.y))), p, fwd), "throttle": gas, "brake": 0.0}
	var over := speed - minf(_pace_from(net, here), net.ring_pace(p))
	if over > 0.0:
		out.throttle = 0.0
		out.brake = clampf(over * 0.3, 0.0, 1.0)
	return out


## Lenkung −1 (links) bis 1 (rechts) für Position und Blickrichtung (x/z, normiert).
static func steer(net: RoadNetwork, pos: Vector2, fwd: Vector2, y := INF) -> float:
	return _steer_to(aim(net, pos, fwd, y), pos, fwd)


static func _steer_to(target: Vector2, pos: Vector2, fwd: Vector2) -> float:
	if target == Vector2.INF:
		return 0.0
	var to := (target - pos).normalized()
	# Winkel von fwd nach to; positiv = Ziel liegt rechts (x nach rechts, z nach hinten/Süden)
	var ang := atan2(fwd.x * to.y - fwd.y * to.x, fwd.dot(to))
	return clampf(ang * GAIN, -1.0, 1.0)


## Zielpunkt voraus auf der nächsten Straße (INF = keine Straße in Reichweite).
static func aim(net: RoadNetwork, pos: Vector2, fwd: Vector2, y := INF) -> Vector2:
	return _around(net, pos, _aim_from(net, _here(net, pos, fwd, y)))


## Am Kreisverkehr rechts um die Insel statt darüber.
static func _around(net: RoadNetwork, pos: Vector2, target: Vector2) -> Vector2:
	return target if target == Vector2.INF else net.past_rings(pos, target)


static func _aim_from(net: RoadNetwork, here: Dictionary, far := LOOKAHEAD) -> Vector2:
	if here.road < 0:
		return Vector2.INF
	var to := _ahead(net, here, far)
	if to.road < 0:      # Sackgasse: bis ans Ende
		return net.point_at(here.road, 0.0 if here.sign < 0.0 else float(net.roads[here.road].length))
	return net.point_at(to.road, to.s)


## Höchsttempo (m/s), mit dem er vor der nächsten Kurve noch rechtzeitig langsam wird.
static func pace(net: RoadNetwork, pos: Vector2, fwd: Vector2, y := INF) -> float:
	return _pace_from(net, _here(net, pos, fwd, y))


static func _pace_from(net: RoadNetwork, here: Dictionary) -> float:
	if here.road < 0:
		return INF
	var best := INF
	var at := here
	var back := _heading(net, at)          # Richtung zwei Schritte zuvor
	var last := back
	var d := 0.0
	while d < SIGHT:
		d += STRIDE
		at = _ahead(net, at, STRIDE)
		if at.road < 0:
			break
		var dir := _heading(net, at)
		var bend := absf(back.angle_to(dir)) / (2.0 * STRIDE)
		if bend > 0.002:
			best = minf(best, sqrt(SIDE_GRIP / bend + 2.0 * BRAKING * maxf(d - 2.0 * STRIDE, 0.0)))
		back = last
		last = dir
	return best


static func _heading(net: RoadNetwork, at: Dictionary) -> Vector2:
	return net.direction_at(at.road, at.s) * float(at.sign)


## Ein Stück weiter auf der Straße; an ihrem Ende auf der, die am ehesten geradeaus führt
## (road -1: keine).
static func _ahead(net: RoadNetwork, at: Dictionary, step: float) -> Dictionary:
	var s: float = at.s + at.sign * step
	var length: float = net.roads[at.road].length
	if s >= 0.0 and s <= length:
		return {"road": at.road, "s": s, "sign": at.sign}
	var over := -s if s < 0.0 else s - length
	var end := clampf(s, 0.0, length)
	var dir := net.direction_at(at.road, end) * float(at.sign)
	var next := {"road": -1, "s": 0.0, "sign": 1.0}
	var straight := 0.0
	for hit in net.near(net.point_at(at.road, end)):
		if hit.road == at.road or hit.dist > 3.0 or absf(net.height_on(hit.road, hit.s) - net.height_on(at.road, end)) > 1.0:
			continue
		for sgn: float in [-1.0, 1.0]:
			var to: float = hit.s + sgn * over
			if to < 0.0 or to > float(net.roads[hit.road].length):
				continue
			var fit := net.direction_at(hit.road, to).dot(dir) * sgn
			if fit > straight:
				straight = fit
				next = {"road": hit.road, "s": to, "sign": sgn}
	return next


## Nächste Straße auf der Ebene von y: {road, s, sign (Fahrtrichtung)}. An einer Kreuzung gewinnt
## die, die am ehesten geradeaus führt; das Ende einer Straße zählt nur, wenn es keine andere gibt.
static func _here(net: RoadNetwork, pos: Vector2, fwd: Vector2, y: float) -> Dictionary:
	var best := {"road": -1, "s": 0.0, "sign": 1.0}
	var cost := INF
	var ring := net.ring_exit(pos)
	if not ring.is_empty():
		return ring
	for hit in net.near(pos):
		var ri: int = hit.road
		if y != INF and absf(net.height_on(ri, hit.s) - y) > RoadNetwork.CLEARANCE:
			continue
		var along := net.direction_at(ri, hit.s)
		var sgn := 1.0 if along.dot(fwd) >= 0.0 else -1.0
		var left: float = float(net.roads[ri].length) - hit.s if sgn > 0.0 else float(hit.s)
		var c: float = hit.dist + (1.0 - absf(along.dot(fwd))) * 6.0 + (8.0 if left < 6.0 else 0.0)
		if c < cost:
			cost = c
			best = {"road": ri, "s": hit.s, "sign": sgn}
	return best
