class_name ShopsPlan
extends RefCounted
## Was die Läden und Stände wo aufstellen, ohne Szene testbar. ShopsDecor zeichnet daraus die Modelle,
## ShopsLife bewegt Blobs, Licht und Steppenläufer.
##
## Jeder Ort hat einen Rahmen: Ursprung auf dem Boden in der Mitte der Vorderseite, +Z zur Straße,
## +X nach rechts, wenn man von der Straße darauf schaut. Alle Orte folgen aus Parzellen, Händler und
## Straßennetz, nichts steht auf festen Weltkoordinaten.

enum Act { IDLE, SERVE, CHAT, SIT, WAIT }

## Sichtweiten: Kleinkram, Möbel, Weithinsichtbares
const NEAR := 30.0
const MID := 90.0
const FAR := 420.0

const RED := Color("dc4646")
const TEAL := Color("45a89e")
const BLUE := Color("5b8fcf")
const YELLOW := Color("f0b840")
const GREEN := Color("6fae62")
const VIOLET := Color("8f7cc8")
const ORANGE := Color("ea8a4b")
const CREAM := Color("efe4cf")
const PAVING := Color("d9b79a")

const SHOP_FRONT := 4.0            ## Front des Händlers in seinen Koordinaten (Shop.position + 4 m)
const ADS: Array[StringName] = [&"ad_omen", &"ad_thrift", &"ad_ode", &"ad_verdia", &"ad_grokk", &"ad_here"]
const BOARDS := 7
const BOARD_GAP := 210.0           ## Mindestabstand zweier Plakatwände
const BOARDS_PER_ROAD := 2
const STEP := 1.5                 ## Schrittweite der Platzsuche entlang der Straße
const JUNCTION_GAP := 32.0         ## Stände bleiben weg von Kreuzungen und Wegweisern

var spots: DecorSpots
var items: Array[Dictionary] = []          ## {model, xf, color, solid, sight, site}
var cloths: Array[Dictionary] = []         ## {model, xf, color}: weht oder tanzt im Shader
var labels: Array[Dictionary] = []         ## {id, text, xf, height, color, width}
var people: Array[Dictionary] = []         ## {xf, color, hat, act, site}
var lamps: Array[Dictionary] = []          ## {pos, color, reach, energy}: nur im Dunkeln an
var boards: Array[Dictionary] = []         ## {xf, ad}
var weeds: Array[Dictionary] = []          ## {path: PackedVector3Array, speed, phase}
var sites := {}                            ## Name → Rahmen (Transform3D)
var _claims: Array[Vector3] = []
var _site := &""


func _init(free_spots: DecorSpots) -> void:
	spots = free_spots
	_store()
	for lot in spots.town.of_kind(&"cafe"):
		_cafe(lot)
	for lot in spots.town.of_kind(&"diner"):
		_diner(lot)
	_food_mile()
	_market()
	_ice_cream()
	_news()
	_billboards()


# --- Händler „Blitzbyte“ ------------------------------------------------------------------------

func _store() -> void:
	var f := Transform3D(Basis(Vector3.UP, PI), TownPlan.SHOP + Vector3(0, 0, SHOP_FRONT))
	_open(&"store", f)
	# Auslage vor den beiden Schaufenstern, dahinter bleibt der Blick in den Laden frei
	_put(&"display_boxes", f, -3.45, 0.27, {"solid": Vector3(3.4, 0.9, 0.42)})
	_put(&"display_pc", f, 3.45, 0.27, {"solid": Vector3(3.4, 0.9, 0.42)})
	_say(f, -3.45, 0.27, Vector3(0.0, 0.72, -0.1065), tr("VERDIA V9\n$ 2,199 (was: $ 2,200)"), 0.036, Palette.INK, 0.32)
	_say(f, -3.45, 0.27, Vector3(-0.62, 0.40, -0.2480), tr("CABLES $ 3"), 0.055, Palette.WHITE)
	_say(f, 3.45, 0.27, Vector3(0.35, 0.355, -0.2125), tr("DEMO PC\nPlease stop mining on it."), 0.042, Palette.INK)
	for s: float in [-1.0, 1.0]:
		_put(&"sale_star", f, s * 3.5, 0.02, {"up": 2.46, "color": RED if s < 0.0 else BLUE, "claim": 0.0})
	_say(f, -3.5, 0.02, Vector3(0, -0.50, -0.153), tr("1%\nOFF!"), 0.19, Palette.WHITE)
	_say(f, 3.5, 0.02, Vector3(0, -0.50, -0.153), tr("NEW!\n(ish)"), 0.16, Palette.WHITE)
	# Links: Warteschlange für die nächsten Karten, wer ganz vorn stehen will, campt
	for x: float in [-6.85, -8.25]:
		for k in 3:
			_put(&"queue_post", f, x, -0.6 - k * 1.5, {"solid": Vector3(0.2, 1.0, 0.2), "sight": NEAR})
			if k < 2:
				_put(&"queue_belt", f, x, -0.6 - k * 1.5, {"turn": -PI * 0.5, "color": RED, "sight": NEAR, "claim": 0.0})
	_put(&"queue_sign", f, -8.95, -0.35, {"solid": Vector3(0.4, 1.7, 0.2)})
	_say(f, -8.95, -0.35, Vector3(0, 1.46, -0.0215), tr("NEXT GPU DROP:\nSOON™\nLine starts here"), 0.085, Palette.INK, 0.72)
	_person(f, -7.55, -1.5, 0.15, GREEN, &"beanie", Act.WAIT, &"store")
	_put(&"camp_chair", f, -7.55, -3.3, {"turn": -0.12, "color": BLUE})
	_person(f, -7.55, -3.26, -0.12, ORANGE, &"headset", Act.SIT, &"store", 0.40)
	_put(&"tent", f, -7.7, -6.4, {"turn": 0.18, "color": ORANGE, "solid": Vector3(1.7, 1.0, 1.4), "claim": 1.3})
	# Rechts: Kabelautomat und Einkaufswagen
	_put(&"vending_cables", f, 6.8, -0.9, {"color": YELLOW, "solid": Vector3(1.0, 1.95, 0.82)})
	_put(&"cart_bay", f, 8.6, -2.1, {"color": RED, "solid": Vector3(1.0, 0.9, 2.5), "claim": 1.4})
	for k in 5:
		_put(&"cart", f, 8.6, -2.55 + k * 0.27, {"color": RED, "sight": NEAR * 1.6, "claim": 0.0})
	_put(&"cart", f, 7.35, -2.9, {"turn": 2.2, "color": RED, "sight": NEAR * 1.6, "solid": Vector3(0.6, 1.0, 0.9)})
	# Vorn am Hof, außerhalb von Abholzone und Zufahrt
	_put(&"mascot", f, 8.7, 1.5, {"turn": -0.22, "solid": Vector3(1.1, 1.6, 0.3)})
	_put(&"a_board", f, -9.6, 1.9, {"turn": 0.3, "color": BLUE})
	_say_leaning(f, -9.6, 1.9, 0.3, -0.31, tr("GPUs in stock!\n(two of them)"), 0.075, Palette.INK, 0.54)
	for flag: Array in [[-11.2, 1.7, RED], [-12.5, 1.3, YELLOW], [10.6, 1.5, BLUE], [12.0, 1.1, RED]]:
		if _put(&"flag_pole", f, flag[0], flag[1], {"solid": Vector3(0.3, 1.0, 0.3)}):
			_cloth(&"flag_cloth", f, flag[0], flag[1], flag[2])
	if _put(&"tube_fan", f, -15.0, -1.4, {"color": BLUE, "solid": Vector3(0.9, 0.8, 0.9), "claim": 1.0}):
		_cloth(&"tube_man", f, -15.0, -1.4, ORANGE)      # Abstand zum Ampelmast
	_flush()


# --- Café „Bean There“ --------------------------------------------------------------------------

func _cafe(lot: Dictionary) -> void:
	var f := _front(lot)
	_open(&"cafe", f)
	# Tür bei x = 1,5; ihr Weg zur Straße bleibt frei. Die Tische bei x = ±3,6 stellt Scenery auf.
	for k in 18:
		_put(&"patio", f, -5.0 + (k % 9) * 2.0, 1.02 + (k / 9) * 2.0, {"color": PAVING, "claim": 0.0, "sight": FAR})
	_put(&"coffee_bar", f, -1.75, 1.42, {"solid": Vector3(2.7, 1.05, 0.72), "claim": 1.4})
	_person(f, -1.55, 0.72, 0.0, GREEN, &"cap", Act.SERVE, &"cafe")
	_person(f, -2.65, 2.6, PI + 0.45, VIOLET, &"beanie", Act.IDLE, &"cafe")
	_put(&"high_table", f, 5.25, 1.15, {"solid": Vector3(0.5, 1.1, 0.5)})
	_person(f, 4.42, 0.95, PI - 1.35, YELLOW, &"", Act.CHAT, &"cafe")
	_person(f, 6.08, 0.95, PI + 1.35, BLUE, &"propeller", Act.CHAT, &"cafe")
	for t: Array in [[7.9, 1.75, RED], [11.0, 2.0, TEAL]]:
		var x: float = t[0]
		var z: float = t[1]
		if not _put(&"bistro_table", f, x, z, {"turn": PI, "solid": Vector3(0.6, 0.76, 0.6), "claim": 1.5}):
			continue
		_put(&"parasol", f, x + 0.95, z - 0.55, {"color": t[2], "solid": Vector3(0.3, 2.0, 0.3), "claim": 0.0})
		# Die Tischmodelle schauen zur Hauswand: Wer am Laptop sitzt, sieht zur Straße
		_put(&"cafe_chair", f, x, z - 0.74, {"color": t[2], "claim": 0.0})
		_put(&"cafe_chair", f, x - 0.72, z + 0.25, {"turn": 1.25, "color": t[2], "claim": 0.0})
	if _has(&"bistro_table", f, 7.9, 1.75):
		_person(f, 7.9, 1.01, 0.0, ORANGE, &"headset", Act.SIT, &"cafe", 0.44)
	_put(&"chalk_board", f, -0.15, 3.3, {"turn": 0.12})
	_say_leaning(f, -0.15, 3.3, 0.12, -0.33, "", 0.068, Palette.CREAM, 0.50, &"joke")
	_put(&"cargo_bike", f, -7.6, 0.75, {"turn": PI * 0.5, "color": TEAL, "solid": Vector3(0.7, 1.0, 2.5), "claim": 1.0})
	# Lichterkette rund um die Terrasse
	var posts: Array[Vector2] = [Vector2(-5.7, 3.7), Vector2(-2.3, 3.7), Vector2(3.0, 3.7), Vector2(6.6, 3.7)]
	for p in posts:
		_put(&"light_post", f, p.x, p.y, {"solid": Vector3(0.4, 2.0, 0.4)})
	for k in 3:
		_string(f, posts[k], posts[k + 1])
	_string(f, posts[0], Vector2(-5.85, 0.05))
	_string(f, posts[3], Vector2(5.85, 0.05))
	for x: float in [-4.0, 3.5]:
		_lamp(f, Vector3(x, 2.5, 2.3), Color("ffc37a"), 6.5, 1.5)
	_flush()


# --- „Mesa Diner“ --------------------------------------------------------------------------------------

func _diner(lot: Dictionary) -> void:
	var f := _front(lot)
	_open(&"diner", f)
	var half := float(lot.size.x) * 0.5
	# Pfeil zeigt auf den Eingang
	for at: Vector2 in [Vector2(2.9, 2.2), Vector2(2.9, 3.4), Vector2(4.4, 2.8), Vector2(2.9, 0.8), Vector2(5.8, 2.2), Vector2(5.8, 0.4), Vector2(7.4, 1.6)]:
		var x := half + at.x
		if not _put(&"diner_sign", f, x, at.y, {"solid": Vector3(2.9, 6.0, 0.6), "sight": FAR, "claim": 1.6}):
			continue
		for back in 2:
			_say(f, x, at.y, Vector3(0, 1.72, -0.081), tr("EAT · SLEEP · REBOOT"), 0.20, RED, 1.5, &"", back == 1)
		_lamp(f, Vector3(x - 1.3, 4.4, at.y + 1.8), Color("ff9a78"), 9.0, 2.2)
		break
	_put(&"roof_burger", f, -half + 2.2, -2.3, {"up": 3.36, "turn": 0.25, "sight": FAR, "claim": 0.0, "roof": true})
	_put(&"jukebox", f, 2.0, 0.40, {"solid": Vector3(1.0, 1.6, 0.62)})
	_lamp(f, Vector3(2.0, 1.4, 1.6), Color("ff8fb0"), 4.0, 1.2)
	for k in 2:
		_put(&"diner_booth", f, -half - 2.1, 1.1 - k * 2.1, {"solid": Vector3(2.4, 0.8, 1.3), "claim": 1.4})
	if _has(&"diner_booth", f, -half - 2.1, 1.1):
		_person(f, -half - 2.83, 1.02, -PI * 0.5 + PI, YELLOW, &"cap", Act.SIT, &"diner", 0.40)
	# Zapfsäulen: seit Jahren trocken
	var px := -half - 7.0
	for x: float in [px, px - 1.6, px + 1.0, px - 3.2, px - 4.8]:          # nichts davor, was die Säulen verdeckt
		var ahead := _spot(f, x, 4.2).origin
		if not spots.is_taken(Vector2(ahead.x, ahead.z), 1.7):
			px = x
			break
	if _put(&"pump_island", f, px, 1.6, {"solid": Vector3(3.7, 0.4, 0.84), "claim": 2.0}):
		for s: float in [-1.0, 1.0]:
			_put(&"gas_pump", f, px + s * 0.75, 1.6, {"up": 0.16, "color": TEAL if s < 0.0 else RED, "solid": Vector3(0.6, 2.0, 0.5), "claim": 0.0})
			_say(f, px + s * 0.75, 1.6, Vector3(0, 0.60, -0.2375), tr("OUT OF GAS\nsince 1987"), 0.042, Palette.INK)
	_flush()
	_tumbleweeds(f)


## Steppenläufer rollen neben der Straße am Diner vorbei.
func _tumbleweeds(f: Transform3D) -> void:
	var roads := spots.layout.roads
	var hit := _road_near(Vector2(f.origin.x, f.origin.z))
	var r: Dictionary = roads.roads[hit.road]
	for k in 3:
		var side := -1.0 if k == 1 else 1.0
		var path := PackedVector3Array()
		var s: float = clampf(hit.s - 46.0, 4.0, r.length - 4.0)
		while s < minf(hit.s + 46.0, r.length - 4.0):
			var d := roads.direction_at(hit.road, s)
			var p := roads.point_at(hit.road, s) + Vector2(-d.y, d.x) * _side_of(hit, f.origin) * side * (float(r.half) + 1.3 + k * 0.5)
			path.append(Vector3(p.x, spots.layout.height(p.x, p.y), p.y))
			s += 2.0
		if path.size() > 4:
			weeds.append({"path": path, "speed": 1.7 + k * 0.45, "phase": k * 21.0})


# --- Freie Stände ----------------------------------------------------------------------------------------

## Foodtruck zwischen Café und Händler, auf der anderen Seite des Händlers zwei Automaten.
func _food_mile() -> void:
	var shop := Vector2(TownPlan.SHOP.x, TownPlan.SHOP.z)
	var near := shop - Vector2(15.4, 0)
	for lot in spots.town.of_kind(&"cafe"):
		near = near if Vector2(lot.pos).distance_to(shop) > 60.0 else shop.lerp(lot.pos, 0.51)
	var f := _roadside(near, 2.5, 5.2)
	if f != Transform3D():
		_open(&"truck", f)
		for ahead: float in [2.6, 4.2]:                                          # Platz zum Anstehen
			var q := f * Vector3(0, 0, ahead)
			_claims.append(Vector3(q.x, q.z, 1.9))
		_put(&"food_truck", f, 0, 0, {"color": TEAL, "solid": Vector3(3.9, 2.7, 2.0), "claim": 2.7})
		_say(f, 0, 0, Vector3(-1.46, 1.72, -1.036), tr("MENU\nMicro chips … 4\nMega bites … 8\nRAM-en … 9\nServer crash … 0\nCookies:\naccept all"), 0.078, Palette.CREAM, 0.62)
		_person(f, -0.45, 0.05, 0.0, RED, &"cap", Act.SERVE, &"truck", 0.46)
		_person(f, 1.0, 2.5, PI - 0.35, BLUE, &"party", Act.IDLE, &"truck")
		_lamp(f, Vector3(-0.3, 2.2, 1.9), Color("ffc37a"), 5.5, 1.1)
		_flush()
	f = _roadside(shop + Vector2(17.0, 0), 1.2, 4.4, 14.0)
	if f != Transform3D():
		_open(&"vending", f)
		_put(&"vending_drinks", f, -0.55, 0, {"color": BLUE, "solid": Vector3(1.0, 1.95, 0.82)})
		_put(&"vending_snacks", f, 0.55, 0, {"color": RED, "solid": Vector3(1.0, 1.95, 0.82)})
		_lamp(f, Vector3(0, 1.6, 1.3), Color("fff0c8"), 3.5, 0.9)
		_flush()


## Bauernmarkt und Flohmarkt nebeneinander am Ortsrand zwischen Wohn- und Gewerbegebiet.
func _market() -> void:
	var at := Vector2(TownPlan.SHOP.x, TownPlan.SHOP.z) * Vector2(0.47, 1.0) + Vector2(0, 6)
	var rows := [[&"market_stall", RED, GREEN, &"cap"], [&"market_stall", GREEN, YELLOW, &"beanie"], [&"flea_table", VIOLET, TEAL, &"propeller"]]
	var n := 0
	for row: Array in rows:
		var f := _roadside(at, 1.75, 4.2, JUNCTION_GAP, 160.0)
		if f == Transform3D():
			continue
		n += 1
		at = Vector2(f.origin.x, f.origin.z)                       # der nächste Stand gleich daneben
		var stall: bool = row[0] == &"market_stall"
		_open(StringName("market_%d" % n) if stall else &"flea", f)
		_put(row[0], f, 0, 0, {"color": row[1], "solid": Vector3(2.6, 1.0, 1.1), "claim": 1.8})
		# Hinter dem Obst steht man auf einer Kiste, sonst sieht man nur den Hut
		if stall:
			_put(&"step_crate", f, 0.25, -1.08, {"claim": 0.0})
		_person(f, 0.25, -1.05, 0.0, row[2], row[3], Act.SERVE, &"market", 0.40 if stall else 0.0)
		if not stall:
			_say(f, 0, 0, Vector3(0, 0.59, -0.487), tr("USED PARTS\ntested (once)"), 0.105, Palette.WHITE)
		_flush()


## Eiswagen an der Straße, die dem See am nächsten kommt.
func _ice_cream() -> void:
	var f := _roadside(ValleyLayout.LAKE.center, 1.6, 4.0, 20.0, 260.0, 420.0)
	if f == Transform3D():
		return
	_open(&"ice", f)
	_put(&"ice_cart", f, 0, 0, {"color": BLUE, "solid": Vector3(1.8, 1.1, 0.9), "claim": 1.6})
	_person(f, -0.1, -0.95, 0.0, Color("e58fb1"), &"party", Act.SERVE, &"ice")
	_flush()


## Zeitungskästen: am Café, beim Händler und im Wohngebiet.
func _news() -> void:
	var near: Array[Vector2] = [Vector2(TownPlan.SHOP.x + 21.0, TownPlan.SHOP.z), Vector2(24.0, 24.0), Vector2(-62.0, 12.0)]
	for lot in spots.town.of_kind(&"cafe"):
		near.append(Vector2(lot.pos) + Vector2(-9.5, 0))
	var colors: Array[Color] = [RED, BLUE, YELLOW, GREEN]
	for i in near.size():
		var f := _roadside(near[i], 0.45, 2.7, 10.0, 60.0)
		if f == Transform3D():
			continue
		_open(StringName("news_%d" % i), f)
		_put(&"news_box", f, 0, 0, {"color": colors[i % colors.size()], "solid": Vector3(0.55, 1.25, 0.45), "sight": MID * 0.7})
		_say(f, 0, 0, Vector3(0, 1.045, -0.2455), tr("BYTE GAZETTE"), 0.045, Palette.INK)
		_say(f, 0, 0, Vector3(0, 0.915, -0.2455), "", 0.034, Palette.INK, 0.38, &"headline")
		_say(f, 0, 0, Vector3(0, 0.445, -0.2355), tr("FREE*\n*for your data"), 0.034, RED)
		_flush()


## Plakatwände an den Landstraßen und zwischen den Ortsteilen, dem Verkehr zugedreht.
func _billboards() -> void:
	var roads := spots.layout.roads
	var used: Array[Vector2] = []
	var stands: Array[Vector2] = []
	for f: Transform3D in sites.values():
		stands.append(Vector2(f.origin.x, f.origin.z))
	for ri in roads.roads.size():
		var r: Dictionary = roads.roads[ri]
		var s := 60.0
		var here := 0
		while s < float(r.length) - 60.0 and used.size() < BOARDS and here < BOARDS_PER_ROAD:
			s += 12.0
			var c := roads.point_at(ri, s)
			if used.any(func(u: Vector2) -> bool: return u.distance_to(c) < BOARD_GAP):
				continue
			if stands.any(func(u: Vector2) -> bool: return u.distance_to(c) < 45.0):
				continue
			if not spots.layout.flat_at(c.x, c.y) in [&"", &"wueste"] or _junction_near(c, JUNCTION_GAP + 10.0):
				continue
			for side: float in [1.0, -1.0]:
				var d := roads.direction_at(ri, s) * side          # Fahrtrichtung, für die hier rechts ist
				var out := Vector2(-d.y, d.x)
				var p := c + out * (float(r.half) + 5.2)
				var to := (-d * 0.84 - out * 0.54).normalized()
				if not _fits(p, 3.3, roads.height_on(ri, s), 0.55, 1.0) or not _in_view(p, to):
					continue
				used.append(p)
				here += 1
				var xf := Transform3D(Basis(Vector3.UP, atan2(-to.x, -to.y)), Vector3(p.x, _lowest(p, 2.2), p.y))
				var ad := ADS[boards.size() % ADS.size()]
				boards.append({"xf": xf, "ad": ad})
				_open(StringName("board_%d" % boards.size()), xf * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
				_item(&"billboard", xf, {"sight": FAR, "solid": Vector3(4.0, 5.0, 0.5)})
				_item(ad, xf * Transform3D(Basis(), Vector3(0, 4.15, 0.018)), {"sight": FAR})
				lamps.append({"pos": xf * Vector3(0, 3.3, -2.6), "color": Color("ffe2b0"), "reach": 6.5, "energy": 2.0})
				spots.claim(p, 3.3)
				break


# --- Werkzeuge ------------------------------------------------------------------------------------------

## Neuer Ort: Was danach aufgestellt wird, gehört zu ihm und wird zusammen gezeichnet.
func _open(site: StringName, frame: Transform3D) -> void:
	sites[site] = frame
	_site = site


## Rahmen einer Parzelle: Mitte der Vorderseite, +Z zur Straße.
func _front(lot: Dictionary) -> Transform3D:
	var b := Basis(Vector3.UP, float(lot.yaw))
	return Transform3D(b, Vector3(lot.pos.x, float(lot.height), lot.pos.y) + b.z * float(lot.size.y) * 0.5)


## Modell in einem Rahmen aufstellen, Vorderseite zur Straße. false, wenn dort schon etwas steht.
## opts: turn, up, color, solid, sight, claim (Radius; 0 = nicht prüfen), roof (steht auf dem Haus)
func _put(model: StringName, f: Transform3D, x: float, z: float, opts := {}) -> bool:
	var xf := _spot(f, x, z, float(opts.get("turn", 0.0)), float(opts.get("up", 0.0)))
	var p := Vector2(xf.origin.x, xf.origin.z)
	var r := float(opts.get("claim", 0.4))
	if r > 0.0:
		if spots.is_taken(p, r * 0.8) or spots.layout.roads.on_road(p.x, p.y, r * 0.5):
			return false
		_claims.append(Vector3(p.x, p.y, r))
	_item(model, xf, opts)
	return true


func _item(model: StringName, xf: Transform3D, opts: Dictionary) -> void:
	items.append({"model": model, "xf": xf, "color": opts.get("color", Color.WHITE), "solid": opts.get("solid", Vector3.ZERO), "sight": opts.get("sight", MID), "site": _site})


func _has(model: StringName, f: Transform3D, x: float, z: float) -> bool:
	var at := _spot(f, x, z).origin
	return items.any(func(it: Dictionary) -> bool: return it.model == model and (it.xf as Transform3D).origin.distance_to(at) < 0.1)


## Lage im Rahmen auf dem Gelände; Vorderseite (−Z im Modell) zur Straße.
func _spot(f: Transform3D, x: float, z: float, turn := 0.0, up := 0.0) -> Transform3D:
	var xf := f * Transform3D(Basis(Vector3.UP, PI + turn), Vector3(x, 0, z))
	if up < 3.0:                                                             # auf dem Dach zählt die Parzelle
		xf.origin.y = spots.layout.height(xf.origin.x, xf.origin.z)
	xf.origin.y += up
	return xf


func _cloth(model: StringName, f: Transform3D, x: float, z: float, color: Color) -> void:
	cloths.append({"model": model, "xf": _spot(f, x, z), "color": color})


## Lichterkette zwischen zwei Punkten in 2,75 m Höhe; das Modell ist 4 m lang.
func _string(f: Transform3D, a: Vector2, b: Vector2) -> void:
	var from := _spot(f, a.x, a.y, 0.0, 2.75).origin
	var to := _spot(f, b.x, b.y, 0.0, 2.75).origin
	var along := to - from
	var side := along.cross(Vector3.UP).normalized()
	_item(&"light_string", Transform3D(Basis(along / 4.0, Vector3.UP, side), from), {})


## Schrift auf der Vorderseite eines Modells; at in dessen Koordinaten.
func _say(f: Transform3D, x: float, z: float, at: Vector3, text: String, height: float, color: Color, width := 0.0, id := &"", back := false) -> void:
	for i in range(items.size() - 1, -1, -1):                                 # Höhe und Drehung vom Modell, auf dem es steht
		var o: Vector3 = (items[i].xf as Transform3D).origin
		var s := _spot(f, x, z).origin
		if Vector2(o.x - s.x, o.z - s.z).length() < 0.02:
			var own: Transform3D = items[i].xf
			_label(own * Transform3D(Basis(Vector3.UP, 0.0 if back else PI), Vector3(at.x, at.y, -at.z if back else at.z)), text, height, color, width, id)
			return


## Schrift auf der geneigten Tafel eines Klappständers; drop: Abstand unter dem Scharnier.
func _say_leaning(f: Transform3D, x: float, z: float, turn: float, drop: float, text: String, height: float, color: Color, width: float, id := &"") -> void:
	if not _has(&"a_board", f, x, z) and not _has(&"chalk_board", f, x, z):
		return
	var face := _spot(f, x, z, turn) * Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, 1.06, -0.02))
	_label(face * Transform3D(Basis(Vector3.UP, PI), Vector3(0, drop, -0.0075)), text, height, color, width, id)


func _label(xf: Transform3D, text: String, height: float, color: Color, width: float, id: StringName) -> void:
	labels.append({"id": id, "text": text, "xf": xf, "height": height, "color": color, "width": width})


## Blob im Rahmen; turn 0 = Blick zur Straße.
func _person(f: Transform3D, x: float, z: float, turn: float, color: Color, hat: StringName, act: Act, site: StringName, up := 0.0) -> void:
	var xf := _spot(f, x, z, turn, up)
	if act != Act.SIT and spots.is_taken(Vector2(xf.origin.x, xf.origin.z), 0.4):
		return
	people.append({"xf": xf, "color": color, "hat": hat, "act": act, "site": site})
	_claims.append(Vector3(xf.origin.x, xf.origin.z, 0.5))


func _lamp(f: Transform3D, at: Vector3, color: Color, reach: float, energy: float) -> void:
	lamps.append({"pos": f * at, "color": color, "reach": reach, "energy": energy})


## Plätze eines Orts erst belegen, wenn er fertig ist: Seine Teile dürfen eng beieinander stehen.
func _flush() -> void:
	for c in _claims:
		spots.claim(Vector2(c.x, c.y), c.z)
	_claims.clear()


## Freier, ebener Platz neben einer Straße, so nah wie möglich an near. Rahmen mit +Z zur Straße;
## Transform3D() = nichts gefunden. out: Abstand der Mitte vom Fahrbahnrand, reach: Weg die Straße entlang,
## away: so weit darf die Straße selbst entfernt sein.
func _roadside(near: Vector2, radius: float, out: float, gap := JUNCTION_GAP, reach := 90.0, away := 45.0) -> Transform3D:
	var roads := spots.layout.roads
	var hits: Array[Dictionary] = []
	for ri in roads.roads.size():
		var hit := roads.nearest_on(ri, near)
		if float(hit.dist) < away:
			hits.append({"road": ri, "dist": hit.dist, "s": hit.s})
	hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.dist < b.dist)
	for hit in hits:
		var r: Dictionary = roads.roads[hit.road]
		var first := _side_of(hit, Vector3(near.x, 0, near.y))
		for side: float in [first, -first]:
			for k in int(reach / STEP) * 2:
				var s: float = hit.s + ceilf(k * 0.5) * STEP * (1.0 if k % 2 == 0 else -1.0)
				if s < 8.0 or s > float(r.length) - 8.0:
					continue
				var c := roads.point_at(hit.road, s)
				if _junction_near(c, gap):
					continue
				var d := roads.direction_at(hit.road, s)
				var n := Vector2(-d.y, d.x) * side
				var p := c + n * (float(r.half) + out)
				if _fits(p, radius, roads.height_on(hit.road, s), 0.12, 0.3):
					return Transform3D(Basis(Vector3.UP, atan2(-n.x, -n.y)), Vector3(p.x, spots.layout.height(p.x, p.y), p.y))
	return Transform3D()


## Frei, auf Höhe der Straße, höchstens slack uneben und nicht vor der Front eines Hauses.
func _fits(p: Vector2, radius: float, road_height: float, slack: float, road_gap: float) -> bool:
	if not spots.is_free(p, radius, road_gap, 0.6):
		return false
	var h := spots.layout.height(p.x, p.y)
	if absf(h - road_height) > 1.3 or h - _lowest(p, radius) > slack or _highest(p, radius) - h > slack:
		return false
	for lot in spots.town.lots:
		var to := p - Vector2(lot.pos)
		var front := TownPlan.front(lot)
		var ahead := to.dot(front) - float(lot.size.y) * 0.5
		if ahead > -radius and ahead < 9.0 and absf(to.dot(Vector2(front.y, -front.x))) < float(lot.size.x) * 0.5 + radius:
			return false
	return true


## Kein Baum und kein Haus auf den ersten Metern vor einer Plakatwand.
func _in_view(p: Vector2, to: Vector2) -> bool:
	for k in 6:
		if spots.is_taken(p + to * (4.0 + k * 4.0), 2.2):
			return false
	return true


func _lowest(p: Vector2, radius: float) -> float:
	var h := spots.layout.height(p.x, p.y)
	for k in 8:
		var q := p + Vector2.from_angle(k * TAU / 8.0) * radius
		h = minf(h, spots.layout.height(q.x, q.y))
	return h


func _highest(p: Vector2, radius: float) -> float:
	var h := spots.layout.height(p.x, p.y)
	for k in 8:
		var q := p + Vector2.from_angle(k * TAU / 8.0) * radius
		h = maxf(h, spots.layout.height(q.x, q.y))
	return h


func _road_near(p: Vector2) -> Dictionary:
	var best := {"road": 0, "dist": INF, "s": 0.0}
	for ri in spots.layout.roads.roads.size():
		var hit := spots.layout.roads.nearest_on(ri, p)
		if float(hit.dist) < float(best.dist):
			best = {"road": ri, "dist": hit.dist, "s": hit.s}
	return best


## Auf welcher Seite der Straße (+1 rechts in Zählrichtung) ein Punkt liegt.
func _side_of(hit: Dictionary, at: Vector3) -> float:
	var roads := spots.layout.roads
	var d := roads.direction_at(hit.road, hit.s)
	var to := Vector2(at.x, at.z) - roads.point_at(hit.road, hit.s)
	return 1.0 if to.dot(Vector2(-d.y, d.x)) >= 0.0 else -1.0


func _junction_near(p: Vector2, gap: float) -> bool:
	return spots.layout.roads.junctions.any(func(j: Dictionary) -> bool: return Vector2(j.pos).distance_to(p) < gap)
