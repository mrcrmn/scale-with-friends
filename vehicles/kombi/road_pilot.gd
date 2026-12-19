class_name RoadPilot
extends RefCounted
## Einfacher Autopilot für Tests (--drive): lenkt den Kombi auf einen Punkt ein Stück voraus
## auf der nächsten Straße, in der Richtung, in die er gerade schaut. An Übergängen
## (Main Street → Lakeshore Road) übernimmt die nächste Straße von selbst.

const LOOKAHEAD := 22.0
const GAIN := 1.6


## Lenkung −1 (links) bis 1 (rechts) für Position und Blickrichtung (x/z, normiert).
static func steer(net: RoadNetwork, pos: Vector2, fwd: Vector2) -> float:
	var target := aim(net, pos, fwd)
	if target == Vector2.INF:
		return 0.0
	var to := (target - pos).normalized()
	# Winkel von fwd nach to; positiv = Ziel liegt rechts (x nach rechts, z nach hinten/Süden)
	var ang := atan2(fwd.x * to.y - fwd.y * to.x, fwd.dot(to))
	return clampf(ang * GAIN, -1.0, 1.0)


## Zielpunkt voraus auf der nächsten Straße (INF = keine Straße in Reichweite).
static func aim(net: RoadNetwork, pos: Vector2, fwd: Vector2) -> Vector2:
	var best := {"road": -1, "dist": INF, "s": 0.0}
	for ri in net.roads.size():
		var hit := net.nearest_on(ri, pos)
		if float(hit.dist) < float(best.dist) - 0.5:
			best = {"road": ri, "dist": hit.dist, "s": hit.s}
	if best.road < 0:
		return Vector2.INF
	var ri: int = best.road
	var along := net.direction_at(ri, best.s)
	var sgn := 1.0 if along.dot(fwd) >= 0.0 else -1.0
	var s := clampf(float(best.s) + sgn * LOOKAHEAD, 0.0, float(net.roads[ri].length))
	return net.point_at(ri, s)
