class_name HousePlan
extends RefCounted
## Grundriss der WG im Erdgeschoss von Nr. 42: Zimmer, Wände, Türen, Möbel als Hindernisse, Betten,
## Lampen und Schalter. Ohne Nodes, damit sich Maße und Wege prüfen lassen. Doris wohnt oben.
##
## Koordinaten: Ursprung am Boden in der Mitte des Hauses, +X zur Garage, +Z zur Straße. Dieselben
## Maße stehen in tools/blender/build_house42.py; test_house42.gd vergleicht beide über die .glb.

const ORIGIN := Vector3(-8.2, 0.0, -0.6)     ## Mitte des Hauses in der Welt (build_garage.py: HC, HD0, HD1)
const OUTER := Vector2(9.0, 10.0)
const WALL := 0.2                            ## Außenwand
const INNER := Rect2(-4.3, -4.8, 8.6, 9.6)   ## lichte Fläche (x, z)
const THIN := 0.12                           ## Innenwand
const FLOOR := 0.1                           ## so hoch wie die Stufe vor der Haustür
const CEILING := 2.6
const EAVES := 5.2
const STEP := AABB(Vector3(-0.85, -0.3, 5.0), Vector3(1.7, 0.4, 0.84))   ## Stufe vor der Haustür (build_garage.py)

## Zimmer: lichte Flächen (x, z). guest: Doris' Gästezimmer, kids: Zimmer ihres Enkels
const ROOMS := {
	&"hall": Rect2(-1.1, -2.6, 2.2, 7.4),
	&"living": Rect2(-4.3, -0.3, 3.08, 5.1),
	&"kitchen": Rect2(1.22, 1.42, 3.08, 3.38),
	&"bath": Rect2(1.22, -0.9, 3.08, 2.2),
	&"guest": Rect2(-4.3, -4.8, 3.08, 4.38),
	&"kids": Rect2(1.22, -4.8, 3.08, 3.78),
}
## Lichtschalter und Fernfenster in dieser Reihenfolge (Bit im Zustand von HouseSync)
const LIT: Array[StringName] = [&"hall", &"living", &"kitchen", &"bath", &"guest", &"kids"]

## Innenwände: [Achse der Wand, Mitte quer dazu, von, bis]. „z“ läuft entlang z bei festem x.
const WALLS := [
	["z", -1.16, -4.8, 4.8], ["z", 1.16, -4.8, 4.8],
	["x", -0.36, -4.3, -1.22], ["x", 1.36, 1.22, 4.3], ["x", -0.96, 1.22, 4.3], ["x", -2.66, -1.1, 1.1],
]
## Öffnungen: Wand (Nummer in WALLS, -1 = Vorderwand), von, bis, Oberkante
const OPENINGS := {
	&"front": [-1, -0.7, 0.7, 2.15],
	&"living": [0, 1.3, 3.5, 2.3],
	&"guest": [0, -2.45, -1.2, 2.2],
	&"kitchen": [1, 1.75, 3.35, 2.3],
	&"kids": [1, -2.45, -1.2, 2.2],
	&"bath": [1, -0.5, 0.75, 2.2],
}
## Türen: Angel (x, z), Drehung zu und offen (Blatt zeigt von der Angel nach +X), Breite, Höhe.
## Reihenfolge = Bit im Zustand von HouseSync.
const DOORS: Array[Dictionary] = [
	{"id": &"front", "hinge": Vector2(-0.7, 4.83), "shut": 0.0, "open": 92.0, "size": Vector2(1.4, 2.05)},
	{"id": &"guest", "hinge": Vector2(-1.2, -1.2), "shut": 90.0, "open": 181.0, "size": Vector2(1.25, 2.1)},
	{"id": &"kids", "hinge": Vector2(1.2, -1.2), "shut": 90.0, "open": -1.0, "size": Vector2(1.25, 2.1)},
	{"id": &"bath", "hinge": Vector2(1.2, -0.5), "shut": -90.0, "open": 1.0, "size": Vector2(1.25, 2.1)},
]
const DORIS_DOOR := Vector3(0.0, 0.1, -2.6)  ## Tür zur Treppe, bleibt zu (Mitte unten, Blick in den Flur)

## Antworten durch die geschlossene Tür: [bis zu dieser Stunde, Sprüche]
const DORIS_SAYS := [
	[6.0, ["Doris is asleep. The cat is not.", "Upstairs, someone turns over. Loudly."]],
	[9.0, ["Doris: “One moment, dear, the kettle is on.”", "Doris: “Up already? Or still?”"]],
	[17.5, ["Doris: “Is that your rack humming or my hip?”", "Doris: “Equity is not rent, dear.”", "Doris: “Take a coat. It is always cold next to a server.”",
		"Doris: “Come in! No, not up here. In there, with the others.”"]],
	[22.4, ["Doris: “My show is on, dear. Ask me in the adverts.”", "Doris: “There is cake on your kitchen table.”"]],
	[24.0, ["Doris is asleep. The cat is not.", "Upstairs, someone turns over. Loudly."]],
]

## Betten: Mitte der Matratzenoberseite; das Kopfkissen liegt bei allen nach -Z.
const BEDS := [Vector3(-3.70, 0.62, -3.70), Vector3(-1.82, 0.62, -3.70), Vector3(1.82, 0.42, -3.70), Vector3(3.69, 0.56, -3.66)]
const BED_SIZE := Vector2(1.06, 1.96)        ## Liegefläche
## Hier steht, wer aus dem Bett steigt (Fußende)
const BED_EXITS := [Vector3(-3.2, 0.1, -1.95), Vector3(-2.05, 0.1, -1.95), Vector3(1.95, 0.1, -1.9), Vector3(3.0, 0.1, -1.95)]

## Möbel als Hindernisse: [Grundfläche (x, z), Unterkante, Oberkante]
const SOLIDS := {
	&"hall": [
		[Rect2(0.76, 3.45, 0.34, 1.08), 0.1, 0.56],     # Schuhbank
		[Rect2(0.82, 4.6, 0.2, 0.2), 0.1, 0.75],        # Schirmständer
		[Rect2(0.82, 0.9, 0.28, 0.7), 0.1, 0.92],       # Telefontisch
		[Rect2(-1.1, -0.78, 0.3, 0.46), 0.1, 2.2],      # Standuhr
	],
	&"living": [
		[Rect2(-3.75, 3.9, 2.1, 0.44), 0.1, 0.55],      # Sofa
		[Rect2(-3.75, 4.34, 2.1, 0.44), 0.1, 0.94],
		[Rect2(-3.75, 3.9, 0.24, 0.86), 0.1, 0.76],
		[Rect2(-1.89, 3.9, 0.24, 0.86), 0.1, 0.76],
		[Rect2(-4.18, 4.29, 0.32, 0.32), 0.1, 1.75],    # Stehlampe
		[Rect2(-1.6, 4.4, 0.36, 0.38), 0.1, 0.5],       # Plattenkiste
		[Rect2(-3.2, 2.5, 0.95, 0.6), 0.1, 0.54],       # Couchtisch
		[Rect2(-2.0, -0.28, 0.56, 0.52), 0.1, 0.98],    # Ofen
		[Rect2(-2.4, -0.26, 0.34, 0.34), 0.1, 0.5],     # Holzkorb
		[Rect2(-3.95, -0.3, 1.45, 0.42), 0.1, 1.15],    # Fernseher auf der Truhe
		[Rect2(-4.24, 0.5, 0.84, 0.84), 0.1, 0.55],     # Doris' Ohrensessel
		[Rect2(-4.24, 0.5, 0.26, 0.84), 0.1, 1.2],
		[Rect2(-4.3, 1.75, 0.34, 1.7), 0.1, 0.62],      # Regal unter dem Fenster
		[Rect2(-1.52, 0.36, 0.3, 0.78), 0.1, 1.95],     # Bücherregal
	],
	&"kitchen": [
		[Rect2(1.75, 4.2, 2.55, 0.6), 0.1, 0.94],       # Zeile unter dem Fenster
		[Rect2(3.7, 2.2, 0.6, 2.0), 0.1, 0.94],         # Zeile an der rechten Wand
		[Rect2(3.64, 1.44, 0.66, 0.7), 0.1, 1.85],      # Kühlschrank
		[Rect2(3.96, 2.2, 0.34, 2.6), 1.5, 2.25],       # Hängeschränke
		[Rect2(2.1, 1.42, 1.15, 0.52), 0.1, 0.86],      # Frühstückstisch
		[Rect2(2.18, 2.0, 0.34, 0.34), 0.1, 0.56], [Rect2(2.83, 2.0, 0.34, 0.34), 0.1, 0.56],
		[Rect2(1.26, 4.36, 0.4, 0.4), 0.1, 0.7],        # Altpapier
	],
	&"bath": [
		[Rect2(3.48, -0.88, 0.8, 2.14), 0.1, 0.7],      # Wanne
		[Rect2(2.75, -0.88, 0.44, 0.68), 0.1, 0.55], [Rect2(2.75, -0.88, 0.44, 0.22), 0.1, 0.95],
		[Rect2(1.95, 0.86, 0.72, 0.42), 0.1, 0.94],     # Waschtisch
		[Rect2(2.8, 0.76, 0.58, 0.52), 0.1, 0.95],      # Waschmaschine
	],
	&"guest": [
		[Rect2(-4.28, -4.78, 1.16, 2.12), 0.1, 0.62], [Rect2(-4.28, -4.8, 1.16, 0.08), 0.1, 1.25],
		[Rect2(-2.40, -4.78, 1.16, 2.12), 0.1, 0.62], [Rect2(-2.40, -4.8, 1.16, 0.08), 0.1, 0.94],
		[Rect2(-3.01, -4.78, 0.5, 0.42), 0.1, 0.62],    # Nachttisch
		[Rect2(-4.28, -1.02, 1.3, 0.58), 0.1, 2.15],    # Kleiderschrank
		[Rect2(-4.26, -2.2, 0.4, 0.66), 0.1, 0.5],      # Koffer
	],
	&"kids": [
		[Rect2(1.24, -4.78, 1.16, 2.12), 0.1, 0.42],    # Palettenbett
		[Rect2(3.10, -4.78, 1.18, 2.24), 0.1, 0.56],    # Rennwagenbett
		[Rect2(2.51, -4.78, 0.46, 0.42), 0.1, 0.52],    # Kiste dazwischen
		[Rect2(2.75, -1.38, 1.5, 0.34), 0.1, 0.95],     # Spielzeugregal
	],
}

## Lampen: Zimmer → [Ort, Helligkeit, Reichweite]
const LAMPS := {
	&"hall": [Vector3(0.0, 2.2, 1.2), 1.15, 5.6],
	&"living": [Vector3(-2.76, 2.1, 1.58), 1.6, 5.6],
	&"kitchen": [Vector3(2.55, 2.1, 2.95), 1.5, 5.0],
	&"bath": [Vector3(2.35, 2.3, 0.2), 1.25, 3.8],
	&"guest": [Vector3(-2.76, 2.1, -2.4), 1.15, 5.0],
	&"kids": [Vector3(2.76, 2.2, -2.9), 1.15, 5.0],
}
## Glas des Spiegelschranks im Bad, einen Hauch vor dem gemalten; blickt nach −Z ins Zimmer
const BATH_MIRROR := Vector3(2.31, FLOOR + 1.47, 1.2035)
const BATH_MIRROR_SIZE := Vector2(0.57, 0.45)
## Schalter: Zimmer → [Ort an der Wand, Drehung (Blick in den Raum)]
const SWITCHES := {
	&"hall": [Vector3(0.93, 1.25, 4.8), 180.0],
	&"living": [Vector3(-1.22, 1.25, 3.72), -90.0],
	&"kitchen": [Vector3(1.22, 1.25, 3.6), 90.0],
	&"bath": [Vector3(1.22, 1.25, 0.98), 90.0],
	&"guest": [Vector3(-1.22, 1.25, -2.62), -90.0],
	&"kids": [Vector3(1.22, 1.25, -2.62), 90.0],
}
## Fenster im Erdgeschoss: [Drehung, Abstand von der Mitte, Mitte, Unterkante, Breite, Höhe, Zimmer]
const WINDOWS := [
	[0.0, 5.0, -2.6, 0.95, 1.3, 1.3, &"living"], [0.0, 5.0, 2.4, 0.95, 1.3, 1.3, &"kitchen"],
	[PI, 5.0, -2.4, 0.95, 1.2, 1.3, &"kids"], [PI, 5.0, 2.4, 0.95, 1.2, 1.3, &"guest"],
	[-PI * 0.5, 4.5, -2.6, 0.95, 1.2, 1.3, &"guest"], [-PI * 0.5, 4.5, 2.6, 0.95, 1.2, 1.3, &"living"],
]
## Startpunkte zum Umsehen, für --spawn: [Ort, Blickrichtung in Grad]
const VIEWS := {
	&"hall": [Vector3(0.0, 0.1, 4.2), 0.0],
	&"living": [Vector3(-1.85, 0.1, 1.6), 62.0],
	&"kitchen": [Vector3(1.8, 0.1, 3.1), -80.0],
	&"bath": [Vector3(1.85, 0.1, 0.15), -90.0],
	&"guest": [Vector3(-1.9, 0.1, -1.75), 40.0],
	&"kids": [Vector3(1.95, 0.1, -1.75), -40.0],
}
const SIGHT := 26.0                          ## bis hier zeigen die Fenster das echte Zimmer (m)


## Was der Spiegel im Bad sieht: das Zimmer und die Öffnung seiner Tür (für MirrorRoom).
static func bath_view() -> Array[AABB]:
	var hole: Array = OPENINGS[&"bath"]
	return [_box(ROOMS[&"bath"], FLOOR, CEILING),
			_box(Rect2(WALLS[hole[0]][1] - THIN * 0.5, hole[1], THIN, hole[2] - hole[1]), FLOOR, hole[3])]


## Wandstücke mit den Öffnungen: Mitte und Größe je Quader (Türen und Bögen bleiben frei).
static func wall_boxes() -> Array[AABB]:
	var out: Array[AABB] = []
	var half := OUTER * 0.5
	# Außen: hinten, links, rechts am Stück, vorn mit der Haustür
	out.append(_box(Rect2(-half.x, -half.y, OUTER.x, WALL), 0.0, CEILING))
	for s: float in [-1.0, 1.0]:
		out.append(_box(Rect2(half.x * s - (WALL if s > 0.0 else 0.0), -half.y, WALL, OUTER.y), 0.0, CEILING))
	_row(out, "x", half.y - WALL * 0.5, WALL, -half.x, half.x, _openings_of(-1))
	for i in WALLS.size():
		var w: Array = WALLS[i]
		_row(out, w[0], w[1], THIN, w[2], w[3], _openings_of(i))
	return out


static func _openings_of(wall: int) -> Array:
	var list := OPENINGS.values().filter(func(o: Array) -> bool: return o[0] == wall)
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	return list


static func _row(out: Array[AABB], axis: String, at: float, thick: float, from: float, to: float, holes: Array) -> void:
	var a := from
	for h: Array in holes:
		out.append(_piece(axis, at, thick, a, h[1], 0.0))
		out.append(_piece(axis, at, thick, h[1], h[2], h[3]))      # Sturz
		a = h[2]
	out.append(_piece(axis, at, thick, a, to, 0.0))


static func _piece(axis: String, at: float, thick: float, a: float, b: float, y0: float) -> AABB:
	var r := Rect2(a, at - thick * 0.5, b - a, thick) if axis == "x" else Rect2(at - thick * 0.5, a, thick, b - a)
	return _box(r, y0, CEILING)


static func _box(r: Rect2, y0: float, y1: float) -> AABB:
	return AABB(Vector3(r.position.x, y0, r.position.y), Vector3(r.size.x, y1 - y0, r.size.y))


## Alle Möbel als Quader.
static func furniture() -> Array[AABB]:
	var out: Array[AABB] = []
	for room: StringName in SOLIDS:
		for s: Array in SOLIDS[room]:
			out.append(_box(s[0], s[1], s[2]))
	return out


## Zimmer an einer Stelle; &"" in Wänden, Türen, Doris' Treppenhaus und draußen.
static func room_at(p: Vector3) -> StringName:
	for id: StringName in ROOMS:
		if (ROOMS[id] as Rect2).has_point(Vector2(p.x, p.z)) and p.y > FLOOR - 0.5 and p.y < CEILING:
			return id
	return &""


static func is_inside(p: Vector3, margin := 0.0) -> bool:
	return INNER.grow(margin).has_point(Vector2(p.x, p.z)) and p.y > -0.5 and p.y < CEILING + 0.2


## Sieht man von hier (Koordinaten des Hauses) in ein Zimmer im Erdgeschoss? Sonst wird innen nichts
## gezeichnet, und vor den Fenstern stehen die flachen Zimmer. Zur Garage hin gibt es kein Fenster.
static func sees(cam: Vector3, far := SIGHT) -> bool:
	if is_inside(cam, WALL):
		return true
	if Vector2(cam.x, cam.z).length() > far or cam.y > 12.0:
		return false
	return cam.z > OUTER.y * 0.5 or cam.z < -OUTER.y * 0.5 or cam.x < -OUTER.x * 0.5


## Brennt bei Doris im Treppenhaus Licht? Sie steht um sechs auf und geht um 22:24 Uhr ins Bett
## (Stories.DORIS.day).
static func doris_light(hours: float) -> bool:
	var day: Array = Stories.DORIS.day
	return hours >= day[0] and hours < 7.8 or hours >= 17.5 and hours < day[3]


static func doris_awake(hours: float) -> bool:
	var day: Array = Stories.DORIS.day
	return hours >= day[0] and hours < day[3]


## Was Doris auf ein Klopfen antwortet; n wählt unter den Sprüchen dieser Tageszeit.
static func doris_reply(hours: float, n: int) -> String:
	var lines: Array = DORIS_SAYS[-1][1]
	for part: Array in DORIS_SAYS:
		if hours < part[0]:
			lines = part[1]
			break
	return lines[posmod(n, lines.size())]


static func world_transform() -> Transform3D:
	return Transform3D(Basis(), ORIGIN)


## Bettplätze in Weltkoordinaten: Mitte der Matratzenoberseite, -Z zeigt zum Kopfkissen.
static func beds() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for b: Vector3 in BEDS:
		out.append(Transform3D(Basis(), ORIGIN + b))
	return out


## Platz am Fußende eines Bettes in Weltkoordinaten, Blick zur Zimmertür.
static func bed_exit(i: int) -> Transform3D:
	var at: Vector3 = BED_EXITS[i]
	var to := Vector3(-1.2 if at.x < 0.0 else 1.2, 0.0, -1.82) - at
	return Transform3D(Basis(Vector3.UP, atan2(-to.x, -to.z)), ORIGIN + at)


## --spawn für ein Zimmer: Ort in der Welt und Blickrichtung in Grad.
static func view(room: StringName) -> Vector4:
	var v: Array = VIEWS[room]
	var at: Vector3 = ORIGIN + v[0]
	return Vector4(at.x, at.y, at.z, v[1])
