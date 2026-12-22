class_name BacksPlan
extends RefCounted
## Was an den Rückseiten von Halle, Händler und Casino steht und hängt, ohne Nodes und damit testbar.
##
## Jede Wand hat ihren eigenen Maßstab aus Sicht von jemandem, der davorsteht: r = nach rechts, y = über dem
## Boden, o = von der Wand weg. Alles hängt an den Maßen der Gebäude, nichts an festen Weltkoordinaten.

const FILE := "backs.glb"
const FILES := {&"MeetChair": "hall_decor.glb", &"cat_loaf": "stories.glb"}

const SHOP_BACK := 4.0 + 9.0     ## Front des Händlers (world/shop.gd) + Shop.BUILDING.z
const RIB := 0.055               ## so weit stehen die Rippen des Trapezblechs an der Halle vor
const WAY := 1.2                 ## so breit bleibt der Weg vor allem, was hier steht
const DOOR_REACH := 1.5

const RED := Color("c8483c")
const NAVY := Color("38406e")
const INK := Color("3b3a4a")
const CREAM := Color("fff4e0")
const YELLOW := Color("f2b83c")
const TEAL := Color("3f8f92")
const GREEN := Color("3f8a5f")
const PALE := Color("e9e4d6")

## Wand → [Ort des Gebäudes, Fußpunkt im Gebäude, Richtung von der Wand weg, Gebäude]
static var WALLS := {
	&"hall_back": [TownPlan.HALL, Vector3(0, 0, -Hall.INNER.z * 0.5 - Hall.WALL), Vector3.FORWARD, &"hall"],
	&"hall_west": [TownPlan.HALL, Vector3(-Hall.INNER.x * 0.5 - Hall.WALL, 0, 0), Vector3.LEFT, &"hall"],
	&"shop_back": [TownPlan.SHOP, Vector3(0, 0, SHOP_BACK), Vector3.BACK, &"shop"],
	&"shop_west": [TownPlan.SHOP, Vector3(-Shop.BUILDING.x * 0.5, 0, 0), Vector3.LEFT, &"shop"],
	&"casino_back": [TownPlan.CASINO, Vector3(0, 0, Casino.DEPTH), Vector3.BACK, &"casino"],
	&"casino_west": [TownPlan.CASINO, Vector3(-Casino.HALF, 0, 0), Vector3.LEFT, &"casino"],
}

## Türen, Tore und der Müllcontainer: davor bleiben DOOR_REACH Meter frei. Wand → [von r, bis r]
const DOORS := {
	&"shop_back": [Vector2(-3.54, -0.66), Vector2(1.08, 2.32), Vector2(3.41, 4.99)],
	&"casino_back": [Vector2(-5.24, -3.96)],
}

## Wand → [Modell, r, o, y, Drehung in Grad, Größe, Farbe]
const PIECES := {
	&"hall_back": [
		[&"ac_twin", -6.35, RIB, 2.45], [&"ac_twin", -4.10, RIB, 2.45], [&"cool_tray", -4.95, RIB, 1.95], [&"drip_bucket", -6.05, 0.10, 0.0],
		[&"vent_grille", -4.35, RIB, 0.50], [&"cat_loaf", -4.15, 0.42, 0.0, 14.0, 1.25, Color("e0a25c")], [&"exhaust_shaft", -1.55, RIB, 0.0],
		[&"roof_ladder", 0.35, RIB, 0.0],
		[&"meet_canopy", 4.40, RIB, 0.0], [&"bulkhead", 4.40, RIB, 2.24], [&"reel_table", 4.45, 0.76, 0.0, 12.0],
		[&"MeetChair", 3.52, 0.66, 0.0, -28.0, 1.0, Color("d9694f")], [&"MeetChair", 5.38, 0.70, 0.0, 24.0, 1.0, Color("5f8f6b")],
		[&"ash_stand", 6.55, 0.46, 0.0],
	],
	&"hall_west": [
		[&"dock", -3.30, RIB, 0.0], [&"bulkhead", -0.55, RIB, 2.85], [&"ghost_sign", 2.60, RIB, 2.12],
		[&"gpu_pallet", 1.75, 0.66, 0.0, 3.0], [&"gpu_pallet_tarp", 3.30, 0.70, 0.0, -4.0],
	],
	&"shop_back": [[&"baler", -4.76, 0.08, 0.0]],
	&"shop_west": [
		[&"return_shelf", 8.62, 0.08, 0.0], [&"bale", 10.95, 0.72, 0.0, 2.0], [&"bale", 11.00, 0.70, 0.75, -5.0], [&"bale", 12.22, 0.80, 0.0, -7.0],
	],
	&"casino_back": [
		[&"gooseneck", -4.60, 0.0, 2.86], [&"staff_bell", -3.70, 0.0, 1.42], [&"loser_bin", -2.55, 0.70, 0.0, 4.0], [&"neon_exit", -1.69, 0.0, 3.02],
		[&"kitchen_vent", 0.32, 0.0, 2.30], [&"slot_gutted", 1.85, 0.12, 0.0, -5.0], [&"slot_tilted", 3.48, 0.16, 0.0, 6.0], [&"luck_crate", 4.98, 0.86, 0.0, -9.0],
	],
	&"casino_west": [[&"saint_mural", 6.92, 0.0, 0.46]],
}

## Tafeln: Wand → [Modell, r, o, y, Farbe, Zeilen]; eine Zeile ist [Text, y, Schrifthöhe, Farbe]
const BOARDS := {
	&"hall_back": [
		[&"board_long", 4.40, RIB, 1.78, NAVY, [["STAND-UP MEETING ONLY", 0.0, 0.20, CREAM]]],
		[&"pivot_board", 1.95, RIB, 1.72, GREEN, [["DAYS SINCE\nLAST PIVOT", 0.225, 0.135, CREAM]]],
		[&"board_small", -4.35, RIB, 1.50, CREAM, [["DAEMON", 0.065, 0.135, INK], ["DO NOT KILL", -0.065, 0.10, RED]]],
		[&"board_small", -5.45, RIB, 1.36, TEAL, [["LIQUID", 0.062, 0.13, CREAM], ["COOLING", -0.062, 0.13, CREAM]]],
		[&"board_small", -1.55, RIB + 0.804, 2.08, YELLOW, [["HOT AIR", 0.055, 0.15, INK], ["PITCH DECK ROOM", -0.075, 0.075, INK]]],
		[&"board_small", 6.62, RIB, 1.55, RED, [["SMOKE TESTS", 0.05, 0.10, CREAM], ["ONLY", -0.065, 0.12, CREAM]]],
	],
	&"hall_west": [
		[&"board", -1.10, RIB, 2.12, YELLOW, [["DOCK 404", 0.09, 0.22, INK], ["TRUCK NOT FOUND", -0.12, 0.11, INK]]],
		[&"board", 5.05, RIB, 1.90, CREAM, [["EMPTY", 0.10, 0.22, RED], ["DO NOT TELL INVESTORS", -0.12, 0.085, INK]]],
	],
	&"shop_back": [
		[&"board", 4.20, 0.0, 2.42, CREAM, [["NO CORE", 0.10, 0.20, RED], ["DUMPING", -0.10, 0.20, RED]]],
		[&"board_small", 2.72, 0.0, 1.55, NAVY, [["KNOCK. THEN", 0.06, 0.09, CREAM], ["WAIT FOR ACK", -0.06, 0.09, YELLOW]]],
	],
	&"casino_back": [
		[&"board_small", -3.64, 0.0, 1.95, NAVY, [["RING", 0.06, 0.14, YELLOW], ["FOR DEALER", -0.07, 0.09, CREAM]]],
		[&"board", 3.44, 0.0, 1.62, NAVY, [["OUT OF LUCK", 0.09, 0.17, YELLOW], ["TRY ANOTHER SEED", -0.115, 0.10, CREAM]]],
		[&"board", 0.36, 0.0, 1.06, GREEN, [["TODAY'S SPECIAL", 0.13, 0.095, YELLOW], ["SUNK COST\nSTEW", -0.06, 0.135, CREAM]]],
	],
}
## Breite, die der Schrift darauf bleibt
const BOARD_WIDTH := {&"board_long": 1.54, &"board": 0.83, &"board_small": 0.46, &"pivot_board": 1.0}
const FACE := 0.045              ## Schrift vor der Rückseite einer Tafel

## Feste Schrift auf den Modellen: [Text, x, y, z, Schrifthöhe, größte Breite, Farbe, Neigung nach hinten (-: nach vorn) in Grad]
const TEXTS := {
	&"ac_twin": [["COLD START 9000", 0.0, 0.145, 0.694, 0.075, 1.6, CREAM]],
	&"roof_ladder": [["THE CLOUD", 0.0, 1.50, 0.425, 0.12, 0.46, INK], ["NO ACCESS\nWITHOUT VPN", 0.0, 1.22, 0.425, 0.085, 0.46, RED]],
	&"pivot_board": [["0", 0.0, -0.145, 0.092, 0.42, 0.4, RED]],
	&"ghost_sign": [["EST. 2021 · CLOSED 2021", 0.0, 0.155, 0.055, 0.13, 2.4, Color("7a7690")]],
	&"baler": [["LOSSY COMPRESSION", 0.0, 2.31, 0.957, 0.17, 1.56, YELLOW]],
	&"return_shelf": [["RETURNS", -0.40, 1.985, 0.672, 0.24, 0.85, CREAM], ["(IT WAS DNS)", 0.44, 1.985, 0.672, 0.13, 0.66, YELLOW]],
	&"loser_bin": [["LOSING\nTICKETS ONLY", 0.0, 0.60, 0.322, 0.08, 0.36, RED, -6.7]],
	&"neon_exit": [["EXIT STRATEGY", 0.0, 0.0, 0.130, 0.34, 1.95, Color("ffd9ea")]],
	&"luck_crate": [["LUCK", 0.0, 0.37, 0.340, 0.22, 0.7, RED], ["(REFURBISHED)", 0.0, 0.195, 0.340, 0.12, 0.7, INK]],
	&"saint_mural": [["SAINT RUNWAY", 0.0, 0.305, 0.055, 0.155, 1.6, Color("8c3a34")], ["PATRON OF SERIES A", 0.0, 0.175, 0.055, 0.10, 1.6, NAVY]],
}
## Leuchtende Schrift
const GLOWING: Array[StringName] = [&"neon_exit"]

## Kollision und Grundfläche: Modell → [Mitte, Maße] in den Maßen des Modells (x rechts, y hoch, z nach vorn)
const SOLIDS := {
	&"exhaust_shaft": [[Vector3(0, 3.6, 0.43), Vector3(0.80, 5.6, 0.86)]],
	&"roof_ladder": [[Vector3(0, 3.2, 0.21), Vector3(0.62, 5.8, 0.42)]],
	&"reel_table": [[Vector3(0, 0.33, 0), Vector3(0.90, 0.66, 0.90)]],
	&"MeetChair": [[Vector3(0, 0.4, 0), Vector3(0.44, 0.8, 0.44)]],
	&"ash_stand": [[Vector3(0, 0.42, 0), Vector3(0.36, 0.84, 0.36)]],
	&"meet_canopy": [[Vector3(-1.34, 1.15, 1.13), Vector3(0.10, 2.3, 0.10)], [Vector3(1.34, 1.15, 1.13), Vector3(0.10, 2.3, 0.10)],
		[Vector3(0, 2.49, 0.65), Vector3(2.88, 0.20, 1.30)]],
	&"dock": [[Vector3(0, 1.85, 0.17), Vector3(2.96, 2.70, 0.34)], [Vector3(-1.42, 0.10, 0.77), Vector3(0.12, 0.24, 0.92)],
		[Vector3(1.42, 0.10, 0.77), Vector3(0.12, 0.24, 0.92)]],
	&"gpu_pallet": [[Vector3(0, 0.62, 0), Vector3(1.22, 1.24, 0.82)]],
	&"gpu_pallet_tarp": [[Vector3(0, 0.74, 0), Vector3(1.32, 1.48, 0.92)]],
	&"baler": [[Vector3(0, 1.45, 0.48), Vector3(1.72, 2.90, 0.96)]],
	&"bale": [[Vector3(0, 0.37, 0), Vector3(1.12, 0.74, 0.76)]],
	&"return_shelf": [[Vector3(0, 1.10, 0.32), Vector3(2.48, 2.20, 0.64)]],
	&"loser_bin": [[Vector3(0, 0.55, 0), Vector3(0.66, 1.10, 0.76)]],
	&"slot_gutted": [[Vector3(0, 0.83, 0.32), Vector3(0.74, 1.66, 0.64)]],
	&"slot_tilted": [[Vector3(0, 0.38, 0.32), Vector3(1.66, 0.76, 0.64)]],
	&"luck_crate": [[Vector3(0, 0.27, -0.06), Vector3(1.05, 0.54, 0.80)]],
}

## Nachtlampen: Wand → [r, o, y, Farbe]; höchstens zwei je Gebäude, der Händler hat seine schon
const LAMPS := {
	&"hall_back": [4.40, 0.16, 2.20, PorchLights.COLOR],
	&"hall_west": [-0.55, 0.16, 2.80, PorchLights.COLOR],
	&"casino_back": [-4.60, 0.40, 2.62, PorchLights.COLOR],
}
const NEON := [&"casino_back", -1.69, 0.30, 2.75, Color("ff6fae")]

var items: Array[Dictionary] = []    ## {"file", "model", "xf", "tint", "wall", "site"}
var texts: Array[Dictionary] = []    ## {"text", "xf", "height", "width", "color", "glow", "site"}
var solids: Array[Dictionary] = []   ## {"xf", "size", "model", "wall"}


func _init(spots: DecorSpots) -> void:
	for wall: StringName in PIECES:
		for p: Array in PIECES[wall]:
			_add(spots, wall, p[0], p[1], p[2], p[3], p[4] if p.size() > 4 else 0.0, p[5] if p.size() > 5 else 1.0, p[6] if p.size() > 6 else Color.WHITE)
	for wall: StringName in BOARDS:
		for b: Array in BOARDS[wall]:
			var xf := _add(spots, wall, b[0], b[1], b[2], b[3], 0.0, 1.0, b[4])
			for line: Array in b[5]:
				_write(wall, xf, [line[0], 0.0, line[1], FACE, line[2], float(BOARD_WIDTH[b[0]]), line[3]], false)


func _add(spots: DecorSpots, wall: StringName, model: StringName, r: float, o: float, y: float, turn: float, size: float, tint: Color) -> Transform3D:
	var xf := at(spots.layout, wall, r, o, y) * Transform3D(Basis(Vector3.UP, deg_to_rad(turn)).scaled(Vector3.ONE * size), Vector3.ZERO)
	items.append({"file": FILES.get(model, FILE), "model": model, "xf": xf, "tint": tint, "wall": wall, "site": WALLS[wall][3]})
	for s: Array in SOLIDS.get(model, []):
		solids.append({"xf": xf * Transform3D(Basis(), seen(s[0])), "size": s[1], "model": model, "wall": wall})
	for t: Array in TEXTS.get(model, []):
		_write(wall, xf, t, model in GLOWING)
	return xf


func _write(wall: StringName, xf: Transform3D, t: Array, glow: bool) -> void:
	# Label3D liest man von +Z aus, das Modell schaut nach -Z
	var face := Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -deg_to_rad(t[7] if t.size() > 7 else 0.0))
	texts.append({"text": t[0], "xf": xf * Transform3D(face, seen(Vector3(t[1], t[2], t[3]))), "height": t[4], "width": t[5],
		"color": t[6], "glow": glow, "site": WALLS[wall][3]})


## Punkt aus Sicht des Betrachters → Punkt im Modell (vorn = -Z).
static func seen(p: Vector3) -> Vector3:
	return Vector3(-p.x, p.y, -p.z)


## Lage an einer Wand; die Vorderseite (-Z) schaut von der Wand weg.
static func at(layout: ValleyLayout, wall: StringName, r: float, o: float, y: float) -> Transform3D:
	var w: Array = WALLS[wall]
	var out: Vector3 = w[2]
	var right := (-out).cross(Vector3.UP)
	var foot: Vector3 = (w[0] as Vector3) + (w[1] as Vector3)
	foot.y = layout.height(foot.x, foot.z)
	return Transform3D(Basis(-right, Vector3.UP, -out), foot + right * r + out * o + Vector3.UP * y)


## Punkt der Welt → (r, y über dem Boden, o) in den Maßen einer Wand.
static func on_wall(layout: ValleyLayout, wall: StringName, p: Vector3) -> Vector3:
	var q := at(layout, wall, 0.0, 0.0, 0.0).affine_inverse() * p
	return Vector3(-q.x, q.y, -q.z)


## Grundflächen von allem, was bis auf Kopfhöhe im Weg steht: {"model", "wall", "rect"} (x = r, y = o).
func footprints(layout: ValleyLayout) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for s in solids:
		var half: Vector3 = s.size * 0.5
		var rect := Rect2()
		var low := INF
		for i in 8:
			var corner := Vector3(half.x if i & 1 else -half.x, half.y if i & 2 else -half.y, half.z if i & 4 else -half.z)
			var q := on_wall(layout, s.wall, s.xf * corner)
			low = minf(low, q.y)
			rect = Rect2(q.x, q.z, 0, 0) if i == 0 else rect.expand(Vector2(q.x, q.z))
		if low < 2.0:
			list.append({"model": s.model, "wall": s.wall, "rect": rect})
	return list
