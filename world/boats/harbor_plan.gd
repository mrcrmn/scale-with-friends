class_name HarborPlan
## Wo was an den drei Anlegestellen steht, ohne Nodes: Stege, Schilder, Lampen, Kleinkram, Kollision, Leitern
## und die Liegeplätze der fahrbaren Boote. Gezeichnet wird es von Harbor, die Teile kommen aus
## assets/models/boats/docks.glb (Maße dort, Ursprung der Stegteile = Oberkante des Belags).
##
## Alle Maße in Metern und Weltkoordinaten. Eine Drehung (yaw) von 0 schaut nach Norden (−Z),
## WEST, SOUTH und EAST entsprechend.

const FILE := "boats/docks.glb"
const LEVEL := ValleyLayout.WATER_LEVEL
const LCD := Color("9ff0d4")     ## Schrift auf Anzeigen, leuchtet
const DECK := LEVEL + 0.46                     ## Belag der Stege
const WEST := PI * 0.5
const SOUTH := PI
const EAST := -PI * 0.5

const MARINA := Vector2(634, 634.15)           ## oberes Ende der Gangway an der Kaikante
const QUAY := 1.44                             ## Oberkante der Kaimauer
const YARD := 1.0                              ## Höhe der Hafenfläche
const LAKE := Vector2(336.2, 376)              ## Rampe des Seestegs
const RIVER := Vector2(12, 329.2)              ## Rampe am Fluss
const MOLE := 1.55                             ## Oberkante der Mole

## Diese Flächen an Land gehören den Anlegestellen: Natur und Deko halten sie frei.
const LAND: Array[Rect2] = [Rect2(623, 634, 19, 30), Rect2(332.5, 369, 8, 13), Rect2(6, 323.5, 13, 9)]

## Wo ein Boot seine Leinen hat (im Boot): Bug, Heck
const CLEATS := {
	&"dinghy": [Vector3(0, 0.52, -1.72), Vector3(0.62, 0.42, 1.35)],
	&"workboat": [Vector3(0, 1.08, -3.10), Vector3(1.05, 0.95, 3.05)],
	&"pedalo": [Vector3(0, 0.35, -1.55), Vector3(0.75, 0.30, 1.45)],
}


static func at(x: float, y: float, z: float, yaw := 0.0, pitch := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch), Vector3(x, y, z))


## Ist hier genug Wasser für ein Boot, oder liegt es wenigstens am Ufer?
static func floats_at(valley: ValleyLayout, p: Vector3) -> bool:
	return absf(p.y - LEVEL) < 2.5 and valley.water_weight(p.x, p.z) > 0.0 and valley.height(p.x, p.z) < LEVEL + 0.6


## Platz neben der Fundkiste.
static func lost_spot() -> Transform3D:
	return at(630.6, YARD, 648.6)


## Liegeplätze: {boat, xf, dock, title (Name am Rumpf), paint (Farben je Material), ties (Klampen am Steg)}.
static func berths() -> Array[Dictionary]:
	var y := LEVEL + 0.05
	return [
		{"boat": &"dinghy", "dock": &"marina", "title": "BUBBLE", "paint": {}, "xf": at(629.2, y, 617.55, WEST),
			"ties": [Vector3(627.4, DECK + 0.1, 618.62), Vector3(631.4, DECK + 0.1, 618.62)]},
		{"boat": &"workboat", "dock": &"marina", "title": "LOAD BALANCER", "paint": {}, "xf": at(636.85, y, 611.4),
			"ties": [Vector3(635.07, DECK + 0.1, 607.7), Vector3(635.07, DECK + 0.1, 614.3)]},
		{"boat": &"pedalo", "dock": &"marina", "title": "PRE-REVENUE", "paint": {}, "xf": at(629.4, y, 608.95, WEST),
			"ties": [Vector3(627.2, DECK + 0.1, 610.12), Vector3(631.6, DECK + 0.1, 610.12)]},
		{"boat": &"pedalo", "dock": &"lake_pier", "title": "PIVOT", "paint": {"boat_hull": Color("5cbdc9"), "boat_mane_a": Color("f2c24c")}, "xf": at(351.5, y, 378.6, EAST),
			"ties": [Vector3(353.6, DECK + 0.08, 377.0), Vector3(349.4, DECK + 0.08, 377.0)]},
		{"boat": &"dinghy", "dock": &"lake_pier", "title": "SERIES A", "paint": {"boat_hull": Color("4d86c4"), "boat_cowl": Color("8c3b46")}, "xf": at(352.2, y, 373.75, EAST),
			"ties": [Vector3(354.4, DECK + 0.08, 375.0), Vector3(350.0, DECK + 0.08, 375.0)]},
		{"boat": &"dinghy", "dock": &"landing", "title": "HOTFIX", "paint": {"boat_hull": Color("e9b23c"), "boat_cowl": Color("2f6d5d")}, "xf": at(12.2, y, 340.95, WEST),
			"ties": [Vector3(10.0, DECK + 0.08, 339.6), Vector3(14.4, DECK + 0.08, 339.6)]},
	]


## Eine Anlegestelle: {id, name, pin (Vector2), mid, parts, solids, lamps, posts, ladders, texts, wear, live}.
## height: func(x, z) -> Höhe des Geländes, für alles, was an Land steht.
static func docks(height: Callable) -> Array[Dictionary]:
	return [_marina(), _lake(height), _river(height)]


static func _dock(id: StringName, title: String, pin: Vector2, mid: Vector3) -> Dictionary:
	return {"id": id, "name": title, "pin": pin, "mid": mid, "parts": [], "solids": [], "lamps": [], "posts": [], "ladders": [], "texts": [], "wear": [], "live": [], "rods": Transform3D(), "market": Transform3D()}


## Angelplatz: Rutenständer und Preistafel, daneben die Fischkiste unter der Federwaage. Die beiden Modelle samt
## Kollision (auch die der Kiste) stellt FishingSync auf, hier stehen nur die Plätze.
static func _fishing(d: Dictionary, rods: Transform3D, market: Transform3D) -> void:
	d.rods = rods
	d.market = market
	_put(d, &"FishBox", market * Transform3D(Basis(Vector3.UP, 0.1), Vector3(0.78, 0, 0.02)))


static func _put(d: Dictionary, model: StringName, xf: Transform3D, solid := Vector3.ZERO, center := Vector3.ZERO) -> void:
	d.parts.append({"file": FILE, "model": model, "xf": xf, "tint": Color.WHITE})
	if solid != Vector3.ZERO:
		d.solids.append([xf * Transform3D(Basis(), center if center != Vector3.ZERO else Vector3(0, solid.y * 0.5, 0)), solid])


static func _lamp(d: Dictionary, x: float, z: float) -> void:
	var xf := at(x, DECK, z)
	_put(d, &"DockLamp", xf, Vector3(0.14, 0.85, 0.14))
	d.lamps.append(xf)


static func _post(d: Dictionary, xf: Transform3D) -> void:
	_put(d, &"Post", xf, Vector3(0.16, 3.2, 0.16))
	d.posts.append(xf)


## Schild mit bis zu drei Zeilen: [Text, Schrifthöhe m, Farbe]
static func _sign(d: Dictionary, big: bool, xf: Transform3D, lines: Array) -> void:
	_put(d, &"SignBig" if big else &"SignSmall", xf, Vector3(2.1, 1.9, 0.14) if big else Vector3(0.7, 1.4, 0.10))
	var y := 1.42 if big else 1.10
	var z := -0.104 if big else -0.074
	var wide := 1.84 if big else 0.66
	var sum := 0.0
	for l: Array in lines:
		sum += float(l[1]) * 1.32
	y += sum * 0.5
	for l: Array in lines:
		y -= float(l[1]) * 0.66
		d.texts.append({"xf": xf * Transform3D(Basis(Vector3.UP, PI), Vector3(0, y, z)), "text": l[0], "height": l[1], "color": l[2], "width": wide})
		y -= float(l[1]) * 0.66


# --- „Moor's Law Marina“ im Hafen ---------------------------------------------------------------

static func _marina() -> Dictionary:
	var d := _dock(&"marina", "Moor's Law Marina", Vector2(634, 656), Vector3(631, 0, 616))
	var x := MARINA.x
	# Gangway vom Kai hinunter
	var long := 9.6
	var fall := QUAY + 0.03 - (DECK + 0.03)
	var pitch := -asin(fall / long)
	var top := at(x, QUAY + 0.03, MARINA.y, 0.0, pitch)
	_put(d, &"Gangway", top)
	d.solids.append([top * Transform3D(Basis(), Vector3(0, -0.10, -long * 0.5)), Vector3(1.40, 0.2, long)])
	for s: float in [-1.0, 1.0]:
		d.solids.append([top * Transform3D(Basis(), Vector3(s * 0.72, 0.5, -long * 0.5)), Vector3(0.06, 1.0, long - 0.1)])
	# Von der Hafenfläche auf die Kaimauer: flache Rampe aus Riffelblech, darüber der Weg zur Gangway
	d.solids.append([at(x, 1.34, 635.6), Vector3(3.0, 0.2, 3.1)])
	d.solids.append([at(x, 1.12, 638.45, 0.0, 0.176), Vector3(3.0, 0.2, 2.9)])
	d.live.append({"kind": &"plate", "xf": at(x, 1.13, 638.45, 0.0, 0.176), "size": Vector3(2.4, 0.2, 2.86)})
	# Hauptsteg nach Norden, drei Fingerstege nach Westen
	for k in 5:
		_put(d, &"Ponton", at(x, DECK, 622.0 - 6.0 * k), Vector3(2.4, 0.9, 6.0), Vector3(0, -0.45, 0))
	for z: float in [619.0, 610.5, 601.0]:
		_put(d, &"Finger", at(x - 4.7, DECK, z, WEST), Vector3(1.0, 0.9, 7.0), Vector3(0, -0.45, 0))
		_put(d, &"PileSteel", at(x - 8.57, DECK, z), Vector3(0.32, 6.5, 0.32), Vector3(0, -1.5, 0))
		_put(d, &"Pedestal", at(x - 1.0, DECK, z - 1.1, WEST), Vector3(0.26, 1.05, 0.26))
	for z: float in [623.6, 604.6, 595.6]:
		_put(d, &"PileSteel", at(x + 1.57, DECK, z, SOUTH), Vector3(0.32, 6.5, 0.32), Vector3(0, -1.5, 0))
	for k in 5:
		_lamp(d, x + (1.04 if k % 2 == 0 else -1.04), 620.6 - 5.6 * k)
	_lamp(d, x - 7.95, 618.62)
	_lamp(d, x - 7.95, 610.12)
	_lamp(d, x - 7.95, 600.62)
	_put(d, &"RingPost", at(x + 1.02, DECK, 617.6, WEST), Vector3(0.5, 1.6, 0.12))
	_put(d, &"RingPost", at(x - 1.02, DECK, 597.0, EAST), Vector3(0.5, 1.6, 0.12))
	_put(d, &"Pump", at(x + 0.86, DECK, 598.2, WEST), Vector3(0.62, 1.54, 0.46))
	_text(d, at(x + 0.86, DECK, 598.2, WEST), Vector3(0, 1.145, -0.216), "€0.00", 0.075, LCD, 0.32)
	_text(d, at(x + 0.86, DECK, 598.2, WEST), Vector3(0, 1.065, -0.216), "SPONSORED BY VC", 0.03, LCD, 0.32)
	_text(d, at(x + 0.86, DECK, 598.2, WEST), Vector3(0, 0.62, -0.203), "HYPE", 0.12, Color("ef6b4c"), 0.38)
	_text(d, at(x + 0.86, DECK, 598.2, WEST), Vector3(0, 0.47, -0.203), "98 OCTANE", 0.05, Palette.INK, 0.38)
	_put(d, &"Barrel", at(x + 0.80, DECK, 599.3), Vector3(0.56, 0.9, 0.56))
	_put(d, &"Ladder", at(x - 1.2, DECK, 605.6))
	_put(d, &"Ladder", at(x + 1.2, DECK, 601.8, SOUTH))
	_put(d, &"FishBox", at(x - 7.6, DECK, 601.2, 0.3), Vector3(0.62, 0.44, 0.42))
	_put(d, &"Trap", at(x - 6.7, DECK, 601.15, 1.4), Vector3(0.76, 0.46, 0.86))
	_fishing(d, at(x + 0.94, DECK, 606.55, WEST), at(x + 0.94, DECK, 604.75, WEST))
	_put(d, &"Bench", at(x - 0.55, DECK, 595.4), Vector3(1.5, 0.5, 0.5))
	_sign(d, false, at(x - 1.0, DECK, 613.4, EAST), [["NO WAKE", 0.10, Color("b83a3a")], ["(we train at night)", 0.045, Palette.INK]])
	_sign(d, false, at(x - 1.0, DECK, 603.2, EAST), [["GUEST Wi-Fi", 0.075, Palette.INK], ["it is literally", 0.045, Palette.INK], ["a Beowulf buoy", 0.045, Palette.INK]])
	# Hafenfläche: Büro, Fundkiste, Schilder, Fahne, Sitzplätze, Kleinkram
	var office := at(627.6, YARD, 643.2, EAST)
	_put(d, &"Office", office)
	for b: Array in [[Vector3(0, 1.3, 1.17), Vector3(3.4, 2.6, 0.10)], [Vector3(-1.67, 1.3, 0), Vector3(0.10, 2.6, 2.4)], [Vector3(1.67, 1.3, 0), Vector3(0.10, 2.6, 2.4)],
			[Vector3(0, 0.56, -1.24), Vector3(3.4, 1.12, 0.42)], [Vector3(0, 2.68, 0), Vector3(3.95, 0.14, 3.0)], [Vector3(0, 0.07, 0), Vector3(3.6, 0.14, 2.6)], [Vector3(0, 3.16, -1.22), Vector3(3.1, 0.62, 0.10)]]:
		d.solids.append([office * Transform3D(Basis(), b[0]), b[1]])
	d.live.append({"kind": &"office", "xf": office})
	_text(d, office, Vector3(0, 3.23, -1.300), "MOOR'S LAW MARINA", 0.21, Color("35566b"), 2.8)
	_text(d, office, Vector3(0, 3.02, -1.300), "berths double every 18 months", 0.09, Color("ef6b4c"), 2.8)
	_text(d, office, Vector3(-0.95, 1.745, 1.12), "KEYS", 0.05, Palette.INK, 0.5)
	var box := at(627.8, YARD, 647.6, EAST)
	_put(d, &"LostBox", box, Vector3(1.38, 0.8, 0.84))
	_text(d, box, Vector3(0, 0.46, -0.395), "CLOUD BACKUP", 0.13, Color("f7f1e3"), 1.0)
	_text(d, box, Vector3(0, 0.27, -0.395), "lost & found · restored from the lake", 0.05, Color("f7f1e3"), 1.0)
	_sign(d, true, at(630.2, YARD, 662.0, SOUTH), [["MOOR'S LAW MARINA", 0.17, Color("35566b")], ["free boats · no login · bring them back afloat", 0.062, Palette.INK], ["floating is free, sinking is premium", 0.062, Color("ef6b4c")]])
	_sign(d, false, at(x + 1.75, QUAY, 635.5, SOUTH), [["DECK BELOW", 0.085, Color("35566b")], ["(not a pitch deck)", 0.05, Palette.INK]])
	_sign(d, false, at(x - 1.85, QUAY, 636.3, SOUTH), [["SWIMMING", 0.08, Color("35566b")], ["at your own latency", 0.05, Palette.INK]])
	_put(d, &"Flag", at(637.4, YARD, 641.4), Vector3(0.14, 5.4, 0.14))
	d.live.append({"kind": &"flag", "xf": at(637.4, YARD, 641.4, EAST), "color": Color("ef6b4c")})
	_put(d, &"Bench", at(638.6, QUAY, 635.9), Vector3(1.5, 0.5, 0.5))
	_put(d, &"Bench", at(628.4, QUAY, 635.9), Vector3(1.5, 0.5, 0.5))
	_put(d, &"Umbrella", at(631.0, YARD, 641.0), Vector3(0.10, 2.3, 0.10))
	_put(d, &"Barrel", at(630.4, YARD, 641.7, 0.4), Vector3(0.56, 0.9, 0.56))
	_put(d, &"Barrel", at(626.2, YARD, 640.6, 1.9), Vector3(0.56, 0.9, 0.56))
	_put(d, &"FishBox", at(625.0, QUAY, 635.7, 0.2), Vector3(0.62, 0.44, 0.42))
	_put(d, &"FishBox", at(624.1, QUAY, 635.9, -0.4), Vector3(0.62, 0.44, 0.42))
	_put(d, &"Trap", at(626.3, QUAY, 635.6, 0.2), Vector3(0.76, 0.46, 0.86))
	_put(d, &"Trap", at(626.25, QUAY, 636.7, 1.2), Vector3(0.76, 0.46, 0.86))
	_put(d, &"Net", at(639.4, YARD, 639.6, 0.6))
	_post(d, at(631.6, YARD, 651.6, EAST))
	_post(d, at(636.6, QUAY, 636.6, WEST))
	_post(d, at(631.2, YARD, 639.0, EAST))
	_post(d, at(x, DECK, 592.35, SOUTH))
	d.ladders.append_array(_quay_ladders())
	d.wear = [
		[&"boat_prints", Vector3(x, DECK, 621.0), Vector3.UP, Vector2(0.36, 1.9), 0.06, 0.6],
		[&"boat_prints", Vector3(x - 0.3, DECK, 612.6), Vector3.UP, Vector2(0.36, 1.9), -0.1, 0.5],
		[&"boat_prints", Vector3(x - 3.6, DECK, 619.0), Vector3.UP, Vector2(0.34, 1.8), WEST, 0.6],
		[&"boat_puddle", Vector3(x + 0.4, DECK, 616.0), Vector3.UP, Vector2(1.0, 0.8), 0.7, 0.7],
		[&"boat_puddle", Vector3(x - 0.5, DECK, 606.0), Vector3.UP, Vector2(0.9, 0.9), 2.1, 0.7],
		[&"boat_puddle", Vector3(x - 5.6, DECK, 610.4), Vector3.UP, Vector2(0.7, 0.5), 0.3, 0.6],
		[&"boat_gull", Vector3(x - 7.6, DECK, 610.6), Vector3.UP, Vector2(0.24, 0.24), 0.4],
		[&"boat_gull", Vector3(x + 0.7, DECK, 608.8), Vector3.UP, Vector2(0.2, 0.2), 1.4],
		[&"boat_gull", Vector3(x - 0.7, DECK, 600.4), Vector3.UP, Vector2(0.3, 0.3), 2.4],
		[&"boat_gull", Vector3(627.4, QUAY, 634.8), Vector3.UP, Vector2(0.3, 0.3), 0.9],
		[&"boat_algae", Vector3(620.0, LEVEL + 0.12, 634.0), Vector3.FORWARD, Vector2(9.0, 0.8), 0.0, 0.8],
		[&"boat_algae", Vector3(629.0, LEVEL + 0.12, 634.0), Vector3.FORWARD, Vector2(9.0, 0.8), 0.0, 0.8],
		[&"boat_algae", Vector3(638.0, LEVEL + 0.12, 634.0), Vector3.FORWARD, Vector2(9.0, 0.8), 0.0, 0.8],
		[&"boat_rust", Vector3(620.0, QUAY - 0.75, 634.0), Vector3.FORWARD, Vector2(0.5, 1.2), 0.0, 0.8],
		[&"boat_rust", Vector3(631.9, QUAY - 0.75, 634.0), Vector3.FORWARD, Vector2(0.4, 1.1), 0.0, 0.7],
		[&"boat_sticker_anchor", office * Vector3(1.735, 1.30, -0.75), Vector3(0, 0, -1), Vector2(0.34, 0.34), 0.1],
		[&"boat_sticker_cloud", office * Vector3(1.735, 0.95, -0.2), Vector3(0, 0, -1), Vector2(0.26, 0.26), -0.2],
		[&"boat_sticker_duck", box * Vector3(0.40, 0.18, -0.38), -box.basis.z, Vector2(0.18, 0.18), 0.2],
		[&"boat_coffee", office * Vector3(-0.8, 1.12, -1.35), Vector3.UP, Vector2(0.13, 0.13), 0.7],
		[&"boat_coffee", office * Vector3(-0.35, 1.12, -1.22), Vector3.UP, Vector2(0.11, 0.11), 2.2, 0.7],
		[&"boat_prints", office * Vector3(0, 0.0, -2.2), Vector3.UP, Vector2(0.36, 1.8), EAST, 0.45],
	]
	return d


## Steigleitern an Kaimauer und Mole: [Fuß im Wasser, Platz oben, Blickrichtung aus der Wand heraus].
static func _quay_ladders() -> Array:
	var out := []
	for x: float in [478.0, 514.0, 548.0, 586.0, 642.0, 674.0]:
		out.append([Vector3(x, LEVEL - 0.7, 633.7), Vector3(x, QUAY, 634.9), Vector3.FORWARD])
	for z: float in [556.0, 596.0]:
		out.append([Vector3(460.3, LEVEL - 0.7, z), Vector3(459.0, QUAY, z), Vector3.RIGHT])
	for z: float in [604.0]:
		out.append([Vector3(699.7, LEVEL - 0.7, z), Vector3(701.0, QUAY, z), Vector3.LEFT])
	return out


static func _text(d: Dictionary, xf: Transform3D, at_model: Vector3, text: String, height: float, color: Color, width: float) -> void:
	d.texts.append({"xf": xf * Transform3D(Basis(Vector3.UP, PI), at_model), "text": text, "height": height, "color": color, "width": width})


# --- „Peer-to-Pier“ am See ----------------------------------------------------------------------

static func _ramp(d: Dictionary, x: float, y: float, z: float, yaw: float) -> Vector3:
	var pitch := -asin((y - DECK) / 8.4)
	var xf := at(x, y, z, yaw, pitch)
	_put(d, &"Ramp", xf)
	d.solids.append([xf * Transform3D(Basis(), Vector3(0, -0.12, -4.1)), Vector3(1.76, 0.24, 8.7)])
	for s: float in [-1.0, 1.0]:
		d.solids.append([xf * Transform3D(Basis(), Vector3(s * 0.9, 0.5, -4.2)), Vector3(0.08, 1.0, 8.2)])
	return xf * Vector3(0, 0, -8.4)


static func _lake(height: Callable) -> Dictionary:
	var d := _dock(&"lake_pier", "Peer-to-Pier", Vector2(334.5, 376), Vector3(351, 0, 376))
	var foot := _ramp(d, LAKE.x, 0.80, LAKE.y, EAST)
	var z := LAKE.y
	for k in 5:
		_put(d, &"Pier", at(foot.x + 1.45 + 3.0 * k, DECK, z, EAST), Vector3(2.2, 1.1, 3.0), Vector3(0, -0.55, 0))
	var head := foot.x + 1.45 + 13.5 + 1.1
	for k in 3:
		_put(d, &"Pier", at(head, DECK + 0.002, z - 3.0 + 3.0 * k), Vector3(2.2, 1.1, 3.0), Vector3(0, -0.55, 0))
	for p: Vector2 in [Vector2(head + 1.35, z - 3.9), Vector2(head + 1.35, z + 3.9), Vector2(foot.x + 4.2, z + 1.35), Vector2(foot.x + 10.4, z - 1.35)]:
		_put(d, &"PileWood", at(p.x, DECK, p.y), Vector3(0.28, 4.9, 0.28), Vector3(0, -1.5, 0))
	_lamp(d, foot.x + 0.6, z - 0.95)
	_lamp(d, foot.x + 6.4, z + 0.95)
	_lamp(d, foot.x + 12.4, z - 0.95)
	_lamp(d, head + 0.95, z - 4.3)
	_lamp(d, head + 0.95, z + 4.3)
	_put(d, &"RingPost", at(foot.x + 9.2, DECK, z + 0.95, 0.0), Vector3(0.8, 1.6, 0.12))
	_put(d, &"Ladder", at(head, DECK, z - 4.5, EAST))
	_put(d, &"Bench", at(head - 0.55, DECK, z + 1.5, EAST), Vector3(1.5, 0.5, 0.5))
	_put(d, &"Umbrella", at(head + 0.2, DECK, z + 3.3), Vector3(0.10, 2.3, 0.10))
	_put(d, &"FishBox", at(head + 0.6, DECK, z - 2.6, 0.9), Vector3(0.62, 0.44, 0.42))
	_put(d, &"Trap", at(head - 0.55, DECK, z - 3.7, 0.2), Vector3(0.76, 0.46, 0.86))
	_put(d, &"Net", at(foot.x + 2.4, DECK, z + 0.3, 0.8))
	_fishing(d, at(foot.x + 4.0, DECK, z - 0.88, SOUTH), at(foot.x + 8.4, DECK, z - 0.88, SOUTH))
	_post(d, at(335.0, height.call(335.0, z + 2.0) - 0.05, z + 2.0, WEST))
	var ground: float = height.call(334.3, z - 2.6) - 0.06
	_sign(d, true, at(334.3, ground, z - 2.6, WEST), [["PEER-TO-PIER", 0.24, Color("35566b")], ["boat sharing without a middleman", 0.07, Palette.INK], ["take one, leave one, no blockchain", 0.07, Color("ef6b4c")]])
	_sign(d, false, at(foot.x + 1.8, DECK, z - 0.95, WEST), [["MAX. LOAD", 0.075, Color("b83a3a")], ["8 peers or", 0.05, Palette.INK], ["1 co-founder conflict", 0.05, Palette.INK]])
	_sign(d, false, at(head + 0.9, DECK, z + 0.2, WEST), [["DATA LAKE", 0.085, Color("35566b")], ["do not feed", 0.05, Palette.INK], ["the crawlers", 0.05, Palette.INK]])
	d.wear = [
		[&"boat_prints", Vector3(foot.x + 2.0, DECK, z), Vector3.UP, Vector2(0.36, 1.9), WEST, 0.6],
		[&"boat_prints", Vector3(foot.x + 8.0, DECK, z - 0.3), Vector3.UP, Vector2(0.36, 1.9), WEST + 0.1, 0.5],
		[&"boat_puddle", Vector3(foot.x + 5.4, DECK, z + 0.4), Vector3.UP, Vector2(1.0, 0.8), 0.7, 0.7],
		[&"boat_puddle", Vector3(head + 0.3, DECK, z - 4.0), Vector3.UP, Vector2(0.8, 0.7), 1.7, 0.7],
		[&"boat_gull", Vector3(foot.x + 11.0, DECK, z + 0.6), Vector3.UP, Vector2(0.24, 0.24), 0.7],
		[&"boat_gull", Vector3(head - 0.3, DECK, z + 4.2), Vector3.UP, Vector2(0.28, 0.28), 1.9],
		[&"boat_gull", Vector3(head + 0.7, DECK, z - 1.4), Vector3.UP, Vector2(0.18, 0.18), 0.2],
		[&"boat_sticker_heart", Vector3(334.3 - 0.10, ground + 1.20, z - 1.88), Vector3.LEFT, Vector2(0.16, 0.16), 0.3],
	]
	return d


# --- „Upstream Landing“ an der Altstadt ---------------------------------------------------------

static func _river(height: Callable) -> Dictionary:
	var d := _dock(&"landing", "Upstream Landing", Vector2(12, 326), Vector3(12, 0, 338))
	var foot := _ramp(d, RIVER.x, 1.42, RIVER.y, SOUTH)
	var z := foot.z + 1.05
	for k in 3:
		_put(d, &"Pier", at(RIVER.x - 3.0 + 3.0 * k, DECK, z, EAST), Vector3(2.2, 1.1, 3.0), Vector3(0, -0.55, 0))
	for p: Vector2 in [Vector2(RIVER.x - 4.3, z + 1.35), Vector2(RIVER.x + 4.3, z + 1.35)]:
		_put(d, &"PileWood", at(p.x, DECK, p.y), Vector3(0.28, 4.9, 0.28), Vector3(0, -1.5, 0))
	_lamp(d, RIVER.x - 4.2, z - 0.9)
	_lamp(d, RIVER.x + 4.2, z - 0.9)
	_put(d, &"RingPost", at(RIVER.x + 3.2, DECK, z - 0.95, SOUTH), Vector3(0.8, 1.6, 0.12))
	_put(d, &"Ladder", at(RIVER.x + 4.5, DECK, z + 0.4, SOUTH))
	_fishing(d, at(RIVER.x + 1.78, DECK, z - 0.88, SOUTH), at(RIVER.x - 2.0, DECK, z - 0.88, SOUTH))
	_put(d, &"Barrel", at(RIVER.x - 3.6, DECK, z - 0.65), Vector3(0.56, 0.9, 0.56))
	_post(d, at(RIVER.x + 2.2, height.call(RIVER.x + 2.2, 327.4) - 0.05, 327.4, SOUTH))
	_sign(d, true, at(RIVER.x - 3.4, height.call(RIVER.x - 3.4, 326.2) - 0.06, 326.2), [["UPSTREAM LANDING", 0.18, Color("35566b")], ["please do not push directly", 0.075, Palette.INK], ["open a paddle request", 0.075, Color("ef6b4c")]])
	d.wear = [
		[&"boat_prints", Vector3(RIVER.x + 0.3, DECK, z), Vector3.UP, Vector2(0.36, 1.9), 0.2, 0.6],
		[&"boat_puddle", Vector3(RIVER.x - 1.4, DECK, z + 0.5), Vector3.UP, Vector2(0.9, 0.8), 0.7, 0.7],
		[&"boat_prints", Vector3(RIVER.x + 2.9, DECK, z + 0.1), Vector3.UP, Vector2(0.34, 1.8), WEST, 0.5],
		[&"boat_puddle", Vector3(RIVER.x + 3.6, DECK, z - 0.3), Vector3.UP, Vector2(0.7, 0.6), 1.9, 0.6],
		[&"boat_gull", Vector3(RIVER.x + 3.4, DECK, z + 0.5), Vector3.UP, Vector2(0.26, 0.26), 0.7],
		[&"boat_gull", Vector3(RIVER.x - 3.9, DECK, z + 0.6), Vector3.UP, Vector2(0.2, 0.2), 2.6],
	]
	return d

