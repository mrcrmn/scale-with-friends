class_name FleetPlan
extends RefCounted
## Der Bootsverkehr ohne Nodes: wer auf welcher Runde fährt, wie schnell, mit wem an Bord und zu welcher Zeit.
## Strecken sind geschlossene Bögen aus Wegpunkten (Catmull-Rom). Gerechnet wird mit dem Weg entlang der Strecke;
## BoatTraffic (Host) bremst und weicht aus, FleetPlan sagt nur, wo das Boot dann liegt.
##
## test_fleet_plan.gd prüft jede Strecke: genug Wasser unter dem Kiel, Abstand zu Stegen, Mole, Bogenplatz und
## Brückenpfeilern, und fährt zwanzig Minuten Verkehr ohne Zusammenstoß.

const STEP := 2.0                ## m zwischen zwei Punkten der fertigen Strecke
const FILE := "fleet.glb"

## Bootsarten: Teile im Modell, Länge, Breite, Masse, Tiefgang, Antrieb, Hupe [Klang, dB, Tonhöhe], Kästen [Mitte, Größe]
const KINDS := {
	&"tour": {"part": "Tour", "length": 11.0, "beam": 3.2, "mass": 5200.0, "draft": 0.55, "engine": BoatTuning.Kind.SHAFT, "rpm": 1700.0,
		"horn": ["boat_horn", 6.0, 0.9], "aft": 5.3,
		"boxes": [[Vector3(0, -0.02, 0), Vector3(3.0, 0.88, 10.4)], [Vector3(-1.52, 0.75, 0.6), Vector3(0.14, 0.7, 8.4)], [Vector3(1.52, 0.75, 0.6), Vector3(0.14, 0.7, 8.4)],
			[Vector3(0, 0.75, 4.9), Vector3(3.0, 0.7, 0.14)], [Vector3(0, 0.75, -3.6), Vector3(2.4, 0.7, 0.3)]]},
	&"sail": {"part": "Sail", "more": ["Jib", "Boom", "Pennant"], "length": 6.6, "beam": 2.1, "mass": 900.0, "draft": 0.95, "engine": -1, "rpm": 0.0,
		"horn": ["honk", -4.0, 1.7], "aft": 3.0, "boxes": [[Vector3(0, 0.15, 0), Vector3(1.9, 0.8, 5.8)]]},
	&"skiff": {"part": "Skiff", "length": 4.3, "beam": 1.6, "mass": 330.0, "draft": 0.65, "engine": BoatTuning.Kind.OUTBOARD, "rpm": 2300.0,
		"horn": ["honk", -4.0, 1.4], "aft": 2.1, "boxes": [[Vector3(0, 0.15, 0), Vector3(1.5, 0.7, 4.0)]]},
	&"runabout": {"part": "Runabout", "length": 6.2, "beam": 2.0, "mass": 1150.0, "draft": 0.5, "engine": BoatTuning.Kind.OUTBOARD, "rpm": 4600.0,
		"horn": ["honk", 1.0, 1.15], "aft": 2.8, "boxes": [[Vector3(0, 0.25, 0), Vector3(1.9, 0.9, 5.8)]]},
	&"tug": {"part": "Tug", "length": 7.8, "beam": 3.3, "mass": 9000.0, "draft": 0.8, "engine": BoatTuning.Kind.SHAFT, "rpm": 1200.0,
		"horn": ["boat_horn", 8.0, 0.68], "aft": 3.6, "boxes": [[Vector3(0, 0.25, 0), Vector3(3.2, 1.2, 7.4)], [Vector3(0, 1.8, -0.6), Vector3(2.0, 2.0, 2.4)]]},
	&"barge": {"part": "Barge", "length": 12.8, "beam": 4.0, "mass": 24000.0, "draft": 0.5, "engine": -1, "rpm": 0.0,
		"horn": [], "aft": 6.3, "boxes": [[Vector3(0, 0.2, 0), Vector3(4.0, 1.2, 12.8)], [Vector3(0, 1.8, 0.4), Vector3(3.0, 2.2, 8.6)]]},
	&"shell": {"part": "Shell", "more": ["OarL", "OarR"], "length": 11.4, "beam": 0.8, "mass": 640.0, "draft": 0.2, "engine": -1, "rpm": 0.0,
		"horn": [], "aft": 5.5, "boxes": [[Vector3(0, 0.1, 0), Vector3(0.8, 0.5, 11.2)]]},
	&"board": {"part": "Board", "length": 3.3, "beam": 0.8, "mass": 95.0, "draft": 0.3, "engine": -1, "rpm": 0.0,
		"horn": [], "aft": 1.5, "boxes": [[Vector3(0, 0.05, 0), Vector3(0.8, 0.24, 3.2)]]},
	&"pedalo": {"file": "pedalo.glb", "part": "", "length": 3.3, "beam": 1.7, "mass": 420.0, "draft": 0.35, "engine": BoatTuning.Kind.PEDAL, "rpm": 0.0,
		"horn": ["squeak", 3.0, 0.6], "aft": 1.5, "boxes": [[Vector3(0, 0.1, 0), Vector3(1.6, 0.6, 3.0)]]},
}

## Strecken (Wegpunkte). Wer langsamer ist, bekommt ruhigeres Wasser.
const ROUTES := {
	&"grand": [Vector2(572, 562), Vector2(570, 530), Vector2(536, 494), Vector2(480, 474), Vector2(448, 432), Vector2(444, 392), Vector2(478, 350),
		Vector2(545, 328), Vector2(610, 344), Vector2(644, 392), Vector2(640, 446), Vector2(612, 486), Vector2(597, 520), Vector2(604, 554), Vector2(590, 576)],
	&"reach_a": [Vector2(480, 440), Vector2(456, 402), Vector2(480, 366), Vector2(530, 352), Vector2(586, 362), Vector2(606, 398), Vector2(566, 432), Vector2(520, 452)],
	&"reach_b": [Vector2(630, 420), Vector2(616, 462), Vector2(570, 482), Vector2(520, 470), Vector2(506, 430), Vector2(540, 396), Vector2(592, 384)],
	&"reach_c": [Vector2(446, 416), Vector2(486, 408), Vector2(536, 414), Vector2(576, 442), Vector2(560, 476), Vector2(500, 482), Vector2(452, 452)],
	&"angler_lake": [Vector2(520, 322), Vector2(560, 313), Vector2(602, 326), Vector2(622, 350), Vector2(604, 364), Vector2(560, 344), Vector2(520, 342), Vector2(506, 332)],
	&"angler_river": [Vector2(216, 335), Vector2(262, 335), Vector2(292, 343), Vector2(296, 354), Vector2(284, 359), Vector2(250, 353), Vector2(210, 352), Vector2(199, 344)],
	&"tow": [Vector2(520, 612), Vector2(560, 608), Vector2(584, 582), Vector2(574, 540), Vector2(556, 500), Vector2(520, 460), Vector2(488, 422), Vector2(500, 386),
		Vector2(548, 374), Vector2(584, 402), Vector2(578, 452), Vector2(550, 500), Vector2(536, 540), Vector2(512, 566), Vector2(488, 582), Vector2(490, 604)],
	&"speed": [Vector2(600, 490), Vector2(644, 456), Vector2(652, 396), Vector2(620, 336), Vector2(552, 318), Vector2(486, 334), Vector2(436, 384),
		Vector2(438, 444), Vector2(484, 488), Vector2(546, 494)],
	&"row": [Vector2(-92, 338), Vector2(-60, 343), Vector2(0, 350), Vector2(60, 347), Vector2(110, 341), Vector2(146, 336), Vector2(190, 337), Vector2(250, 334),
		Vector2(296, 341), Vector2(331, 348.5), Vector2(372, 360), Vector2(412, 366), Vector2(438, 376), Vector2(440, 392), Vector2(424, 400), Vector2(404, 390), Vector2(372, 368),
		Vector2(331, 356.5), Vector2(296, 353), Vector2(250, 347), Vector2(190, 346), Vector2(146, 341), Vector2(110, 349), Vector2(60, 357), Vector2(0, 361), Vector2(-60, 354),
		Vector2(-92, 351), Vector2(-104, 349), Vector2(-109, 343), Vector2(-104, 337)],
	&"standup": [Vector2(399, 407), Vector2(409, 404), Vector2(418, 410), Vector2(418, 420), Vector2(408, 425), Vector2(399, 418)],
	&"swan": [Vector2(556, 299), Vector2(586, 306), Vector2(604, 322), Vector2(598, 334), Vector2(570, 322), Vector2(542, 316), Vector2(538, 304)],
}

## Die Boote. pace m/s; start Anteil der Strecke; lane Versatz quer (m, + rechts); hours fährt nur dann;
## rough größte Wellenhöhe, bei der es noch draußen bleibt; stops [Anteil, Sekunden]; crew [Rolle, Ort, Drehung, Farbe,
## Kleidung, Haare, Größe]; tail hängt so viele Meter hinter einem anderen Boot; say ruft ab und zu etwas.
const BOATS: Array[Dictionary] = [
	{"id": &"tour", "kind": &"tour", "route": &"grand", "pace": 3.4, "start": 0.02, "hours": Vector2(8.0, 20.5), "rough": 0.55, "title": "LATENCY TOURS",
		"crew": [[&"helm", Vector3(0.62, 0.42, -1.05), 0.0, "6f8fb0", ["wear_captain", "wear_moustache"], "ebe7de", 1.05],
			[&"shout", Vector3(-0.55, 0.42, -1.05), PI, "e0866a", ["wear_bun", "wear_glasses"], "a8502e", 1.0],
			[&"ride", Vector3(-0.86, 0.52, 0.1), 0.2, "8fae7c", ["wear_straw"], "c9c5bc", 1.0], [&"ride", Vector3(0.86, 0.52, 1.2), -0.3, "c3a0ae", ["wear_curls"], "4a3526", 0.98],
			[&"ride", Vector3(-0.86, 0.52, 2.3), 0.4, "d9b06a", ["wear_shades"], "2c2830", 1.02], [&"ride", Vector3(0.86, 0.52, 3.35), 0.0, "9a7fa8", ["wear_pigtails"], "d9b25e", 0.76]],
		"say": ["On your left: water. On your right: also water.", "The harbor was built in 1890 and has not been refactored since.",
			"Ping! We will hear back from the lighthouse in 40 milliseconds.", "Below us lies the original data lake.", "Please keep your hands inside the sandbox."]},
	{"id": &"sloop", "kind": &"sail", "route": &"reach_a", "pace": 2.3, "start": 0.0, "hours": Vector2(7.5, 20.8), "rough": 0.60, "title": "DEPENDENCY",
		"crew": [[&"helm", Vector3(0.40, 0.50, 2.2), 0.5, "7ba3a0", ["wear_shades", "wear_beard"], "4a3526", 1.02], [&"trim", Vector3(-0.55, 0.50, 1.1), -0.6, "e2a65b", ["wear_ponytail"], "a8502e", 0.98]]},
	{"id": &"ketch", "kind": &"sail", "route": &"reach_b", "pace": 2.0, "start": 0.45, "hours": Vector2(9.0, 19.5), "rough": 0.60, "title": "LAZY LOADING",
		"paint": {"boat_hull": "8c3b46"}, "crew": [[&"helm", Vector3(-0.40, 0.50, 2.2), -0.5, "c98f7a", ["wear_straw", "wear_moustache"], "c9c5bc", 1.04]]},
	{"id": &"yawl", "kind": &"sail", "route": &"reach_c", "pace": 2.5, "start": 0.7, "hours": Vector2(10.0, 18.5), "rough": 0.45, "title": "MERGE CONFLICT",
		"paint": {"boat_hull": "2f6d5d"}, "crew": [[&"helm", Vector3(0.40, 0.50, 2.2), 0.5, "b79ad6", ["wear_curls"], "2c2830", 1.0], [&"helm", Vector3(-0.40, 0.50, 2.15), -0.5, "8fb3c9", ["wear_mohawk"], "7c2c2a", 1.0]],
		"say": ["Port! No, MY port!", "Accept incoming wind? Accept current wind?", "Just force push the tiller!"]},
	{"id": &"angler", "kind": &"skiff", "route": &"angler_lake", "pace": 1.7, "start": 0.1, "hours": Vector2(5.0, 22.5), "rough": 0.40, "title": "PHISHING",
		"stops": [[0.12, 75.0], [0.46, 90.0], [0.80, 70.0]],
		"crew": [[&"pole", Vector3(0.10, 0.38, 0.05), -PI * 0.5, "8f9f5e", ["wear_straw", "wear_beard"], "c9c5bc", 1.06]],
		"say": ["Dear Sir or Madam trout …", "They click on everything today.", "Urgent! Your account in this lake will be closed!"]},
	{"id": &"river_angler", "kind": &"skiff", "route": &"angler_river", "pace": 1.3, "start": 0.3, "hours": Vector2(4.5, 21.0), "rough": 0.60, "title": "LONG POLLING",
		"paint": {"boat_hull": "4d7ea8"}, "stops": [[0.18, 80.0], [0.62, 95.0]],
		"crew": [[&"pole", Vector3(-0.10, 0.38, 0.05), PI * 0.5, "a7b8c4", ["wear_tufts", "wear_glasses"], "ebe7de", 1.04], [&"ride", Vector3(0.0, 0.38, 1.35), 0.3, "e0a6bd", ["wear_pigtails"], "4a3526", 0.74]],
		"say": ["Anything? … Anything? … Anything?", "Nope. I will ask again in thirty seconds."]},
	{"id": &"tug", "kind": &"tug", "route": &"tow", "pace": 1.9, "start": 0.05, "hours": Vector2(0.0, 24.0), "rough": 1.0, "title": "PULL REQUEST",
		"crew": [[&"helm", Vector3(0.0, 0.95, -0.55), 0.0, "c4785a", ["wear_captain", "wear_beard"], "4a3526", 1.1]],
		"say": ["Still waiting for a review.", "One approval and we merge with the pier."]},
	{"id": &"barge", "kind": &"barge", "route": &"tow", "pace": 1.9, "start": 0.05, "hours": Vector2(0.0, 24.0), "rough": 1.0, "title": "BATCH JOB", "tail": [&"tug", 14.5]},
	{"id": &"flash", "kind": &"runabout", "route": &"speed", "pace": 8.6, "start": 0.3, "hours": Vector2(11.0, 19.0), "rough": 0.38, "title": "BURN RATE",
		"crew": [[&"helm", Vector3(0.42, 0.42, 0.10), 0.0, "e8925b", ["wear_shades"], "d9b25e", 1.06], [&"ride", Vector3(-0.42, 0.42, 0.10), 0.0, "f0c04f", ["wear_mohawk"], "2c2830", 1.0]],
		"say": ["EIGHTEEN MONTHS OF FUEL! Maybe eight!", "We will turn a profit at the next buoy!"]},
	{"id": &"shell", "kind": &"shell", "route": &"row", "pace": 2.2, "start": 0.1, "hours": Vector2(6.5, 19.5), "rough": 0.34, "title": "BEST PRACTICE",
		"crew": [[&"row", Vector3(0, 0.12, 0.84), PI, "e2d3a0", [], "4a3526", 1.0], [&"shout", Vector3(0, 0.12, 3.2), 0.0, "8fa3b0", ["wear_glasses"], "2c2830", 0.96],
			[&"shout", Vector3(0, 0.12, 2.02), 0.0, "9fb59a", ["wear_tufts", "wear_glasses"], "a8502e", 0.96], [&"shout", Vector3(0, 0.12, -0.34), PI, "b58ea6", ["wear_bun"], "4a3526", 0.96],
			[&"ride", Vector3(0, 0.12, -1.52), PI, "a9b98a", ["wear_glasses", "wear_moustache"], "c9c5bc", 0.96], [&"ride", Vector3(0, 0.12, -2.70), PI, "c9b8a0", ["wear_shades"], "2c2830", 0.96]],
		"say": ["Let's align on the stroke rate!", "Have we considered rowing smarter?", "Our analysis shows: the rower is the bottleneck.", "Synergy! And … synergy!"]},
	{"id": &"standup1", "kind": &"board", "route": &"standup", "pace": 0.75, "start": 0.0, "hours": Vector2(8.5, 18.0), "rough": 0.28, "title": "",
		"crew": [[&"stand", Vector3(0, 0.13, 0.1), 0.0, "e0a35e", ["wear_ponytail"], "4a3526", 1.0]], "say": ["Yesterday I paddled. Today I will paddle.", "No blockers. One duck."]},
	{"id": &"standup2", "kind": &"board", "route": &"standup", "pace": 0.75, "start": 0.07, "hours": Vector2(8.5, 18.0), "rough": 0.28, "title": "", "paint": {"boat_hull": "e0866a"},
		"crew": [[&"stand", Vector3(0, 0.13, 0.1), 0.0, "7fa8c9", ["wear_shades"], "2c2830", 1.04]], "say": ["Can we take this offline? I mean ashore?"]},
	{"id": &"standup3", "kind": &"board", "route": &"standup", "pace": 0.75, "start": 0.14, "hours": Vector2(8.5, 18.0), "rough": 0.28, "title": "", "paint": {"boat_hull": "8fae7c"},
		"crew": [[&"stand", Vector3(0, 0.13, 0.1), 0.0, "c3a0ae", ["wear_curls"], "a8502e", 0.96]], "say": ["This stand-up could have been a sit-down."]},
	{"id": &"swan", "kind": &"pedalo", "route": &"swan", "pace": 1.2, "start": 0.2, "hours": Vector2(10.0, 18.5), "rough": 0.28, "title": "SEED ROUND", "paint": {"boat_hull": "8f7ad6"},
		"crew": [[&"helm", Vector3(-0.38, 0.40, -0.05), 0.0, "d98a6a", ["wear_wild"], "a8502e", 1.0], [&"ride", Vector3(0.38, 0.40, -0.05), 0.0, "9bb67a", ["wear_bandana"], "2c2830", 0.98]]},
]

## Festgemacht oder vor Anker: [Art, Lage, Name, Farben, Leinen zum Steg (Weltpunkt, Klampe im Boot)]
static func moored() -> Array[Dictionary]:
	var y := ValleyLayout.WATER_LEVEL + 0.04
	var d := HarborPlan.DECK + 0.1
	return [
		{"kind": &"skiff", "xf": HarborPlan.at(629.6, y, 612.1, HarborPlan.EAST), "title": "404", "paint": {"boat_hull": "e9b23c"},
			"ties": [[Vector3(631.4, d, 610.88), Vector3(0, 0.62, -1.9)], [Vector3(627.4, d, 610.88), Vector3(0.6, 0.5, 1.6)]]},
		{"kind": &"runabout", "xf": HarborPlan.at(629.0, y, 602.75, HarborPlan.WEST), "title": "SIDE HUSTLE", "paint": {"boat_hull": "2f6d5d"},
			"ties": [[Vector3(626.6, d, 601.38), Vector3(-0.6, 0.85, -2.3)], [Vector3(631.4, d, 601.38), Vector3(-0.8, 0.8, 2.2)]]},
		{"kind": &"sail", "xf": HarborPlan.at(629.2, y, 599.2, HarborPlan.EAST), "title": "SUNSET CLAUSE", "paint": {"boat_hull": "4d7ea8"},
			"ties": [[Vector3(631.4, d, 600.62), Vector3(0.4, 0.85, -2.3)], [Vector3(627.0, d, 600.62), Vector3(0.7, 0.75, 2.4)]]},
		{"kind": &"houseboat", "xf": HarborPlan.at(604, y, 631.3, HarborPlan.EAST), "title": "BURN RUNWAY", "paint": {},
			"ties": [[Vector3(608, HarborPlan.QUAY + 0.3, 634.6), Vector3(1.8, 0.7, -4.2)], [Vector3(596, HarborPlan.QUAY + 0.3, 634.6), Vector3(1.8, 0.7, 4.2)]]},
		{"kind": &"sail", "xf": HarborPlan.at(562, y, 566, 0.9), "title": "IDLE TIMEOUT", "paint": {"boat_hull": "d98a6a"}, "ties": [], "anchor": true},
		{"kind": &"skiff", "xf": HarborPlan.at(-30, y, 363.6, -1.35), "title": "OPEN SOURCE", "paint": {"boat_hull": "c9563c"}, "ties": [], "anchor": true},
	]

const HOUSEBOAT := {"part": "Houseboat", "length": 9.4, "beam": 4.0, "mass": 14000.0, "draft": 0.4, "boxes": [[Vector3(0, 0.1, 0), Vector3(4.0, 0.9, 9.4)], [Vector3(0, 1.6, 0.3), Vector3(3.3, 2.2, 5.6)]]}

## Fahrwassertonnen: grün und rot an der Durchfahrt vom Hafen zum See (rot links beim Einlaufen), weiße zum Festmachen
const BUOYS: Array[Array] = [[&"BuoyRed", Vector2(612, 534)], [&"BuoyGreen", Vector2(556, 531)], [&"BuoyRed", Vector2(608, 506)], [&"BuoyGreen", Vector2(540, 510)],
	[&"BuoyRed", Vector2(427, 419)], [&"BuoyGreen", Vector2(420, 356)], [&"Mooring", Vector2(565.0, 562.2)], [&"Mooring", Vector2(-26.5, 362.8)], [&"Mooring", Vector2(596, 590)]]


## Fertige Strecke: Punkte alle STEP Meter und ihre Länge.
class Route:
	var points := PackedVector2Array()
	var length := 0.0

	func _init(way: Array) -> void:
		var fine := PackedVector2Array()
		var n := way.size()
		for i in n:
			for k in 24:
				fine.append((way[i] as Vector2).cubic_interpolate(way[(i + 1) % n], way[(i - 1 + n) % n], way[(i + 2) % n], k / 24.0))
		var total := 0.0
		for i in fine.size():
			total += fine[i].distance_to(fine[(i + 1) % fine.size()])
		var count := roundi(total / STEP)
		var gap := total / count
		var walked := 0.0
		var want := 0.0
		for i in fine.size():
			var a := fine[i]
			var b := fine[(i + 1) % fine.size()]
			var d := a.distance_to(b)
			while want <= walked + d and points.size() < count:
				points.append(a.lerp(b, (want - walked) / maxf(d, 0.0001)))
				want += gap
			walked += d
		length = total

	## Ort auf der Strecke nach s Metern.
	func at(s: float) -> Vector2:
		var f := fposmod(s, length) / length * points.size()
		var i := int(f) % points.size()
		return points[i].lerp(points[(i + 1) % points.size()], f - floorf(f))

	## Fahrtrichtung, über die Länge eines Boots gemittelt.
	func way(s: float, reach := 5.0) -> Vector2:
		return (at(s + reach) - at(s - reach)).normalized()

	## Wie eng der Bogen hier ist (1/m, + = nach rechts).
	func bend(s: float) -> float:
		return way(s - 4.0).angle_to(way(s + 4.0)) / 8.0

	## Weg, an dem dieser Punkt am nächsten liegt.
	func nearest(p: Vector2) -> float:
		var best := INF
		var k := 0
		for i in points.size():
			var d := points[i].distance_squared_to(p)
			if d < best:
				best = d
				k = i
		return length * k / points.size()


static var _routes := {}


static func route(id: StringName) -> Route:
	if not _routes.has(id):
		_routes[id] = Route.new(ROUTES[id])
	return _routes[id]


static func kind_of(id: StringName) -> Dictionary:
	return HOUSEBOAT if id == &"houseboat" else KINDS[id]


## Lage auf dem Wasserspiegel: s Weg, side Versatz nach rechts (m), yaw zusätzliche Drehung (rad).
static func place(r: Route, s: float, side: float, reach := 5.0, yaw := 0.0) -> Transform3D:
	var way := r.way(s, reach)
	var p := r.at(s) + Vector2(-way.y, way.x) * side
	return Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.y) + yaw), Vector3(p.x, ValleyLayout.WATER_LEVEL, p.y))


## Fährt dieses Boot zu dieser Stunde und bei dieser Wellenhöhe?
static func sails(boat: Dictionary, hours: float, waves: float) -> bool:
	var h: Vector2 = boat.hours
	return hours >= h.x and hours < h.y and waves <= float(boat.rough)


## Stellung des Baums (rad) für einen Kurs: Der Wind drückt ihn nach Lee, vor dem Wind weit hinaus.
static func boom_angle(way: Vector2, wind_to: Vector2) -> float:
	var off := way.angle_to(wind_to)                    # 0 = vor dem Wind, ±PI gegenan
	return clampf(signf(off) * lerpf(1.30, 0.16, clampf(absf(off) / 2.4, 0.0, 1.0)), -1.3, 1.3)
