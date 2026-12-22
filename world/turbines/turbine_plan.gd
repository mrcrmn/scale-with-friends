class_name TurbinePlan
extends RefCounted
## Wo die Gasturbinen stehen und angeschlossen werden, ohne Nodes: Verleih an der Mill Road, Stellplätze,
## Anschlusskasten und Tankanlage am Rechenzentrum, Wege der Kabel.
##
## Plätze und Anschluss kommen aus DatacenterPlan (TRAILER_PADS, FEED_POINT). Solange die dort fehlen,
## gelten dieselben Maße von hier.

## Hof des Verleihs (x, z). Die Deichseln zeigen zur Straße, der Van stößt rückwärts davor.
const YARD := Rect2(-415.0, -35.0, 18.0, 26.0)
const BAYS: Array[Vector2] = [Vector2(-403.6, -31.2), Vector2(-403.6, -26.8), Vector2(-403.6, -22.4), Vector2(-403.6, -18.0)]
const BAY_YAW := PI * 0.5
const SIGN := Vector2(-413.2, -11.0)
const WAGON := Vector2(-401.4, -11.6)

const PADS: Array[Vector3] = [Vector3(24.0, 0.0, 0.0), Vector3(28.6, 0.0, 0.0), Vector3(33.2, 0.0, 0.0), Vector3(37.8, 0.0, 0.0)]
const FEED := Vector3(18.9, 1.1, 0.0)
const SOCKET_GAP := 0.4                ## Abstand der vier Steckdosen am Kasten
const PLUG_OUT := 0.16                 ## so weit steht die Griffmitte des Steckers vor dem Kasten
const TANK := Vector3(19.15, 0.0, 5.4) ## Tankanlage an der Ostwand, Front nach +X
const LANE_Z := -3.75                  ## vor den Deichseln laufen die Kabel gesammelt zum Kasten

static var _found := {}


## Konstante aus DatacenterPlan, sonst der eigene Wert.
static func _of_house(what: StringName, own: Variant) -> Variant:
	if _found.is_empty():
		_found = (load("res://world/datacenter_plan.gd") as GDScript).get_script_constant_map()
	return _found.get(what, own)


static func house() -> Transform3D:
	return Transform3D(Basis(), DatacenterPlan.ORIGIN)


static func pad(n: int) -> Transform3D:
	var list: Variant = _of_house(&"TRAILER_PADS", [])
	if list is Array and n < (list as Array).size():
		return house() * (list[n] as Transform3D)
	return house() * Transform3D(Basis(), PADS[n])


static func feed() -> Vector3:
	return house() * (_of_house(&"FEED_POINT", FEED) as Vector3)


## Stecker in Dose k: Kontakte nach innen, Kabel nach +X.
static func socket(k: int) -> Transform3D:
	var at := feed() + Vector3(PLUG_OUT, -0.036, (k - 1.5) * SOCKET_GAP)
	return Transform3D(house().basis * Basis(Vector3.UP, PI * 0.5), at)


## Freie Dose, die der Stelle im Blick am nächsten liegt; −1, wenn alle belegt sind.
static func pick_socket(point: Vector3, taken: Array[int]) -> int:
	var wanted := clampi(roundi((point.z - feed().z) / SOCKET_GAP + 1.5), 0, TurbineFleet.MAX - 1)
	return CableRules.free_socket(taken, wanted, TurbineFleet.MAX)


static func tank() -> Transform3D:
	return house() * Transform3D(Basis(Vector3.UP, PI * 0.5), TANK)


## Platz n = 0…3 beim Verleih; ground liefert die Höhe des Bodens.
static func bay(n: int, ground: Callable) -> Transform3D:
	var at := BAYS[clampi(n, 0, BAYS.size() - 1)]
	return Transform3D(Basis(Vector3.UP, BAY_YAW), Vector3(at.x, float(ground.call(at.x, at.y)), at.y))


## Auf welchem Stellplatz steht der Anhänger? −1 = auf keinem.
static func pad_at(p: Vector3) -> int:
	for n in PADS.size():
		var d := pad(n).affine_inverse() * p
		if absf(d.x) < 1.5 and absf(d.z) < 2.6 and absf(d.y) < 2.0:
			return n
	return -1


## Nah genug am Kasten, um dort Strom abzugeben?
static func in_reach(p: Vector3) -> bool:
	return Vector2(p.x - feed().x, p.z - feed().z).length() < TurbineLine.LENGTH - 5.0


## Weg eines Kabels, das schon steckt (Laden, spätes Beitreten): vor den Deichseln entlang zum Kasten,
## mit etwas Schwung, damit es nicht wie mit dem Lineal gezogen aussieht.
static func cable_way(from: Vector3, to: Vector3, k: int, floor_y: float) -> PackedVector3Array:
	var y := floor_y + CableRope.RADIUS
	var lane := minf(from.z - 0.5, feed().z + LANE_Z - k * 0.17)
	var out := PackedVector3Array([from, Vector3(from.x, y, from.z - 0.35)])
	var gate := Vector3(to.x + 1.35 + k * 0.12, y, lane)
	var steps := maxi(3, roundi(absf(from.x - gate.x) / 0.8))
	for i in steps + 1:
		var t := float(i) / steps
		var p := Vector3(lerpf(from.x, gate.x, t), y, lane + sin(t * PI * 3.0 + k * 1.7) * 0.16)
		out.append(p)
	out.append(Vector3(to.x + 0.75, y, to.z - 0.25 + k * 0.05))
	out.append(Vector3(to.x + 0.22, y + 0.35, to.z))
	out.append(to)
	return soft(out)


## Schlauch quer über den Hof zum Stutzen.
static func hose_way(from: Vector3, to: Vector3, floor_y: float) -> PackedVector3Array:
	var y := floor_y + CableRope.RADIUS
	var a := Vector3(from.x + 0.5, y, from.z - 0.2)
	var b := Vector3(to.x - 0.6, y, to.z + 0.2)
	return soft(PackedVector3Array([from, a, a.lerp(b, 0.35) + Vector3(0, 0, 0.35), a.lerp(b, 0.7) - Vector3(0, 0, 0.2), b, to]))


## Rundet die Ecken eines Wegs (Chaikin); Anfang und Ende bleiben, wo sie sind.
static func soft(way: PackedVector3Array, passes := 3) -> PackedVector3Array:
	for k in passes:
		var out := PackedVector3Array([way[0]])
		for i in way.size() - 1:
			if i > 0:
				out.append(way[i].lerp(way[i + 1], 0.25))
			if i < way.size() - 2:
				out.append(way[i].lerp(way[i + 1], 0.75))
		out.append(way[-1])
		way = out
	return way
