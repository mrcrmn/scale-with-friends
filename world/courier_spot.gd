class_name CourierSpot
extends RefCounted
## Wohin der Bote ein Stück stellt, ohne Szene: auf den nächsten Platz am Abstellpunkt, der frei ist, an den er
## von dort, wo er steht, auch herankommt und der niemandem die Durchfahrt nimmt. Erst wenn es keinen gibt,
## muss er warten.

const STEP := 0.2                ## Raster der Plätze (m)
const FAR := 5.0                 ## weiter weg vom Abstellpunkt sucht er nicht (m)
const ROWS := Rect2(-2.01, -0.01, 4.02, 1.62)   ## die gewohnten Reihen davor (Deliveries.free_spot)
const ASIDE := 1.5               ## alles andere zählt, als wäre es so viel weiter weg (m)
const TURNS: Array[float] = [0.0, 0.7, -0.7, 1.4, -1.4, 2.1, -2.1, PI]   ## Seiten, von denen er abstellt, die Straßenseite zuerst
const SILL := 0.8                ## vor der ganzen Hauswand bleibt so viel frei (m)
const GATE := 2.15               ## so breit bleibt die Gasse vor dem Garagentor, der Van passt durch (m)

static var _offsets := PackedVector2Array()


## Flächen, auf denen nie etwas landen darf, relativ zum Abstellpunkt: das Haus samt Schwelle und die Gasse vor
## dem Tor bis zur Straße. Vor der Garage liegt der Abstellpunkt noch in der Breite des Tors, daneben bleibt Platz.
static func keep_clear(site: StringName) -> Array[Rect2]:
	match site:
		Hall.SITE:
			return _clear(Hall.PARCEL_SPOT, Hall.INNER.z * 0.5 + Hall.WALL, -Hall.DOOR_WIDTH * 0.5, Hall.DOOR_WIDTH)
		TurnkeyFloor.DATACENTER:
			return _clear(DatacenterPlan.PARCEL_SPOT, DatacenterPlan.INNER.z * 0.5 + DatacenterPlan.WALL, -DatacenterPlan.DOOR_WIDTH * 0.5, DatacenterPlan.DOOR_WIDTH)
	return _clear(Garage.PARCEL_SPOT, Garage.INNER.z * 0.5 + Garage.WALL, -Garage.DOOR_WIDTH * 0.5, GATE)


static func _clear(parcel: Vector3, front: float, left: float, width: float) -> Array[Rect2]:
	const LONG := 60.0
	return [Rect2(-LONG, front + SILL - LONG - parcel.z, LONG * 2.0, LONG), Rect2(left - parcel.x, -LONG, width, LONG * 2.0)]


## Platz und Standpunkt für ein Stück: {"spot": Vector2 (Mitte, relativ zu place), "goal": Vector3 (Welt)},
## leer, wenn er gerade nirgends herankommt.
## path: Umgebung mit allem Beweglichen, from: hier steht er, area: Grundfläche des Stücks, hold: so weit trägt er
## es vor sich her, taken: belegte Flächen relativ zu place, clear: was frei bleiben muss.
static func reach(path: CourierPath, from: Vector3, place: Transform3D, area: Vector2, hold: float, taken: Array[Rect2], clear: Array[Rect2]) -> Dictionary:
	var near := path.reachable(from)
	for bushes: bool in [false, true]:
		for at in _around():
			if not _fits(path, place, at, area, taken, clear, bushes):
				continue
			var mid := place * Vector3(at.x, 0.0, at.y)
			for turn in TURNS:
				var goal := mid + (place.basis * Vector3.BACK).rotated(Vector3.UP, turn) * hold
				if path.is_in(near, goal):
					return {"spot": at, "goal": goal}
	return {}


## Freier Platz so nah wie möglich an place, ohne zu fragen, ob er noch einmal hinkommt: Er steht ja schon dort.
## INF = nirgends.
static func nearest(path: CourierPath, place: Transform3D, area: Vector2, taken: Array[Rect2], clear: Array[Rect2]) -> Vector2:
	for bushes: bool in [false, true]:
		for at in _around():
			if _fits(path, place, at, area, taken, clear, bushes):
				return at
	return Vector2.INF


## Plätze schon ordnen, solange der Van noch unterwegs ist: Das dauert einmal gut 5 ms.
static func warm_up() -> void:
	_around()


## Plätze ringsum, die besten zuerst.
static func _around() -> PackedVector2Array:
	if _offsets.is_empty():
		var n := int(FAR / STEP)
		var all := []
		for z in range(-n, n + 1):
			for x in range(-n, n + 1):
				var at := Vector2(x, z) * STEP
				if at.length() <= FAR:
					all.append([at.length() + (0.0 if ROWS.has_point(at) else ASIDE), at])
		all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
		for e: Array in all:
			_offsets.append(e[1])
	return _offsets


static func _fits(path: CourierPath, place: Transform3D, at: Vector2, area: Vector2, taken: Array[Rect2], clear: Array[Rect2], bushes: bool) -> bool:
	var here := Rect2(at - area * 0.5, area)
	for r in clear:
		if r.intersects(here):
			return false
	var room := here.grow(Deliveries.SPOT_GAP)
	for r in taken:
		if r.intersects(room):
			return false
	# Mauern, Zäune und Deko: Mitte und Ecken
	for corner: Vector2 in [Vector2.ZERO, Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]:
		var p := at + corner * area
		var q := place * Vector3(p.x, 0.0, p.y)
		if path.is_wall(q) or not bushes and path.is_soft(q):
			return false
	return true
