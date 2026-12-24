class_name HallPlan
extends RefCounted
## Einrichtungsplan der Gewerbehalle: was wann wo steht und welche Flächen frei bleiben. Reine
## Daten und Regeln ohne Szene (Tests in tests/unit/test_hall_decor.gd); aufgestellt wird der Plan
## von HallDecor. Koordinaten wie in world/hall.gd: Ursprung Mitte des Bodens, Tor bei +Z, Racks bei -Z.

## Schübe: Kram des Vormieters → frisch eingezogen → Team und erste Firmenkunden → Series A
enum Stage { VACANT, MOVED_IN, TEAM, SERIES_A }

const TEAM_STAFF := 2            ## so viele Angestellte …
const TEAM_CLIENTS := 3          ## … oder so viele je unterschriebene Firmenverträge bringen Schub 2
const FLOOR := 0.012             ## Oberkante des Hallenbodens
const DESK_TOP := 0.762
## Der echte Laptop auf dem Schreibtisch mit dem Merkmal „laptop“, Bildschirm zum Stuhl
const LAPTOP := Transform3D(Basis(), Vector3(-4.21, DESK_TOP, -0.15))
const COUNTER := 0.914

## Gesperrte Bodenflächen (x, z, Breite, Tiefe). Hier steht nie Deko.
const BLOCKED := {
	&"lane": Rect2(-2.62, -2.6, 5.24, 8.6),       ## Gasse vom Tor zu den Racks, der Van passt hinein
	&"racks": Rect2(-8.0, -6.0, 16.0, 3.4),     ## Rack-Reihe und zwei Meter davor, dazu beide Ecken
	&"strip_left": Rect2(-8.0, 0.8, 1.3, 1.4),  ## Steckdosen an den Seitenwänden
	&"strip_right": Rect2(6.7, 0.8, 1.3, 1.4),
	&"breaker": Rect2(6.7, 3.6, 1.3, 1.5),      ## vor dem Sicherungskasten
	&"switch": Rect2(2.5, 5.2, 0.8, 0.8),       ## Torschalter
	&"crates": Rect2(-8.0, 3.0, 4.0, 3.0),      ## Lagerplatz für Kisten und spätere Racks
}

const TEAL := Color("58a29b")
const NAVY := Color("6076a4")
const OCHRE := Color("dfae62")
const BRICK := Color("c48a7c")
const SAGE := Color("94ab8b")
const SAND := Color("d8c5a3")


## Warmes Licht ohne Schatten über Sitzecke und Küche: [Ort, ab Schub, Reichweite]
const GLOWS := [[Vector3(5.55, 1.6, 2.2), Stage.TEAM, 3.6], [Vector3(5.0, 2.1, 4.9), Stage.TEAM, 3.4]]


## Welcher Schub steht? Alle Werte spiegelt der Gast vom Host.
static func stage_of(sim: GameSim) -> Stage:
	if sim == null or not sim.sites.is_rented(Hall.SITE):
		return Stage.VACANT
	return stage_for(true, sim.staff.size(), sim.clients.signed, sim.funding.series_a_done)


static func stage_for(rented: bool, staff: int, clients: int, series_a: bool) -> Stage:
	if not rented:
		return Stage.VACANT
	if series_a:
		return Stage.SERIES_A
	return Stage.TEAM if staff >= TEAM_STAFF or clients >= TEAM_CLIENTS else Stage.MOVED_IN


## Alles, was in einem Schub zu sehen ist.
static func visible_in(stage: Stage) -> Array[Dictionary]:
	return items().filter(func(e: Dictionary) -> bool: return e.from <= stage and stage <= e.until)


## Der ganze Plan. Je Eintrag: model, xf, from/until (Schub), solid (Kollisionsbox, steht bei solid_at auf),
## tint, small (Kleinkram ohne Schatten), screen (Bild auf dem Schirm, siehe hall_screens.gdshader).
static func items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	_vacant(out)
	_office(out)
	_meeting(out)
	_lounge(out)
	_kitchen(out)
	_walls(out)
	return out


## yaw in Grad: 0 schaut zu den Racks (-Z), 90 nach -X (rechte Wand), -90 nach +X (linke Wand), 180 zum Tor.
static func _add(out: Array[Dictionary], model: StringName, at: Vector3, yaw: float, from: Stage, until := Stage.SERIES_A, more := {}) -> void:
	var e := {"model": model, "xf": Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)).scaled(Vector3.ONE * float(more.get("scale", 1.0))), at),
		"from": from, "until": until, "solid": Vector3.ZERO, "solid_at": Vector3.ZERO, "tint": Color.WHITE, "small": false, "screen": -1}
	e.merge(more, true)
	out.append(e)


static func _vacant(out: Array[Dictionary]) -> void:
	const V := Stage.VACANT
	_add(out, &"OldChair", Vector3(4.6, FLOOR + 0.022, 0.6), 152, V, V, {"solid": Vector3(0.5, 0.95, 0.5)})
	_add(out, &"Stool", Vector3(7.45, FLOOR, 3.05), 20, V, V, {"solid": Vector3(0.36, 0.46, 0.36)})
	_add(out, &"Kettle", Vector3(7.45, FLOOR + 0.455, 3.05), 70, V, V, {"small": true})
	_add(out, &"OldPhone", Vector3(6.85, FLOOR, 2.65), 65, V, V, {"small": true})
	_add(out, &"Calendar", Vector3(7.93, 1.7, 2.7), 90, V, V, {"small": true})
	_add(out, &"DeadPlant", Vector3(-3.3, FLOOR, 5.45), 20, V, V, {"solid": Vector3(0.28, 0.5, 0.28)})


## Vier Plätze in zwei Reihen, Rücken an Rücken: die Reihe zum Tor hin zuerst.
static func _office(out: Array[Dictionary]) -> void:
	var seats := [
		[-5.61, -0.04, 180.0, Stage.MOVED_IN, &"KitFounder", &"Monitor", 1, TEAL, 14.0],
		[-4.19, -0.04, 180.0, Stage.MOVED_IN, &"KitIntern", &"", 6, OCHRE, -48.0],   # hier steht der echte Laptop (LAPTOP)
		[-5.61, -0.76, 0.0, Stage.TEAM, &"KitNight", &"Monitor", 0, NAVY, 30.0],
		[-4.19, -0.76, 0.0, Stage.TEAM, &"KitSales", &"Monitor", 3, BRICK, -9.0],
	]
	for s: Array in seats:
		var place := Transform3D(Basis(Vector3.UP, deg_to_rad(s[2])), Vector3(s[0], 0, s[1]))
		_add(out, &"Desk", Vector3(s[0], FLOOR, s[1]), s[2], s[3], Stage.SERIES_A, {"tint": s[7], "solid": Vector3(1.4, 0.75, 0.7), "laptop": s[5] == &""})
		_add(out, s[4], Vector3(s[0], DESK_TOP, s[1]), s[2], s[3], Stage.SERIES_A, {"small": true})
		if s[5] != &"":
			_add(out, s[5], place * Vector3(0.04 if s[5] == &"Monitor" else 0.02, DESK_TOP, 0.17 if s[5] == &"Monitor" else 0.13), s[2], s[3], Stage.SERIES_A, {"small": true, "screen": s[6]})
		# Der Stuhl vor dem Laptop ist zur Seite gerollt, damit man herankommt
		_add(out, &"OfficeChair", place * Vector3(0.05 if s[5] != &"" else -0.5, FLOOR, -0.72), s[2] + 180.0 + s[8], s[3], Stage.SERIES_A, {"tint": s[7], "solid": Vector3(0.5, 0.9, 0.5)})
	for x: float in [-5.61, -4.19]:
		_add(out, &"DeskScreen", Vector3(x, DESK_TOP, -0.4), 0, Stage.TEAM, Stage.SERIES_A)
	_add(out, &"Planter", Vector3(-2.88, FLOOR, -0.75), -90, Stage.TEAM, Stage.SERIES_A, {"tint": SAND, "solid": Vector3(1.8, 0.8, 0.34)})
	_add(out, &"PlantSnake", Vector3(-7.55, FLOOR, 2.6), 0, Stage.TEAM, Stage.SERIES_A, {"tint": BRICK, "solid": Vector3(0.34, 0.9, 0.34)})
	_add(out, &"TrophyCase", Vector3(-2.9, FLOOR, 2.1), -90, Stage.SERIES_A, Stage.SERIES_A, {"solid": Vector3(0.95, 1.75, 0.42)})
	_add(out, &"PhoneBooth", Vector3(-3.3, FLOOR, 5.3), 0, Stage.SERIES_A, Stage.SERIES_A, {"tint": TEAL, "solid": Vector3(1.06, 2.2, 0.96)})
	_add(out, &"Laptop", Vector3(-3.5, FLOOR + 0.876, 5.18), 180, Stage.SERIES_A, Stage.SERIES_A, {"small": true, "screen": 4})


static func _meeting(out: Array[Dictionary]) -> void:
	const T := Stage.TEAM
	const A := Stage.SERIES_A
	_add(out, &"MeetingTable", Vector3(5.65, FLOOR, -1.05), 0, T, A, {"solid": Vector3(1.86, 0.75, 0.9)})
	var chairs := [[5.2, -1.86, 176.0, SAGE], [6.1, -1.82, 190.0, SAND], [5.18, -0.27, 8.0, OCHRE], [6.12, -0.2, -16.0, SAGE]]
	for c: Array in chairs:
		_add(out, &"MeetChair", Vector3(c[0], FLOOR, c[1]), c[2], T, A, {"tint": c[3], "solid": Vector3(0.44, 0.8, 0.44)})
	# Monitorwand: erst zwei, nach der Series A vier Schirme
	var screens := [[-1.58, 1.46, T, 2], [-0.61, 1.46, T, 1], [-1.58, 2.03, A, 4], [-0.61, 2.03, A, 5]]
	for s: Array in screens:
		_add(out, &"WallScreen", Vector3(7.94, s[1], s[0]), 90, s[2], A, {"small": true, "scale": 0.95, "screen": s[3]})
	_add(out, &"Gong", Vector3(2.86, FLOOR, -1.0), 90, T, A, {"solid": Vector3(0.9, 1.2, 0.36)})
	# Absperrkordel vor der Ecke neben den Racks
	for x: float in [4.3, 6.0, 7.7]:
		_add(out, &"RopePost", Vector3(x, FLOOR, -2.43), 0, A, A, {"solid": Vector3(0.12, 1.0, 0.12)})
	for x: float in [5.15, 6.85]:
		_add(out, &"Rope", Vector3(x, FLOOR, -2.43), 0, A, A, {"solid": Vector3(1.6, 0.9, 0.05)})
	_add(out, &"VipSign", Vector3(6.0, FLOOR, -2.43), 180, A, A)


static func _lounge(out: Array[Dictionary]) -> void:
	const M := Stage.MOVED_IN
	const T := Stage.TEAM
	const A := Stage.SERIES_A
	_add(out, &"Rug", Vector3(4.95, FLOOR, 1.8), 0, T, A, {"small": true})
	_add(out, &"CableDrum", Vector3(4.95, FLOOR + 0.01, 1.8), 200, M, A, {"solid": Vector3(0.7, 0.48, 0.7)})
	var bags := [[4.05, 1.25, -122.0, BRICK, M], [5.85, 1.3, 119.0, TEAL, T], [4.85, 2.78, 6.0, OCHRE, M]]
	for b: Array in bags:
		_add(out, &"Beanbag", Vector3(b[0], FLOOR + 0.008, b[1]), b[2], b[4], A, {"tint": b[3], "solid": Vector3(0.74, 0.45, 0.74)})
	_add(out, &"FloorLamp", Vector3(6.05, FLOOR, 2.55), 52, T, A, {"solid": Vector3(0.12, 1.5, 0.12), "solid_at": Vector3(0, 0, 0.36)})
	_add(out, &"PlantBig", Vector3(3.15, FLOOR, 0.55), 40, M, A, {"solid": Vector3(0.4, 0.9, 0.4)})
	_add(out, &"Cartons", Vector3(5.5, FLOOR, -1.3), 160, M, M, {"solid": Vector3(1.1, 0.5, 0.45)})
	_add(out, &"Foosball", Vector3(3.2, FLOOR, 3.45), 90, A, A, {"solid": Vector3(1.4, 0.92, 0.8)})


static func _kitchen(out: Array[Dictionary]) -> void:
	const M := Stage.MOVED_IN
	const T := Stage.TEAM
	const A := Stage.SERIES_A
	_add(out, &"FoldingTable", Vector3(5.0, FLOOR, 5.6), 0, M, M, {"solid": Vector3(1.2, 0.75, 0.6)})
	_add(out, &"Kettle", Vector3(4.68, FLOOR + 0.745, 5.56), 150, M, M, {"small": true})
	_add(out, &"Kitchen", Vector3(5.02, FLOOR, 5.61), 0, T, A, {"tint": SAGE, "solid": Vector3(2.4, 0.9, 0.62)})
	_add(out, &"CoffeeMachine", Vector3(5.98, COUNTER, 5.62), 0, T, A, {"small": true, "screen": 7})
	_add(out, &"Kettle", Vector3(5.6, COUNTER, 5.68), 130, T, A, {"small": true})
	_add(out, &"Cereal", Vector3(4.2, COUNTER, 5.7), 0, T, A, {"small": true, "scale": 0.95})
	_add(out, &"FruitBowl", Vector3(5.18, COUNTER, 5.56), 0, T, A, {"small": true, "scale": 0.9})
	_add(out, &"WaterCooler", Vector3(3.56, FLOOR, 5.72), 0, T, A, {"solid": Vector3(0.36, 1.35, 0.36)})
	_add(out, &"Vending", Vector3(6.82, FLOOR, 5.53), 0, T, A, {"tint": BRICK, "solid": Vector3(0.95, 1.85, 0.78)})


static func _walls(out: Array[Dictionary]) -> void:
	const M := Stage.MOVED_IN
	const T := Stage.TEAM
	const A := Stage.SERIES_A
	const LEFT := -7.94
	const RIGHT := 7.94
	var small := {"small": true}
	_add(out, &"PosterGrowth", Vector3(LEFT, 1.72, 0.84), -90, M, A, small)
	_add(out, &"PosterPivot", Vector3(LEFT, 1.72, 1.72), -90, M, A, small)
	_add(out, &"PosterFocus", Vector3(LEFT, 1.72, 2.42), -90, T, A, small)
	_add(out, &"PosterScale", Vector3(RIGHT, 1.72, 0.84), 90, T, A, small)
	_add(out, &"PosterTeam", Vector3(RIGHT, 1.72, 1.68), 90, T, A, small)
	_add(out, &"CoatRail", Vector3(RIGHT, 1.6, 2.65), 90, M, A)
	_add(out, &"BigCheque", Vector3(LEFT, 2.82, -0.55), -90, A, A, small)
	# Sicherheit bei der Technik
	_add(out, &"EarDispenser", Vector3(LEFT, 1.42, -0.42), -90, M, A, small)
	_add(out, &"SignVolt", Vector3(RIGHT, 1.8, -3.95), 90, M, A, small)
	_add(out, &"SignIncident", Vector3(LEFT, 1.75, -3.3), -90, T, A, small)
	_add(out, &"Suppression", Vector3(LEFT, FLOOR, -1.72), -90, T, A, {"solid": Vector3(0.7, 1.5, 0.34)})
	_add(out, &"LogoPanel", Vector3(0, 3.68, -5.94), 180, A, A)
