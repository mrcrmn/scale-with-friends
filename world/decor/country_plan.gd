class_name CountryPlan
extends RefCounted
## Land und Landstraße ohne Nodes und testbar: Höfe, Rastplätze und kleine Geschichten entlang der
## Landstraßen, dazu Kilometersteine, Notrufsäulen und Blitzer am Fahrbahnrand. Jeder Schauplatz ist eine
## Liste aus Teilen in eigenen Koordinaten (x nach rechts, z nach hinten, vorn liegt die Straße). Der Plan
## sucht dafür freie, flache Stellen auf der Karte, nie feste Weltkoordinaten; fester Seed, also bei allen gleich.
##
## items:  {"file", "model", "xf", "tint", "scene", "far"}  steht fest (far = von weitem sichtbar)
## movers: {"kind", "model", "xf", "scene", …}              bewegt CountryLife
## herds:  {"kind", "animals": [Bahn je Tier], "scene"}     ebenso
## texts:  {"xf", "text", "size", "color", "width"}; solids: {"xf", "size"}; patches: {"pos", "yaw", "half", "surface", "seed"}
## trees:  {"piece", "xf", "color"}; lights: {"pos", "color", "range", "energy"}

enum Land { MEADOW, WOODS, DESERT }

const DECOR := "country_decor.glb"
const INDUSTRY := "industry_decor.glb"

## half: halbe Breite und Tiefe der Szene; slope: größte Steigung; far: so weit rückt sie höchstens ab
const SCENES := {
	&"pasture": {"land": [Land.MEADOW], "half": Vector2(9.6, 6.6), "slope": 0.11, "far": 14.0},
	&"crypto": {"land": [Land.WOODS, Land.MEADOW, Land.DESERT], "half": Vector2(4.2, 3.2), "slope": 0.09, "far": 16.0},
	&"stand": {"land": [Land.MEADOW, Land.WOODS], "half": Vector2(4.4, 2.4), "slope": 0.09, "far": 1.5},
	&"cemetery": {"land": [Land.MEADOW, Land.WOODS], "half": Vector2(5.8, 5.0), "slope": 0.12, "far": 10.0},
	&"rest": {"land": [Land.MEADOW, Land.WOODS, Land.DESERT], "half": Vector2(5.4, 2.8), "slope": 0.08, "far": 1.0},
	&"robots": {"land": [Land.DESERT, Land.MEADOW], "half": Vector2(7.6, 5.4), "slope": 0.08, "far": 9.0},
	&"vineyard": {"land": [Land.MEADOW], "half": Vector2(6.4, 7.2), "slope": 0.16, "far": 12.0},
	&"bus": {"land": [Land.DESERT, Land.WOODS, Land.MEADOW], "half": Vector2(5.4, 3.0), "slope": 0.08, "far": 8.0},
	&"mast": {"land": [Land.WOODS, Land.MEADOW, Land.DESERT], "half": Vector2(5.0, 4.2), "slope": 0.12, "far": 22.0},
	&"greenhouse": {"land": [Land.MEADOW], "half": Vector2(8.2, 5.2), "slope": 0.07, "far": 10.0},
	&"trench": {"land": [Land.DESERT, Land.MEADOW, Land.WOODS], "half": Vector2(9.8, 2.6), "slope": 0.10, "far": 3.0},
	&"sheep": {"land": [Land.MEADOW], "half": Vector2(8.0, 5.0), "slope": 0.15, "far": 16.0},
	&"drone": {"land": [Land.WOODS, Land.MEADOW], "half": Vector2(3.0, 2.6), "slope": 0.18, "far": 9.0},
	&"clouds": {"land": [Land.MEADOW, Land.DESERT], "half": Vector2(3.4, 2.2), "slope": 0.12, "far": 10.0},
	&"cluster": {"land": [Land.MEADOW], "half": Vector2(3.4, 2.6), "slope": 0.10, "far": 12.0},
	&"commit": {"land": [Land.WOODS, Land.MEADOW, Land.DESERT], "half": Vector2(3.4, 2.0), "slope": 0.12, "far": 7.0},
	&"strawman": {"land": [Land.MEADOW], "half": Vector2(3.0, 2.2), "slope": 0.10, "far": 6.0},
}
## Vorrang auf Karten mit wenig Landstraße; was danach noch Platz hat, kommt aus AGAIN.
const ORDER: Array[StringName] = [&"pasture", &"crypto", &"stand", &"cemetery", &"rest", &"robots", &"vineyard", &"bus", &"mast",
	&"greenhouse", &"trench", &"sheep", &"drone", &"clouds", &"cluster", &"commit", &"strawman"]
const AGAIN: Array[StringName] = [&"", &"rest", &"pasture", &"stand", &"vineyard", &"sheep", &"rest", &"pasture"]

const PER := 420.0               ## Meter Landstraße je Schauplatz …
const LEAST := 8                 ## … aber mindestens so viele
const GAP := Vector2(85.0, 260.0)## Mindestabstand zweier Schauplätze, je nach Länge des Netzes
const TWINS := 700.0             ## Abstand zweier gleicher
const STOP := 22.0               ## Abstand der Stellen, an denen gesucht wird
const NEAR := 3.4                ## Streifen neben der Fahrbahn: Bankett, Leitpfosten, Schilder
const TRIES := 32                ## so viele teure Prüfungen (Gelände abtasten) je Schauplatz und Landschaft
const JUNCTION := 26.0           ## Abstand der Szenen von Kreuzungen (Sicht und Wegweiser)
const OPEN_FRONT := 6.0            ## so weit vor einer Szene (zur Straße) verdeckt kein Busch und kein Schild die Sicht
const SPAN_GAP := 32.0             ## Luft zu Brücken, Tunneln, Staumauer und Mole
const SPAN_EDGE := 14.0            ## … für Kleinteile am Fahrbahnrand
const BANK_REACH := 7.0            ## so weit neben der Szene darf keine steile Böschung liegen
const BANK := 0.42                 ## ab dieser Neigung gilt sie als steil
const ELSE_GAP := 55.0           ## Luft zu den großen Szenen anderer Gruppen
const ALIEN := 2.0               ## ab diesem Radius gilt ein belegter Kreis als fremde Szene …
const MARK := 1.1                ## … und ab diesem als Busch, Fels, Bank oder Wegmarke: nicht mitten in einer Szene, nicht direkt davor

const PHONE_STEP := 700.0        ## Notrufsäulen
const CAMERA_STRAIGHT := 90.0    ## so gerade muss es für einen Blitzer sein
const CAMERAS := 2
const EDGE := 1.35               ## Abstand der Kleinteile vom Fahrbahnrand

## Maße je Modell (Breite x, Höhe, Tiefe z) für Platzsuche und Kollision
const SIZES := {
	&"wind_pump": Vector3(2.2, 6.6, 2.2), &"tub_trough": Vector3(0.82, 0.75, 1.8), &"silo": Vector3(2.7, 5.9, 2.6), &"greenhouse": Vector3(4.5, 2.6, 7.2),
	&"farm_stand": Vector3(3.6, 2.3, 1.5), &"fruit_crates": Vector3(2.0, 0.55, 0.7), &"pumpkins": Vector3(1.3, 0.5, 1.1), &"milk_cans": Vector3(1.6, 1.0, 0.6),
	&"farm_trailer": Vector3(1.9, 1.2, 4.6), &"straw_blob": Vector3(2.2, 3.4, 1.4), &"straw_rack": Vector3(2.6, 2.0, 1.6),
	&"km_stone": Vector3(0.5, 0.72, 0.34), &"emergency_phone": Vector3(0.56, 1.95, 0.5), &"rest_table": Vector3(2.2, 0.8, 1.7), &"info_board": Vector3(2.2, 2.5, 0.3),
	&"vending": Vector3(1.04, 1.95, 0.78), &"cloud_station": Vector3(2.1, 1.9, 0.9), &"speed_camera": Vector3(0.6, 1.6, 0.6), &"sign_board": Vector3(0.95, 1.3, 0.12),
	&"sign_wide": Vector3(1.9, 1.9, 0.2), &"sign_tin": Vector3(0.62, 1.4, 0.08), &"grave_round": Vector3(0.9, 1.1, 1.6), &"grave_app": Vector3(1.0, 1.1, 1.6),
	&"grave_laptop": Vector3(1.2, 0.98, 1.0), &"grave_obelisk": Vector3(1.0, 2.1, 1.0), &"grave_open": Vector3(2.1, 0.6, 2.0), &"grave_light": Vector3(0.12, 0.18, 0.12),
	&"cemetery_arch": Vector3(2.7, 2.7, 0.44), &"crypto_shed": Vector3(4.2, 2.5, 3.0), &"drone_crashed": Vector3(1.6, 0.6, 1.6), &"radio_mast": Vector3(2.4, 15.0, 2.2),
	&"watch_post": Vector3(2.4, 1.2, 1.6), &"founder_bus": Vector3(6.3, 2.5, 2.1), &"pitch_board": Vector3(1.5, 1.8, 0.7), &"delivery_robot": Vector3(0.6, 0.75, 0.92),
	&"test_cone": Vector3(0.36, 0.5, 0.36), &"test_ramp": Vector3(1.3, 0.28, 1.4), &"test_desk": Vector3(1.4, 0.8, 1.1), &"trench_start": Vector3(1.6, 0.45, 2.2),
	&"trench_end": Vector3(1.4, 0.45, 2.2), &"fiber_box": Vector3(1.1, 1.35, 0.52), &"first_commit": Vector3(2.9, 1.85, 1.5), &"cable_drum": Vector3(0.86, 1.3, 1.5),
}
## Teile, die von a nach b laufen und dem Gelände folgen: Länge im Modell, Höhe, Dicke der Kollision (0 = keine)
const RUNS := {
	&"fence_rail": Vector3(3.0, 1.15, 0.16), &"gate": Vector3(3.0, 1.2, 0.14), &"cemetery_fence": Vector3(2.0, 1.0, 0.10), &"palisade": Vector3(2.4, 1.9, 0.12),
	&"vine_row": Vector3(4.0, 1.7, 0.50), &"trench": Vector3(3.0, 0.42, 1.9),
}
## Klein, dünn oder flach: Durchlaufen stört niemanden
const SOFT: Array[StringName] = [&"grave_light", &"test_cone", &"test_ramp", &"sign_tin", &"sign_board", &"pumpkins", &"grave_open", &"drone_crashed", &"trench_start", &"trench_end"]
## Genauere Kollision als eine Kiste um alles: [Mitte, Maße]
const SHAPES := {
	&"wind_pump": [[Vector3(0, 1.4, 0), Vector3(1.7, 2.8, 1.7)]],
	&"cemetery_arch": [[Vector3(-1.12, 0.95, 0), Vector3(0.4, 1.9, 0.4)], [Vector3(1.12, 0.95, 0), Vector3(0.4, 1.9, 0.4)]],
	&"radio_mast": [[Vector3(0, 2.5, 0), Vector3(1.5, 5.0, 1.5)]],
	&"info_board": [[Vector3(0, 1.1, 0), Vector3(2.1, 2.2, 0.2)]],
	&"straw_blob": [[Vector3(0, 0.8, 0), Vector3(1.8, 1.6, 1.4)]],
	&"grave_round": [[Vector3(0, 0.55, 0.05), Vector3(0.8, 1.1, 0.25)]],
	&"grave_app": [[Vector3(0, 0.55, 0.05), Vector3(0.8, 1.1, 0.25)]],
	&"farm_stand": [[Vector3(0, 0.45, 0.0), Vector3(3.5, 0.9, 1.1)], [Vector3(0, 1.1, 0.6), Vector3(3.5, 2.2, 0.15)]],
}
## Folgt der Neigung des Bodens; alles andere steht im Lot
const LAID: Array[StringName] = [&"tub_trough", &"fruit_crates", &"pumpkins", &"farm_trailer", &"rest_table", &"straw_rack", &"grave_round", &"grave_app", &"grave_laptop",
	&"grave_open", &"founder_bus", &"test_ramp", &"test_cone", &"delivery_robot", &"trench_start", &"trench_end", &"watch_post", &"test_desk", &"cable_drum"]
## Silhouetten, die man von weitem sehen soll
const FAR: Array[StringName] = [&"wind_pump", &"silo", &"radio_mast"]
const SINK := 0.34               ## so weit darf der Boden unter einem Gebäude abfallen

## Bewegliche Teile: Modell → [Teil, Gelenk, Art]
const JOINTS := {
	&"wind_pump": [[&"wind_pump_head", Vector3(0, 6.68, 0), &"vane"]],
	&"cloud_station": [[&"cloud_cups", Vector3(0.92, 4.0, 0.1), &"cups"]],
	&"crypto_shed": [[&"crypto_fan", Vector3(-1.22, 0.70, -1.33), &"fan"], [&"crypto_fan", Vector3(-0.60, 0.70, -1.33), &"fan"], [&"crypto_fan", Vector3(0.02, 0.70, -1.33), &"fan"],
		[&"crypto_fan", Vector3(-1.22, 1.32, -1.33), &"fan"], [&"crypto_fan", Vector3(-0.60, 1.32, -1.33), &"fan"], [&"crypto_fan", Vector3(0.02, 1.32, -1.33), &"fan"]],
	&"drone_crashed": [[&"drone_rotor", Vector3(-0.74, 0.155, 0.72), &"twitch"]],
}
const ROTOR := Vector3(0, 0.10, -0.36)   ## Windrad am Kopf der Pumpe

const INK := Color("33363f")
const CHALK := Color("e8e6dc")
const PAINT := Color("fff2d2")   ## Pinselschrift auf Holz
const CARVED := Color("3f4147")  ## Schrift im Stein

const EPITAPHS := ["SOCKS AS\nA SERVICE\nlost its pair", "TAXI FOR\nUMBRELLAS\nit stopped raining", "AI TOASTER\nhallucinated\nthe toast", "BLOCKCHAIN\nFOR CATS\nthey opted out"]
const APPS := [["WAITLIST\n9 million in line", Color("6f86a8")], ["SMART SPOON\nbattery died", Color("b26a5a")]]
const PASTURES := ["KEEP THE\nGATEWAY CLOSED", "LOAD BALANCER\n(4 COWS)"]
const FLOCKS := ["SHEEP MODE", "COUNT THEM\nTO SLEEP"]
const CHALKBOARDS := ["EGGS  3\nHONEY  5\nHOPE  free", "APPLES  2\nCIDER  4\nAPIs  ask"]
const VINTAGES := [["CHATEAU LATENCY", "aged for 200 ms"], ["PINOT NODE", "best served in clusters"]]
const KM := [[256.0, "256"], [512.0, "512"], [1024.0, "1K"]]

const RUST_RED := Color("9c5140")
const MINT := Color("6d9c86")
const BLUE := Color("5a7f9c")
const COWS: Array[Color] = [Color("6a5146"), Color("3b3a40")]   ## Flecken: eine Herde braun, die nächste schwarz
const WOOL := Color("a39a8e")
const TREES: Array[Color] = [Color("8fc49a"), Color("a8d5a2")]

var spots: DecorSpots
var layout: ValleyLayout
var scenes: Array[Dictionary] = []       ## {"id", "pos", "yaw", "half"}
var items: Array[Dictionary] = []
var movers: Array[Dictionary] = []
var herds: Array[Dictionary] = []
var texts: Array[Dictionary] = []
var solids: Array[Dictionary] = []
var patches: Array[Dictionary] = []
var trees: Array[Dictionary] = []
var lights: Array[Dictionary] = []
var cameras: Array[Dictionary] = []      ## Blitzer: {"pos", "xf"}
var country := 0.0                       ## Meter Landstraße auf dieser Karte

var _rng := RandomNumberGenerator.new()
var _stops: Array[Dictionary] = []
var _others: Array[Vector3] = []         ## große Kreise, die schon jemand anderem gehören
var _marks: Array[Vector3] = []          ## kleinere Fundstücke anderer
var _spans: Array[Vector3] = []          ## Brücken, Tunnel, Dämme: Punkte mit halber Straßenbreite
var _lots := {}                          ## Vector2i → Array[Rect2]
var _count := {}
var _gap := 0.0
var _heights := {}                       ## Gitterpunkt des Geländes → Höhe


## only: nur diese Schauplätze (für Prüfungen und Bilder).
func _init(free_spots: DecorSpots, seed_value := 41, only: Array[StringName] = []) -> void:
	spots = free_spots
	layout = free_spots.layout
	_rng.seed = seed_value
	WorldBake.plan("country", self, [&"scenes", &"items", &"movers", &"herds", &"texts", &"solids", &"patches", &"trees", &"lights", &"cameras", &"country"],
			_place_all.bind(only), spots)


func _place_all(only: Array[StringName]) -> void:
	for r: Dictionary in layout.roads.roads:
		if r.kind == RoadNetwork.COUNTRY:
			country += float(r.length)
	_index_lots()
	_find_others()
	_index_spans()
	_collect_stops()
	var queue: Array[StringName] = only if only else ORDER + AGAIN
	var want := only.size() if only else maxi(roundi(country / PER), LEAST)
	_gap = clampf(country / maxi(want, 1) * 0.55, GAP.x, GAP.y)
	var missing: Array[StringName] = []
	for id in queue:
		if scenes.size() >= want:
			break
		if id == AGAIN[0] and missing and not only:
			_second_try(missing)
			missing = []
		if not _find(id):
			missing.append(id)
	_roadside()


## Was beim ersten Mal keinen Platz fand, darf enger stehen: lieber jede Szene einmal als eine doppelt.
func _second_try(missing: Array[StringName]) -> void:
	var wide := _gap
	_gap = maxf(_gap * 0.6, GAP.x)
	for id in missing:
		_find(id)
	_gap = wide


func first(id: StringName) -> Dictionary:
	for s in scenes:
		if s.id == id:
			return s
	return {}


## Alles Feste, nach Schauplätzen und getrennt nach Sichtweite: was hier zusammensteht, wird ein Netz.
func clusters() -> Array[Array]:
	var by := {}
	for it in items:
		var key := "%s %s" % [it.scene, it.far]
		if not by.has(key):
			by[key] = []
		by[key].append(it)
	var out: Array[Array] = []
	out.assign(by.values())
	return out


## Drehung, bei der die Vorderseite (-Z) in diese Richtung schaut.
static func facing(dir: Vector2) -> float:
	return atan2(-dir.x, -dir.y)


## Weltpunkt zu einem Punkt des Schauplatzes.
static func local(s: Dictionary, at: Vector2) -> Vector2:
	return Vector2(s.pos) + at.rotated(-float(s.yaw))


## Höhe, wie das Gelände sie zeigt: zwischen den Gitterpunkten gemittelt. Merkt sich die Punkte, denn
## layout.height() ist teuer und ein Schauplatz fragt immer dieselben paar Quadratmeter.
func ground_at(p: Vector2) -> float:
	var f := p / ValleyLayout.SPACING
	var c := Vector2i(f.floor())
	var t := f - Vector2(c)
	return lerpf(lerpf(_height(c), _height(c + Vector2i(1, 0)), t.x), lerpf(_height(c + Vector2i(0, 1)), _height(c + Vector2i.ONE), t.x), t.y)


func normal_at(p: Vector2) -> Vector3:
	var e := ValleyLayout.SPACING * 0.5
	return Vector3(ground_at(p - Vector2(e, 0)) - ground_at(p + Vector2(e, 0)), 2.0 * e, ground_at(p - Vector2(0, e)) - ground_at(p + Vector2(0, e))).normalized()


func _height(c: Vector2i) -> float:
	if not _heights.has(c):
		_heights[c] = layout.height(c.x * ValleyLayout.SPACING, c.y * ValleyLayout.SPACING)
	return _heights[c]


# --- Plätze suchen --------------------------------------------------------------------------------

## Stellen entlang aller Landstraßen, beide Seiten, gemischt.
func _collect_stops() -> void:
	for ri in layout.roads.roads.size():
		var r: Dictionary = layout.roads.roads[ri]
		if r.kind != RoadNetwork.COUNTRY:
			continue
		var s := 40.0
		while s < float(r.length) - 30.0:
			var at := layout.roads.point_at(ri, s)
			var room := _span_room(at)
			if room > SPAN_GAP and not _span(ri, s) and _off_junction(ri, s, JUNCTION):
				for side: float in [-1.0, 1.0]:
					_stops.append({"road": ri, "s": s, "side": side, "at": at, "room": room, "land": -1})
			s += STOP
	for i in range(_stops.size() - 1, 0, -1):
		var k := _rng.randi_range(0, i)
		var other := _stops[k]
		_stops[k] = _stops[i]
		_stops[i] = other


## Brücken und Tunnel (gibt es nicht auf jeder Karte) haben keinen Straßenrand.
func _span(ri: int, s: float) -> bool:
	return layout.roads.has_method(&"span_at") and layout.roads.call(&"span_at", ri, s) != &""


## Stützpunkte aller Brücken, Tunnel, Dämme und Molen: x, z, halbe Breite der Straße.
func _index_spans() -> void:
	for ri in layout.roads.roads.size():
		var r: Dictionary = layout.roads.roads[ri]
		for sp: Dictionary in r.get("spans", []):
			var n := maxi(1, ceili((float(sp.to) - float(sp.from)) / 8.0))
			for i in n + 1:
				var p := layout.roads.point_at(ri, lerpf(sp.from, sp.to, float(i) / n))
				_spans.append(Vector3(p.x, p.y, r.half))


## Abstand zum Rand der nächsten Brücke, Mole oder des nächsten Tunnels.
func _span_room(p: Vector2) -> float:
	var room := INF
	for c in _spans:
		room = minf(room, p.distance_to(Vector2(c.x, c.y)) - c.z)
	return room


## Fällt oder steigt das Gelände gleich neben der Fläche steil ab? Straßenseite inbegriffen.
func _on_bank(p: Vector2, yaw: float, half: Vector2) -> bool:
	for i in 8:
		var dir := Vector2.from_angle(i * TAU / 8.0)
		var rim := dir * minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
		var a := p + rim.rotated(-yaw)
		var b := p + (rim + dir * BANK_REACH).rotated(-yaw)
		if absf(layout.height(b.x, b.y) - layout.height(a.x, a.y)) > BANK * BANK_REACH:
			return true
	return false


func _off_junction(ri: int, s: float, clear: float) -> bool:
	var p := layout.roads.point_at(ri, s)
	for j: Dictionary in layout.roads.junctions:
		if p.distance_to(j.pos) < clear + float(layout.roads.roads[ri].half):
			return false
	return true


func _find(id: StringName) -> bool:
	if id == &"":
		return true
	var k: Dictionary = SCENES[id]
	# Zuerst dort, wo die Szene hingehört, dann auf der zweiten Wahl
	for wish: Array in [[k.land[0]], (k.land as Array).slice(1)]:
		var tries := 0
		for stop in _stops:
			if _crowded(stop.at, id):
				continue
			if int(stop.land) < 0:
				stop.land = land_at(stop.at)
			if stop.land not in wish or tries >= TRIES:
				continue
			var ri: int = stop.road
			var out := layout.roads.direction_at(ri, stop.s).orthogonal() * float(stop.side)
			var near := float(layout.roads.roads[ri].half) + NEAR + float(k.half.y)
			for part: float in [_rng.randf_range(0.1, 0.6), 0.0, 1.0]:
				var p: Vector2 = stop.at + out * (near + float(k.far) * part)
				var yaw := facing(-out) + deg_to_rad(_rng.randf_range(-4.0, 4.0))
				var clear := SPAN_GAP + maxf(k.half.x, k.half.y)
				if float(stop.room) - p.distance_to(stop.at) < clear and _span_room(p) < clear:
					continue
				if not _area_free(p, yaw, k.half):
					continue
				tries += 1
				if _flat(p, yaw, k.half, k.slope) and not _on_bank(p, yaw, k.half) and _seen(stop.at, layout.roads.height_on(ri, stop.s), p) and _stand_up(id, p, yaw):
					return true
	return false


func _crowded(p: Vector2, id: StringName) -> bool:
	for s in scenes:
		if p.distance_to(s.pos) < (TWINS if s.id == id else _gap):
			return true
	for c in _others:
		if p.distance_to(Vector2(c.x, c.y)) < ELSE_GAP + c.z:
			return true
	return false


## Große belegte Kreise stammen von Schauplätzen anderer Gruppen (Bäume und Laternen sind kleiner).
func _find_others() -> void:
	for list: Array in spots._taken.values():
		for c: Vector3 in list:
			if c.z >= ALIEN:
				_others.append(c)
			elif c.z >= MARK:
				_marks.append(c)


## Landschaft: Wüste nach Karte, Wald nach Dichte der Bäume ringsum.
func land_at(p: Vector2) -> Land:
	if layout.desert_weight(p.x, p.y) > 0.5:
		return Land.DESERT
	var count := 0
	for i in 10:
		var q := p + Vector2.from_angle(i * TAU / 5.0 + (0.6 if i >= 5 else 0.0)) * (34.0 if i >= 5 else 20.0)
		if spots.is_taken(q, 4.5):
			count += 1
	return Land.WOODS if count >= 3 else Land.MEADOW


## Keine Straße, kein Wasser, kein Grundstück und keine fremde Szene auf der ganzen Fläche; einzelne Bäume
## dürfen dort stehen, solange kein Teil sie trifft.
func _area_free(p: Vector2, yaw: float, half: Vector2) -> bool:
	for flat_p: Vector2 in [p, p + half, p - half]:
		var flat := layout.flat_at(flat_p.x, flat_p.y)
		if flat != &"" and flat != &"wueste":
			return false
	for c in _marks:
		var at := (Vector2(c.x, c.y) - p).rotated(yaw)
		var away := at.abs() - half
		if away.x < c.z + 2.0 and away.y < c.z + (OPEN_FRONT if at.y < 0.0 else 2.0):
			return false
	var nx := maxi(2, ceili(half.x * 2.0 / 6.5))       # Straße samt Bankett ist breiter als ein Schritt
	var nz := maxi(2, ceili(half.y * 2.0 / 6.5))
	for ix in nx + 1:
		for iz in nz + 1:
			var q := p + Vector2(lerpf(-half.x, half.x, float(ix) / nx), lerpf(-half.y, half.y, float(iz) / nz)).rotated(-yaw)
			if _on_lot(q) or maxf(absf(q.x), absf(q.y)) > ValleyLayout.HALF - ValleyLayout.BORDER * 0.75:
				return false
			# Straßen und Ufer reichen immer bis an den Rand der Fläche
			if ix > 0 and ix < nx and iz > 0 and iz < nz:
				continue
			if layout.roads.on_road(q.x, q.y, NEAR - 0.6) or layout.water_weight(q.x, q.y) > 0.01:
				return false
	return true


func _flat(p: Vector2, yaw: float, half: Vector2, slope: float) -> bool:
	var most := slope * half.length() * 2.0
	var lo := INF
	var hi := -INF
	var h := {}
	for at: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2.ZERO, Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)]:
		var q := p + (at * half).rotated(-yaw)
		h[at] = layout.height(q.x, q.y)
		lo = minf(lo, h[at])
		hi = maxf(hi, h[at])
		if hi - lo > most:
			return false
	if lo < ValleyLayout.WATER_LEVEL + 0.5:
		return false
	# Kuppen und Mulden: Mitte gegen den Rand
	return absf(h[Vector2.ZERO] - (h[Vector2(0, -1)] + h[Vector2(0, 1)] + h[Vector2(-1, 0)] + h[Vector2(1, 0)]) * 0.25) < 0.45


## Sieht man die Stelle von der Straße aus (Augenhöhe im Van)?
func _seen(from: Vector2, road_y: float, p: Vector2) -> bool:
	var top := layout.height(p.x, p.y) + 1.4
	for t: float in [0.4, 0.7]:
		var q := from.lerp(p, t)
		if layout.height(q.x, q.y) > lerpf(road_y + 1.7, top, t):
			return false
	return true


## Parzellen und reservierte Flächen, je Rasterzelle in Reichweite.
func _index_lots() -> void:
	var rects: Array[Rect2] = []
	rects.assign(TownPlan.RESERVED)
	for lot in spots.town.lots:
		rects.append(TownPlan.footprint(lot).grow(3.0))
	# Nicht jede Karte kennt Plätze (OPEN), Bauplätze (PLOTS) und den Park
	var plan := (TownPlan as Script).get_script_constant_map()
	rects.append_array(plan.get("OPEN", []))
	if plan.has("PARK"):
		rects.append(plan.PARK)
	for site: Dictionary in plan.get("PLOTS", []):
		var box := Rect2(Vector2(site.center) - Vector2(site.size) * 0.5, site.size).grow(4.0)
		rects.append(box.expand(site.access) if site.has("access") else box)
	for r in rects:
		var a := _lot_cell(r.position)
		var b := _lot_cell(r.end)
		for x in range(a.x, b.x + 1):
			for y in range(a.y, b.y + 1):
				_lots.get_or_add(Vector2i(x, y), []).append(r)


func _on_lot(p: Vector2) -> bool:
	return _lots.get(_lot_cell(p), []).any(func(r: Rect2) -> bool: return r.has_point(p))


static func _lot_cell(p: Vector2) -> Vector2i:
	return Vector2i((p / 64.0).floor())


# --- Aufbauen -------------------------------------------------------------------------------------

## Stellt den Schauplatz auf, wenn jedes Teil Platz hat, sonst nichts.
func _stand_up(id: StringName, p: Vector2, yaw: float) -> bool:
	var s := {"id": id, "pos": p, "yaw": yaw, "half": SCENES[id].half}
	var dice := RandomNumberGenerator.new()      # je Szene dieselben Würfe, egal wie lange gesucht wurde
	dice.seed = hash("%s %d" % [id, int(_count.get(id, 0))])
	var parts: Array[Dictionary] = call("_" + id, dice)
	var placed: Array[Dictionary] = []
	for part in parts:
		var model: StringName = part.model
		var xf: Transform3D
		if RUNS.has(model):
			xf = _run_xf(s, model, part.a, part.b)
			for t: float in [0.0, 0.5, 1.0]:
				var q := local(s, (part.a as Vector2).lerp(part.b, t))
				if spots.is_taken(q, 0.35 if RUNS[model].z < 1.0 else 1.0):
					return false
		else:
			xf = _part_xf(s, part)
			if xf.basis.y == Vector3.ZERO:
				return false
			if not part.has("up"):
				for c in IndustryPlan.circles(SIZES[model], xf):
					if spots.is_taken(Vector2(c.x, c.y), c.z):
						return false
		placed.append({"part": part, "xf": xf})
	if id == &"robots" and not _way_free(_lap(s), 0.6):      # kein Baum und kein Kaktus auf der Teststrecke
		return false
	var key := "%s %d" % [id, scenes.size()]
	s.key = key
	for it in placed:
		_put(key, it.part, it.xf)
	if has_method("_more_" + id):
		call("_more_" + id, s, dice)
	scenes.append(s)
	_count[id] = int(_count.get(id, 0)) + 1
	_claim_area(s)
	return true


func _put(key: String, part: Dictionary, xf: Transform3D) -> void:
	var model: StringName = part.model
	items.append({"file": part.get("file", DECOR), "model": model, "xf": xf, "tint": part.get("tint", Color.WHITE), "scene": key, "far": model in FAR})
	if RUNS.has(model):
		var size: Vector3 = RUNS[model]
		if size.z > 0.0 and size.z < 1.0:
			solids.append({"xf": xf * Transform3D(Basis(), Vector3.UP * size.y * 0.5), "size": size})
	elif model not in SOFT and not part.has("up"):
		for box: Array in SHAPES.get(model, [[Vector3.UP * SIZES[model].y * 0.5, SIZES[model]]]):
			solids.append({"xf": xf * Transform3D(Basis(), box[0]), "size": box[1]})
	for joint: Array in JOINTS.get(model, []):
		movers.append({"kind": joint[2], "model": joint[0], "xf": xf * Transform3D(Basis(), joint[1]), "scene": key})
	if RUNS.has(model):
		var a := local_of(xf, Vector3.LEFT * RUNS[model].x * 0.5)
		var b := local_of(xf, Vector3.RIGHT * RUNS[model].x * 0.5)
		for t: float in [0.0, 0.5, 1.0]:
			spots.claim(a.lerp(b, t), maxf(RUNS[model].z * 0.5, 0.3))
	elif not part.has("up"):
		for c in IndustryPlan.circles(SIZES[model], xf):
			spots.claim(Vector2(c.x, c.y), c.z)
	for t: Dictionary in part.get("texts", []):
		_write(xf, t)


static func local_of(xf: Transform3D, at: Vector3) -> Vector2:
	var p := xf * at
	return Vector2(p.x, p.z)


## Damit später nichts anderes mitten in den Schauplatz gesetzt wird.
func _claim_area(s: Dictionary) -> void:
	var half: Vector2 = s.half
	var r := minf(half.x, half.y)
	var n := maxi(1, ceili(maxf(half.x, half.y) / r))
	for i in n:
		var t := 0.0 if n == 1 else lerpf(-1.0, 1.0, float(i) / (n - 1)) * (maxf(half.x, half.y) - r)
		spots.claim(local(s, Vector2(t, 0) if half.x >= half.y else Vector2(0, t)), r)


## Lage eines Teils: im Lot auf dem tiefsten Punkt seiner Grundfläche oder an die Neigung angelegt.
## Ist der Boden darunter zu schief, kommt eine leere Basis zurück.
func _part_xf(s: Dictionary, part: Dictionary) -> Transform3D:
	var size: Vector3 = SIZES[part.model]
	var p := local(s, part.at)
	var b := Basis(Vector3.UP, float(s.yaw) + deg_to_rad(part.get("turn", 0.0)))
	var grow: float = part.get("scale", 1.0)
	var y := ground_at(p)
	if part.has("up"):
		b *= Basis(Vector3.RIGHT, deg_to_rad(part.get("pitch", 0.0))) * Basis(Vector3.BACK, deg_to_rad(part.get("roll", 0.0)))
		return Transform3D(b.scaled_local(Vector3.ONE * grow), Vector3(p.x, y + float(part.up), p.y))
	if maxf(size.x, size.z) > 0.7:
		var h: Array[float] = []
		for dir: Vector3 in [b.x * size.x * 0.5, b.x * size.x * -0.5, b.z * size.z * 0.5, b.z * size.z * -0.5]:
			h.append(ground_at(p + Vector2(dir.x, dir.z)))
		if part.model in LAID:
			var x := (b.x * size.x + Vector3.UP * (h[0] - h[1])).normalized()
			var z := (b.z * size.z + Vector3.UP * (h[2] - h[3])).normalized()
			var up := z.cross(x).normalized()
			b = Basis(x, up, x.cross(up))
			y = (h[0] + h[1] + h[2] + h[3]) * 0.125 + y * 0.5
		else:
			var low := minf(y, minf(minf(h[0], h[1]), minf(h[2], h[3])))
			if maxf(y, maxf(maxf(h[0], h[1]), maxf(h[2], h[3]))) - low > SINK:
				return Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
			y = low
	return Transform3D(b.scaled_local(Vector3.ONE * grow), Vector3(p.x, y, p.y))


## Stück eines Zauns, Grabens oder einer Rebzeile von a nach b: steigt mit dem Boden, Pfosten bleiben im Lot.
func _run_xf(s: Dictionary, model: StringName, a: Vector2, b: Vector2) -> Transform3D:
	var from := local(s, a)
	var to := local(s, b)
	var ha := ground_at(from)
	var hb := ground_at(to)
	var x := Vector3(to.x - from.x, hb - ha, to.y - from.y) / float(RUNS[model].x)
	var level := Vector3(x.x, 0, x.z).normalized()
	var mid := (from + to) * 0.5
	return Transform3D(Basis(x, Vector3.UP, level.cross(Vector3.UP)), Vector3(mid.x, (ha + hb) * 0.5, mid.y))


## Schrift auf einer Fläche, die nach -Z zeigt. box = Platz (Breite, Höhe) in Metern; pivot = Punkt, um den
## die Fläche im Modell gedreht ist, at zählt dann von dort.
func _write(on: Transform3D, t: Dictionary) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(t.get("yaw", 0.0))) * Basis(Vector3.RIGHT, deg_to_rad(t.get("pitch", 0.0))) * Basis(Vector3.BACK, deg_to_rad(t.get("roll", 0.0)))
	var lines := String(t.text).count("\n") + 1
	var face := Transform3D(turn, t.pivot) * Transform3D(Basis(), t.at) if t.has("pivot") else Transform3D(turn, t.at)
	texts.append({"xf": (on * face * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)).orthonormalized(), "text": t.text,
		"size": clampi(int(float(t.box.y) * 172.0 / lines), 6, 200), "color": t.get("color", INK), "width": t.box.x})


# --- Schreibweise der Teile -----------------------------------------------------------------------

static func _p(model: StringName, x: float, z: float, turn := 0.0, more := {}) -> Dictionary:
	var out := {"model": model, "at": Vector2(x, z), "turn": turn}
	out.merge(more)
	return out


static func _r(model: StringName, a: Vector2, b: Vector2, more := {}) -> Dictionary:
	var out := {"model": model, "a": a, "b": b}
	out.merge(more)
	return out


## Teile, die an einer Linie entlanglaufen: so viele Stücke, wie ungefähr hineinpassen.
static func _line(out: Array[Dictionary], model: StringName, a: Vector2, b: Vector2) -> void:
	var n := maxi(1, roundi(a.distance_to(b) / float(RUNS[model].x)))
	for i in n:
		out.append(_r(model, a.lerp(b, float(i) / n), a.lerp(b, float(i + 1) / n)))


static func _t(at: Vector3, text: String, box: Vector2, color := INK, more := {}) -> Dictionary:
	var out := {"at": at, "text": text, "box": box, "color": color}
	out.merge(more)
	return out


static func _board(x: float, z: float, turn: float, text: String) -> Dictionary:
	return _p(&"sign_board", x, z, turn, {"texts": [_t(Vector3(0, 1.08, -0.049), text, Vector2(0.84, 0.46), PAINT)]})


static func _wide(x: float, z: float, turn: float, title: String, below: String) -> Dictionary:
	return _p(&"sign_wide", x, z, turn, {"texts": [_t(Vector3(0, 1.426, -0.069), title, Vector2(1.66, 0.38), PAINT), _t(Vector3(0, 1.10, -0.069), below, Vector2(1.60, 0.19), PAINT)]})


static func _tin(x: float, z: float, turn: float, text: String) -> Dictionary:
	return _p(&"sign_tin", x, z, turn, {"texts": [_t(Vector3(0, 1.20, -0.022), text, Vector2(0.54, 0.36), INK, {"roll": -2.0})]})


# --- Landwirtschaft -------------------------------------------------------------------------------

## Koppel als geschlossener Zaun mit Tor vorn; Ecken ab vorn links im Uhrzeigersinn.
static func _paddock(half: Vector2, gate: int, plate: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var c := [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)]
	for i in 4:
		_line(out, &"fence_rail", c[i], c[(i + 1) % 4])
	var front := out[gate]
	out[gate] = _r(&"gate", front.a, front.b, {"texts": [_t(Vector3(0, 0.80, -0.056), plate, Vector2(0.84, 0.36))]})
	return out


func _pasture(_dice: RandomNumberGenerator) -> Array[Dictionary]:
	var out := _paddock(Vector2(9.0, 6.0), 1, PASTURES[int(_count.get(&"pasture", 0)) % PASTURES.size()])
	out.append(_p(&"wind_pump", 6.6, 3.7, 20.0))
	out.append(_p(&"tub_trough", 3.6, 4.4, 84.0))
	return out


func _more_pasture(s: Dictionary, dice: RandomNumberGenerator) -> void:
	_herd(s, dice, &"cow", 4, Vector2(9.0, 6.0), 1.75)
	_patch(s, Vector2(4.6, 3.9), Vector2(2.8, 1.7), &"earth")
	_patch(s, Vector2(-4.5, -5.6), Vector2(2.1, 1.5), &"earth")


func _sheep(_dice: RandomNumberGenerator) -> Array[Dictionary]:
	var out := _paddock(Vector2(7.5, 4.5), 3, FLOCKS[int(_count.get(&"sheep", 0)) % FLOCKS.size()])
	out.append(_p(&"tub_trough", -5.6, 2.6, 30.0))
	return out


func _more_sheep(s: Dictionary, dice: RandomNumberGenerator) -> void:
	_herd(s, dice, &"sheep", 6, Vector2(7.5, 4.5), 1.15)
	_patch(s, Vector2(4.5, -4.2), Vector2(2.0, 1.3), &"earth")


func _stand(_dice: RandomNumberGenerator) -> Array[Dictionary]:
	var board: String = CHALKBOARDS[int(_count.get(&"stand", 0)) % CHALKBOARDS.size()]
	return [
		_p(&"farm_stand", 0.2, 0.6, 0.0, {"texts": [
			_t(Vector3(0, 0.62, -0.036), board, Vector2(0.48, 0.62), CHALK, {"pivot": Vector3(-1.72, 0, -0.72), "yaw": 14.0, "pitch": 9.0}),
			_t(Vector3(1.62, 1.15, -0.748), "TRUST ME", Vector2(0.20, 0.09), CHALK)]}),
		_p(&"fruit_crates", -3.0, 1.0, -8.0), _p(&"pumpkins", 3.1, -0.2, 20.0), _p(&"milk_cans", 3.2, 1.5, -14.0),
		_wide(-3.2, -1.2, 10.0, "FARM TO CLOUD", "organic data, happy hens"),
	]


func _more_stand(s: Dictionary, _dice: RandomNumberGenerator) -> void:
	_patch(s, Vector2(0.3, -2.0), Vector2(4.4, 2.6), &"gravel")


func _greenhouse(_dice: RandomNumberGenerator) -> Array[Dictionary]:
	return [
		_p(&"greenhouse", -3.6, 0.4), _p(&"silo", 5.6, 2.6, -8.0, {"texts": [_t(Vector3(0, 3.72, -1.335), "DATA\nSILO", Vector2(1.36, 0.76))]}),
		_p(&"farm_trailer", 2.2, 0.9, 14.0, {"tint": RUST_RED}), _p(&"milk_cans", 5.4, -1.6, -6.0),
		_wide(1.6, -3.6, 5.0, "TOMATOES", "heated by 16 graphics cards"),
	]


func _more_greenhouse(s: Dictionary, _dice: RandomNumberGenerator) -> void:
	_patch(s, Vector2(3.4, 0.2), Vector2(4.2, 4.2), &"earth")
	_light(s, Vector3(-3.6, 1.5, 0.4), Color("ff7fd0"), 7.5, 1.6)


func _vineyard(_dice: RandomNumberGenerator) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in 5:
		var x := (i - 2) * 2.5
		_line(out, &"vine_row", Vector2(x, 7.0), Vector2(x, -5.0))
	var vintage: Array = VINTAGES[int(_count.get(&"vineyard", 0)) % VINTAGES.size()]
	out.append(_wide(0.0, -6.7, 0.0, vintage[0], vintage[1]))
	out.append(_p(&"fruit_crates", 3.7, -6.2, 12.0))
	return out


func _more_vineyard(s: Dictionary, _dice: RandomNumberGenerator) -> void:
	for i in 5:
		_patch(s, Vector2((i - 2) * 2.5, 1.0), Vector2(0.62, 6.6), &"earth")


func _strawman(_dice: RandomNumberGenerator) -> Array[Dictionary]:
	return [_p(&"straw_blob", 0.4, 0.4), _board(-1.6, -1.0, 12.0, "HAY,\nWORLD!")]


func _cluster(_dice: RandomNumberGenerator) -> Array[Dictionary]:
	return [_p(&"straw_rack", 0.6, 0.6, -10.0), _wide(-1.8, -1.0, 14.0, "HAY AVAILABILITY", "7 of 8 bales online")]


# --- An der Landstraße ----------------------------------------------------------------------------

func _rest(_dice: RandomNumberGenerator) -> Array[Dictionary]:
	return [
		_p(&"info_board", -3.4, 0.9, 12.0, {"texts": [_t(Vector3(0, 1.62, -0.050), "YOU ARE HERE (cached)", Vector2(1.5, 0.12))]}),
		_p(&"rest_table", 0.2, 0.2, 6.0),
		_p(&"vending", 3.6, 1.4, -10.0, {"texts": [_t(Vector3(-0.375, 0.72, -0.362), "OUT OF\nSODA\ntry again\nin 2^n s", Vector2(0.15, 0.21))]}),
	]


func _more_rest(s: Dictionary, _dice: RandomNumberGenerator) -> void:
	_patch(s, Vector2(0.0, -1.2), Vector2(5.8, 3.4), &"gravel")
	_light(s, Vector3(3.3, 1.3, 0.2), Color("fff0d2"), 6.0, 1.4)


func _clouds(_dice: RandomNumberGenerator) -> Array[Dictionary]:
	return [_p(&"cloud_station", 0.6, 0.4), _wide(-2.0, -0.8, 10.0, "CLOUD MONITOR", "100 % uptime since forever")]


# --- Geschichten am Weg ---------------------------------------------------------------------------

func _cemetery(_dice: RandomNumberGenerator) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var w := 5.36
	var d := 4.4
	_line(out, &"cemetery_fence", Vector2(-w, -d), Vector2(-1.36, -d))
	_line(out, &"cemetery_fence", Vector2(1.36, -d), Vector2(w, -d))
	_line(out, &"cemetery_fence", Vector2(w, -d), Vector2(w, d))
	_line(out, &"cemetery_fence", Vector2(w, d), Vector2(-w, d))
	_line(out, &"cemetery_fence", Vector2(-w, d), Vector2(-w, -d))
	out.append(_p(&"cemetery_arch", 0.0, -d))
	var row := [Vector2(-3.9, -0.7), Vector2(-2.2, -0.8), Vector2(2.3, -0.7), Vector2(4.0, -0.9)]
	for i in 4:
		out.append(_p(&"grave_round", row[i].x, row[i].y, [3.0, -5.0, 2.0, -3.0][i], {"texts": [
			_t(Vector3(0, 0.72, -0.112), EPITAPHS[i], Vector2(0.54, 0.40), CARVED)]}))
	for i in 2:
		out.append(_p(&"grave_app", [-4.0, -2.2][i], 2.7, [-2.0, 4.0][i], {"tint": APPS[i][1], "texts": [
			_t(Vector3(0, 0.62, -0.122), APPS[i][0], Vector2(0.60, 0.34))]}))
	out.append(_p(&"grave_laptop", 0.0, 3.1, 0.0, {"texts": [
		_t(Vector3(0, 0.40, -0.066), "504\nGATEWAY TO HEAVEN\nTIMEOUT", Vector2(0.80, 0.48), Color("9fd8c0"), {"pivot": Vector3(0, 0.22, 0.02), "pitch": 11.0})]}))
	out.append(_p(&"grave_obelisk", 2.2, 2.9, -4.0, {"texts": [
		_t(Vector3(0, 0.96, -0.262), "UNICORN\nvalued at 1B\nsold for parts", Vector2(0.40, 0.26), CARVED, {"pitch": -3.0})]}))
	out.append(_p(&"grave_open", 4.1, 2.6, 5.0))
	for at: Vector2 in [Vector2(-3.4, -1.7), Vector2(2.8, -1.6), Vector2(-1.7, 1.6), Vector2(1.6, 2.0)]:
		out.append(_p(&"grave_light", at.x, at.y))
	return out


func _more_cemetery(s: Dictionary, _dice: RandomNumberGenerator) -> void:
	_patch(s, Vector2(0.0, -1.6), Vector2(1.0, 4.6), &"gravel")
	_light(s, Vector3(0.0, 1.0, 1.0), Color("ff9a5c"), 8.0, 0.7)


func _crypto(_dice: RandomNumberGenerator) -> Array[Dictionary]:
	return [
		_p(&"crypto_shed", 0.6, 0.6, -6.0),
		_board(-2.9, -1.4, 14.0, "THIS IS NOT\nA MINE"),
		_tin(3.3, -1.5, -12.0, "PRIVATE SAUNA\n85 °C\n24 / 7"),
	]


func _more_crypto(s: Dictionary, _dice: RandomNumberGenerator) -> void:
	_patch(s, Vector2(0.2, -1.6), Vector2(3.4, 1.6), &"earth")
	_light(s, Vector3(-1.3, 0.9, -1.8), Color("7dff9a"), 4.5, 0.8)


func _drone(_dice: RandomNumberGenerator) -> Array[Dictionary]:
	return [
		_p(&"drone_crashed", -0.35, -1.25, 24.0, {"up": 3.15, "pitch": -16.0, "roll": 14.0}),
		_tin(1.7, -1.5, -10.0, "LOST DRONE\nanswers to\n\"recalculating\""),
	]


func _more_drone(s: Dictionary, dice: RandomNumberGenerator) -> void:
	trees.append({"piece": &"tree_round", "xf": spots.ground(local(s, Vector2(0, 0.4)), dice.randf() * TAU, 1.12), "color": TREES[0]})
	spots.claim(local(s, Vector2(0, 0.4)), 0.7)
	solids.append({"xf": spots.ground(local(s, Vector2(0, 0.4))).translated(Vector3.UP * 1.5), "size": Vector3(0.45, 3.0, 0.45)})


func _mast(_dice: RandomNumberGenerator) -> Array[Dictionary]:
	var out: Array[Dictionary] = [_p(&"radio_mast", 0.8, 1.0, 8.0)]
	_line(out, &"palisade", Vector2(-1.9, -1.5), Vector2(2.9, -1.5))
	_line(out, &"palisade", Vector2(3.9, -1.2), Vector2(3.9, 3.6))
	out.append(_p(&"watch_post", -3.4, 0.6, 28.0))
	out.append(_board(-2.7, -2.4, 10.0, "THE BIRDS WORK\nFOR THE CLOUD"))
	out.append(_tin(0.4, -2.0, -4.0, "NO SIGNAL\nBEYOND THIS\nPOINT"))
	out.append(_tin(1.9, -2.1, 6.0, "WE COUNT\nTHE BLINKS"))
	return out


func _more_mast(s: Dictionary, _dice: RandomNumberGenerator) -> void:
	_patch(s, Vector2(-2.6, 0.2), Vector2(2.0, 1.7), &"earth")


func _bus(_dice: RandomNumberGenerator) -> Array[Dictionary]:
	return [
		_p(&"founder_bus", 0.4, 1.0, 3.0, {"tint": MINT}),
		_p(&"pitch_board", -2.9, -1.7, 16.0, {"texts": [_t(Vector3(0.20, 0.29, -0.036), "DAY 412\nstill pre-revenue", Vector2(0.62, 0.24), INK, {"pivot": Vector3(0, 1.20, 0.065), "pitch": 8.0})]}),
		_board(3.6, -1.7, -10.0, "WE ARE NOT LOST\nWE PIVOTED"),
	]


func _more_bus(s: Dictionary, _dice: RandomNumberGenerator) -> void:
	_patch(s, Vector2(0.2, -0.8), Vector2(4.4, 1.7), &"earth")


const TRACK := Vector2(5.4, 3.0)     ## Rundkurs der Lieferroboter (halbe Maße)

func _robots(_dice: RandomNumberGenerator) -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		_p(&"test_desk", 0.2, 0.4, 170.0), _p(&"test_ramp", 2.6, 0.9, 80.0),
		_p(&"delivery_robot", -2.1, 0.7, 64.0, {"up": 0.30, "roll": 96.0, "tint": BLUE}),
		_wide(-4.3, -4.7, 8.0, "ROBOT TESTING", "please do not tip the robots"),
		_board(5.6, -4.6, -8.0, "0 DAYS SINCE\nLAST INCIDENT"),
	]
	for i in 10:
		var a := i * TAU / 10.0
		out.append(_p(&"test_cone", cos(a) * (TRACK.x + 1.1), sin(a) * (TRACK.y + 1.0), i * 40.0))
	return out


## Wegpunkte des Rundkurses.
func _lap(s: Dictionary) -> PackedVector2Array:
	var way := PackedVector2Array()
	for i in 16:
		var a := i * TAU / 16.0
		way.append(local(s, Vector2(cos(a) * TRACK.x, sin(a) * TRACK.y + sin(a * 3.0) * 0.35)))
	return way


func _more_robots(s: Dictionary, _dice: RandomNumberGenerator) -> void:
	var way := _lap(s)
	movers.append({"kind": &"rover", "model": &"delivery_robot", "tint": Color("d9d6cc"), "track": Track.new(self, way), "period": 60.0, "stops": 3, "scene": s.key,
		"xf": Transform3D(Basis(), Vector3(way[0].x, 0, way[0].y))})
	# Dieser hier rennt seit Wochen gegen die Rampe
	var stuck := _part_xf(s, _p(&"delivery_robot", 3.9, 1.12, 80.0))
	movers.append({"kind": &"stuck", "model": &"delivery_robot", "tint": RUST_RED, "xf": stuck, "scene": s.key})
	var ring := {"pos": s.pos, "yaw": s.yaw, "half": TRACK + Vector2(0.62, 0.62), "hole": TRACK - Vector2(0.62, 0.62), "surface": &"gravel", "seed": patches.size(), "scene": s.key}
	patches.append(ring)


func _trench(_dice: RandomNumberGenerator) -> Array[Dictionary]:
	var out: Array[Dictionary] = [_p(&"trench_start", -6.0, 0.6, 180.0)]
	_line(out, &"trench", Vector2(-6.0, 0.6), Vector2(3.0, 0.6))
	out.append(_p(&"trench_end", 3.0, 0.6))
	out.append(_p(&"fiber_box", 8.4, 0.6))
	out.append(_p(&"cable_drum", -8.7, 0.5, 90.0, {"file": INDUSTRY, "tint": Color("ab6d5c")}))
	out.append(_wide(0.4, -1.7, 4.0, "FIBER IS COMING", "any day now, since 2019"))
	out.append(_tin(6.4, -0.9, -8.0, "BUDGET\nENDS HERE"))
	return out


func _commit(_dice: RandomNumberGenerator) -> Array[Dictionary]:
	return [
		_p(&"first_commit", 0.3, 0.5, 0.0, {"texts": [
			_t(Vector3(-0.05, 0.98, -0.548), "First commit", Vector2(1.45, 0.32), CARVED),
			_t(Vector3(-0.05, 0.62, -0.548), "\"it works on my rock\"", Vector2(1.15, 0.15), CARVED)]}),
		_board(-2.5, -0.9, 12.0, "DO NOT\nREVERT"),
	]


func _more_commit(s: Dictionary, _dice: RandomNumberGenerator) -> void:
	_patch(s, Vector2(0.2, -1.1), Vector2(1.9, 1.1), &"gravel")


# --- Tiere, Boden, Licht --------------------------------------------------------------------------

## Jedes Tier bekommt sein eigenes Feld der Koppel und darin einen Rundweg, der nichts streift.
func _herd(s: Dictionary, dice: RandomNumberGenerator, kind: StringName, count: int, half: Vector2, clear: float) -> void:
	var animals: Array[Dictionary] = []
	var cols := ceili(count / 2.0)
	var cell := Vector2((half.x - clear) * 2.0 / cols, half.y - clear)
	for i in count:
		var corner := Vector2(-half.x + clear + (i % cols) * cell.x, -half.y + clear + (i / cols) * cell.y)
		for _try in 24:
			var way := PackedVector2Array()
			for turn in 4:
				var a := (turn + dice.randf_range(-0.25, 0.25)) * TAU / 4.0
				way.append(local(s, corner + cell * (Vector2(0.5, 0.5) + Vector2.from_angle(a) * dice.randf_range(0.2, 0.42))))
			if not _way_free(way, clear * 0.62):
				continue
			animals.append({"track": Track.new(self, way), "period": [200.0, 240.0, 300.0][i % 3], "shift": dice.randf(), "tone": dice.randf(), "size": dice.randf_range(0.92, 1.05)})
			break
	herds.append({"kind": kind, "tint": COWS[int(_count.get(s.id, 0)) % COWS.size()] if kind == &"cow" else WOOL, "animals": animals, "scene": s.key, "pos": Vector3(s.pos.x, ground_at(s.pos), s.pos.y)})


func _way_free(way: PackedVector2Array, radius: float) -> bool:
	for i in way.size():
		for t: float in [0.0, 0.33, 0.66]:
			var p := Track.on_curve(way, i, t)
			if spots.is_taken(p, radius):
				return false
	return true


func _patch(s: Dictionary, at: Vector2, half: Vector2, surface: StringName) -> void:
	patches.append({"pos": local(s, at), "yaw": s.yaw, "half": half, "surface": surface, "seed": patches.size(), "scene": s.key})


func _light(s: Dictionary, at: Vector3, color: Color, reach: float, energy: float) -> void:
	var p := local(s, Vector2(at.x, at.z))
	lights.append({"pos": Vector3(p.x, ground_at(p) + at.y, p.y), "color": color, "range": reach, "energy": energy})


# --- Fahrbahnrand ---------------------------------------------------------------------------------

func _roadside() -> void:
	var left := CAMERAS
	for ri in layout.roads.roads.size():
		var r: Dictionary = layout.roads.roads[ri]
		if r.kind != RoadNetwork.COUNTRY:
			continue
		for mark: Array in KM:
			if mark[0] < float(r.length) - 20.0:
				_edge(ri, mark[0], 1.0, &"km_stone", [_t(Vector3(0, 0.36, -0.124), mark[1], Vector2(0.32, 0.22)), _t(Vector3(0, 0.18, -0.124), "METERS", Vector2(0.26, 0.08))])
		var s := 330.0
		while s < float(r.length) - 60.0:
			_edge(ri, s, -1.0, &"emergency_phone", [_t(Vector3(0, 0.53, -0.145), "HOLD THE LINE\n(est. 47 min)", Vector2(0.27, 0.10))])
			s += PHONE_STEP
		if left > 0 and float(r.length) > 300.0 and _speed_trap(ri):
			left -= 1


## Kleines Teil neben der Fahrbahn; passt es nicht, ein Stück weiter vorn oder hinten.
func _edge(ri: int, s: float, side: float, model: StringName, lines: Array) -> bool:
	var r: Dictionary = layout.roads.roads[ri]
	for shift: float in [0.0, 6.0, -6.0, 13.0, -13.0]:
		var at := s + shift
		if at < 25.0 or at > float(r.length) - 25.0 or _span(ri, at) or not _off_junction(ri, at, 14.0):
			continue
		# Leitpfosten stehen im festen Abstand (StreetPlan); nicht direkt davor oder dahinter
		if absf(fposmod(at, StreetPlan.POST_STEP) - StreetPlan.POST_STEP * 0.5) < 2.2:
			continue
		var c := layout.roads.point_at(ri, at)
		var out := layout.roads.direction_at(ri, at).orthogonal() * side
		var p := c + out * (float(r.half) + EDGE)
		var size: Vector3 = SIZES[model]
		if _on_lot(p) or _span_room(p) < SPAN_EDGE or not spots.is_free(p, maxf(size.x, size.z) * 0.5, 0.5, -1.0):
			continue
		# Wo es daneben hinuntergeht, stehen Leitplanken; am steilen Hang ist kein Platz
		var beyond := c + out * (float(r.half) + EDGE + 4.0)
		if absf(layout.height(beyond.x, beyond.y) - layout.height(p.x, p.y)) > 1.4:
			continue
		var xf := spots.ground(p, facing(-out))
		_put("%s %d %d" % [model, ri, int(at)], {"model": model, "texts": lines}, xf)
		if model == &"speed_camera":
			cameras.append({"pos": xf.origin, "xf": xf})
		return true
	return false


## Ein Blitzer gehört ans Ende einer langen Geraden: dort, wo man gerade zu schnell geworden ist.
func _speed_trap(ri: int) -> bool:
	var s := 60.0 + CAMERA_STRAIGHT
	while s < float(layout.roads.roads[ri].length) - 60.0:
		var d := layout.roads.direction_at(ri, s)
		if d.dot(layout.roads.direction_at(ri, s - CAMERA_STRAIGHT)) > 0.985 and d.dot(layout.roads.direction_at(ri, s - CAMERA_STRAIGHT * 0.5)) > 0.985:
			if _edge(ri, s, 1.0, &"speed_camera", []):
				return true
		s += 30.0
	return false


## Geschlossener Weg auf dem Gelände: glatte Kurve durch die Punkte, vorab abgetastet.
class Track:
	const STEPS := 12                ## Stützstellen je Abschnitt
	var points := PackedVector3Array()
	var reach := PackedFloat32Array()    ## Weg bis zur Stützstelle
	var legs: int
	var length := 0.0

	func _init(plan: CountryPlan, way: PackedVector2Array) -> void:
		legs = way.size()
		for i in legs:
			for k in STEPS:
				var p := on_curve(way, i, float(k) / STEPS)
				points.append(Vector3(p.x, plan.ground_at(p), p.y))
		for i in points.size():
			reach.append(length)
			length += Vector2(points[i].x, points[i].z).distance_to(on_curve(way, i / STEPS + (1 if i % STEPS == STEPS - 1 else 0), float((i + 1) % STEPS) / STEPS))

	## Alles als einfache Felder, und zurück (WorldBake).
	func fields() -> Array:
		return [points, reach, legs, length]

	static func of(from: Array) -> Track:
		var t := Track.new(null, PackedVector2Array())
		t.points = from[0]
		t.reach = from[1]
		t.legs = from[2]
		t.length = from[3]
		return t

	## Punkt auf der Kurve zwischen Wegpunkt i und dem nächsten.
	static func on_curve(way: PackedVector2Array, i: int, t: float) -> Vector2:
		var n := way.size()
		return way[i % n].cubic_interpolate(way[(i + 1) % n], way[(i + n - 1) % n], way[(i + 2) % n], t)

	## Lage bei leg (0 bis legs, mit Bruchteil): {"pos", "dir" (waagerecht), "slope", "way"}
	func at(leg: float) -> Dictionary:
		var f := fposmod(leg, legs) * STEPS
		var i := int(f) % points.size()
		var j := (i + 1) % points.size()
		var a := points[i]
		var b := points[j]
		var t := f - int(f)
		var before := points[(i + points.size() - 1) % points.size()]
		var after := points[(j + 1) % points.size()]
		var dir := (b - before).lerp(after - a, t)
		var flat := Vector2(dir.x, dir.z)
		var end := reach[j] if j > 0 else length
		return {"pos": a.lerp(b, t), "dir": flat.normalized(), "slope": dir.y / maxf(flat.length(), 0.01), "way": lerpf(reach[i], end, t)}
