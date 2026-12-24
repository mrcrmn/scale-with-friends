class_name IndustryPlan
extends RefCounted
## Was in Gewerbegebiet, Industriegebiet und Hafen herumsteht, ohne Nodes und damit testbar: kleine
## Gruppen, die zusammen etwas erzählen (Stapler vor der Lieferung, Schrott neben der Mulde, Baustelle
## mit Bauschild), an Hallenwänden, an der Straße und am Kai. Alle Plätze kommen aus TownPlan,
## ValleyLayout und DecorSpots; auf einer neuen Karte rücken die Gruppen von selbst mit.
##
## items: {"file", "model", "xf", "solid", "tint", "group", "cluster", "floats"} (cluster = was zusammen steht und
## als ein Netz gezeichnet wird), dazu nach Bedarf "look" und "look_file": die Ausführung, die Variants für
## dieses Stück ausgesucht hat (Maße und Kollision bleiben die von „model“); texts: {"xf", "text", "size", "color", "width"}

const DECOR := "industry_decor.glb"
const LOGISTICS := "logistics.glb"
const TOOLS := "tools.glb"

const ZONES: Array[StringName] = [&"gewerbegebiet", &"industrie", &"hafen"]
const ROAD_GAP := 2.2            ## Gehweg und Bankett bleiben frei
const WALL_GAP := 0.12           ## Luft zwischen Wand und Rückseite
const DOOR_HALF := 4.6           ## halbe Breite der freien Zufahrt vor einem Hallentor
const DOOR_REACH := 16.0
const LEVEL := 0.07              ## so viel darf der Boden unter einem Teil ansteigen

## Maße je Modell (Breite x, Höhe, Tiefe z) für Platzsuche und Kollision
const SIZES := {
	&"pallet_stack": Vector3(1.25, 1.02, 0.85), &"pallet_lean": Vector3(1.25, 1.05, 1.5), &"drum": Vector3(0.6, 0.88, 0.6),
	&"mesh_box": Vector3(1.24, 0.97, 0.83), &"mesh_box_scrap": Vector3(1.24, 0.97, 0.83), &"pipe_bundle": Vector3(3.1, 0.9, 1.2),
	&"cable_drum": Vector3(0.86, 1.3, 1.3), &"wood_crate": Vector3(1.24, 0.9, 0.95), &"tire_stack": Vector3(0.72, 0.9, 0.72),
	&"tool_trolley": Vector3(0.78, 0.95, 0.48), &"gas_rack": Vector3(1.36, 1.5, 0.52), &"skip": Vector3(3.42, 1.45, 1.95),
	&"site_toilet": Vector3(1.2, 2.3, 1.2), &"site_fence": Vector3(3.64, 2.0, 0.72), &"site_fence_tarp": Vector3(3.64, 2.0, 0.72),
	&"barrier": Vector3(2.0, 1.0, 0.8), &"warn_lamp": Vector3(0.2, 0.3, 0.1), &"cone": Vector3(0.3, 0.5, 0.3),
	&"sign_board": Vector3(3.0, 2.8, 0.5), &"placard": Vector3(0.7, 1.35, 0.1), &"wall_sign": Vector3(0.9, 2.05, 0.1),
	&"gabelstapler": Vector3(1.16, 2.1, 2.4), &"hubwagen": Vector3(0.56, 1.2, 1.62), &"sackkarre": Vector3(0.56, 1.2, 0.56),
	&"europalette": Vector3(1.2, 0.144, 0.8), &"palette_server": Vector3(1.22, 1.05, 0.82), &"kabeltrommel": Vector3(0.36, 0.45, 0.3),
	&"feuerloescher": Vector3(0.24, 0.58, 0.2),
}
## Zu klein oder zu dünn zum Dagegenlaufen
const SOFT: Array[StringName] = [&"warn_lamp", &"cone", &"placard", &"wall_sign", &"kabeltrommel", &"feuerloescher", &"europalette", &"sackkarre"]
const FILES := {&"gabelstapler": LOGISTICS, &"hubwagen": LOGISTICS, &"sackkarre": LOGISTICS, &"europalette": TOOLS,
	&"palette_server": TOOLS, &"kabeltrommel": TOOLS, &"feuerloescher": TOOLS}
## Gegenstände aus tools.glb haben den Ursprung in der Mitte: so hoch liegt sie über dem Boden
const LIFT := {&"europalette": 0.072, &"palette_server": 0.545, &"kabeltrommel": 0.23, &"feuerloescher": 0.288}

const DRUMS: Array[Color] = [Color("5b7f95"), Color("b07a58"), Color("66836a"), Color("8b9196")]
const PIPES: Array[Color] = [Color("bd8560"), Color("555b66"), Color("6f8a9d")]
const CABLES: Array[Color] = [Color("3a3d47"), Color("ab6d5c"), Color("5f8390")]
const SKIPS: Array[Color] = [Color("64866d"), Color("c0a160"), Color("5f7f95")]
const CARDBOARD := Color("c79f78")
const SCRAP := Color("b9b4a4")
const TARP := Color("e4e6e4")
const TOILETS: Array[Color] = [Color("5a8aa0"), Color("6b9072")]

## Teile je Gruppe: [Modell, x entlang der Wand, Abstand der Mitte von der Wand, Drehung in Grad, Höhe, Größe].
## Blick und Vorderseite zeigen von der Wand weg.
const GROUPS := {
	&"pallets": [[&"pallet_stack", -1.35, 0.60, 2.0], [&"pallet_stack", 0.02, 0.62, -3.0], [&"pallet_lean", 1.45, 0.72, 1.0]],
	&"drums": [[&"europalette", -0.85, 0.58, 1.0], [&"drum", -1.15, 0.57, 20.0, 0.144], [&"drum", -0.54, 0.60, -15.0, 0.144],
		[&"drum", 0.20, 0.45, 8.0], [&"drum", 0.86, 0.50, -30.0], [&"drum", 0.50, 1.08, 12.0]],
	&"cages": [[&"mesh_box", -0.72, 0.60, 1.0], [&"mesh_box", -0.70, 0.62, -2.0, 0.97], [&"mesh_box_scrap", 0.68, 0.66, 4.0]],
	&"pipes": [[&"pipe_bundle", -1.10, 0.82, 0.0], [&"cable_drum", 1.10, 0.90, 6.0], [&"cable_drum", 1.95, 0.62, -10.0, 0.0, 0.62]],
	&"crates": [[&"wood_crate", -0.95, 0.66, 2.0], [&"wood_crate", 0.42, 0.70, -5.0], [&"wood_crate", -0.25, 0.66, 9.0, 0.90], [&"sackkarre", 1.50, 0.62, 14.0]],
	&"forklift": [[&"gabelstapler", -0.55, 1.05, -90.0], [&"palette_server", 1.02, 1.05, -90.0]],
	&"jack": [[&"hubwagen", -0.70, 0.80, -90.0], [&"palette_server", -0.57, 0.80, 0.0], [&"pallet_stack", 1.05, 0.62, 3.0]],
	&"workshop": [[&"feuerloescher", -2.02, 0.24, 0.0], [&"tool_trolley", -1.38, 0.42, 5.0], [&"gas_rack", -0.10, 0.42, 0.0],
		[&"tire_stack", 1.14, 0.55, 0.0], [&"kabeltrommel", 1.85, 0.42, 25.0]],
	&"skip": [[&"skip", -0.55, 1.18, 1.0], [&"mesh_box_scrap", 2.05, 0.80, -6.0]],
}
## Je Zone: was an der Vorderseite neben dem Tor und was an den Seiten stehen darf (reihum)
const FRONT := {
	&"gewerbegebiet": [&"workshop", &"jack", &"crates", &"pallets"],
	&"industrie": [&"drums", &"workshop", &"cages", &"pipes"],
	&"hafen": [&"jack", &"crates", &"cages", &"pallets"],
}
const SIDE := {
	&"gewerbegebiet": [&"forklift", &"pallets", &"skip", &"cages", &"pipes"],
	&"industrie": [&"skip", &"forklift", &"pipes", &"pallets", &"drums"],
	&"hafen": [&"forklift", &"pallets", &"pipes", &"drums"],
}

## Bauplatz: gleiche Schreibweise, Mitte der Rückseite ist (0, 0), vorn liegt die Straße
const SITE_SIZE := Vector2(11.4, 8.6)
const SITE := [
	[&"site_fence_tarp", -3.72, 7.90, 0.0], [&"site_fence_tarp", -0.20, 7.90, 0.0], [&"site_fence", -5.45, 6.05, 90.0], [&"site_fence", -5.45, 2.52, 90.0],
	[&"sign_board", 3.45, 7.35, 0.0], [&"barrier", 5.25, 6.10, -86.0], [&"barrier", 5.30, 3.80, -92.0], [&"cone", 5.30, 7.75, 10.0], [&"cone", 5.25, 2.40, 0.0], [&"wall_sign", 5.15, 8.42, -8.0],
	[&"site_toilet", -4.30, 0.95, 0.0], [&"skip", -0.75, 1.40, 3.0], [&"pipe_bundle", 3.30, 1.10, -4.0], [&"cable_drum", 3.70, 3.30, 14.0], [&"cable_drum", 2.55, 3.05, -20.0, 0.0, 0.62],
	[&"pallet_stack", -3.80, 3.30, 80.0], [&"tool_trolley", -2.60, 2.95, -20.0],
]
const PROTEST := [
	[&"placard", -1.75, 0.50, 9.0], [&"placard", -0.88, 0.95, -4.0], [&"placard", 0.02, 0.45, 5.0], [&"placard", 0.92, 1.00, -8.0], [&"placard", 1.80, 0.52, -13.0],
]
const PROTEST_COLORS: Array[Color] = [Color("e8cf62"), Color("e9e5da"), Color("e2937f"), Color("9fc3d6"), Color("e9e5da")]

## Bauschilder: [Zeile im farbigen Balken, große Zeile, Kleingedrucktes, Farbe]
const BOARDS := [
	["FUTURE HOME OF", "Hyperscale\nHollow", "900 megawatts of ambition. Parking for four.", Color("5b918f")],
	["PUBLIC FUNDING AT WORK", "This sign cost\n40% of the grant", "The rest went into the opening buffet.", Color("62799e")],
	["COMING SOON*", "Data Center\nNo. 7", "*as soon as No. 6 has found a power outlet", Color("b06f60")],
]
const TARPS := ["SORRY FOR THE NOISE\nit gets louder", "BUILDING THE CLOUD\none truck of concrete at a time", "NOW HIRING\nhumans (temporary)"]
const PLACARDS := ["HANDS OFF\nOUR WATTS", "HUMMING IS\nNOT A JOB", "MY KETTLE\nWAS HERE FIRST", "WE WERE TOLD\nSERVERS BRING\nDRINKS", "NOT IN MY\nBACK-END",
	"SAVE THE\nRIVER, COOL IT\nYOURSELF", "ASK YOUR AI\nWHO PAYS\nTHE BILL", "1 PROMPT =\n1 SAD FISH", "STOP\nSCALING\nWITHOUT US"]
const NOTICES := [["DO NOT FEED\nTHE GULLS", "They are venture-backed."], ["HARD HATS\nREQUIRED", "Soft launches only."], ["CCTV IN USE", "Watched by one intern."]]

var town: TownPlan
var layout: ValleyLayout
var spots: DecorSpots
var items: Array[Dictionary] = []
var texts: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _variants: Variants
var _keep: Array[Rect2] = []     ## Zufahrten, Bauplätze, Parks
const QUAY_CLUSTER := 40.0       ## so breit ist ein Stück Kai, das zusammen gezeichnet wird

var _count := 0                  ## Gruppen bisher
var _turn := {}                  ## Zone/Liste → nächster Eintrag


func _init(free_spots: DecorSpots, seed_value := 77) -> void:
	spots = free_spots
	town = spots.town
	layout = town.layout
	_rng.seed = seed_value
	_variants = Variants.new(seed_value)
	WorldBake.plan("industry", self, [&"items", &"texts"], _place_all, spots)


func _place_all() -> void:
	_keep = keep_clear(town)
	for zone in ZONES:
		if not layout.flat(zone).is_empty():
			_building_site(zone)
			_halls(zone)
	_quay()
	for it in items:
		if not it.has("form"):
			_dress(it)


## Ausführung des Stücks: anders als bei den Nachbarn, und nichts Offenes unter einem Stapel.
func _dress(it: Dictionary) -> void:
	var o: Vector3 = it.xf.origin
	var loaded := items.any(func(other: Dictionary) -> bool:
		var d: Vector3 = other.xf.origin - o
		return other.cluster == it.cluster and d.y > 0.3 and Vector2(d.x, d.z).length() < 0.8)
	_variants.disguise(it, "tint", layout.flat_at(o.x, o.z), loaded)


func in_group(group: StringName) -> Array[Dictionary]:
	return items.filter(func(it: Dictionary) -> bool: return it.group == group)


## Alles, was fest steht, nach Gruppen, die beieinander stehen.
func clusters() -> Array[Array]:
	var by := {}
	for it in items:
		if it.floats:
			continue
		if not by.has(it.cluster):
			by[it.cluster] = []
		by[it.cluster].append(it)
	var out: Array[Array] = []
	out.assign(by.values())
	return out


# --- Freihalten ---------------------------------------------------------------------------------

## Zufahrten vor Toren und Türen; dazu Flächen, die der Stadtplan für später freihält.
static func keep_clear(plan: TownPlan) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for lot in plan.lots:
		var half := 0.0
		match lot.kind:
			&"warehouse", &"factory", &"substation":
				half = DOOR_HALF
			&"office", &"cafe", &"house", &"diner", &"shack", &"store":
				half = 2.2
		if half <= 0.0:
			continue
		var n := TownPlan.front(lot)
		var r := Vector2(-n.y, n.x)
		var a: Vector2 = Vector2(lot.pos) + n * (float(lot.size.y) * 0.5)
		var b := a + n * (DOOR_REACH if half > 3.0 else 8.0)
		out.append(Rect2(a - r * half, Vector2.ZERO).expand(a + r * half).expand(b - r * half).expand(b + r * half))
	# Neuere Karten kennen Bauplätze, Plätze und Parks (TownPlan.PLOTS, OPEN, PARK)
	var known := (TownPlan as GDScript).get_script_constant_map()
	for p: Dictionary in known.get("PLOTS", []):
		var box := Rect2(Vector2(p.center) - Vector2(p.size) * 0.5, p.size)
		out.append(box.grow(1.5))
		if p.has("access"):
			out.append(Rect2(box.get_center(), Vector2.ZERO).expand(p.access).grow(5.0))
	for box: Rect2 in known.get("OPEN", []):
		out.append(box)
	if known.has("PARK"):
		out.append(known.PARK)
	return out


func _free(p: Vector2, radius: float, road_gap: float, lot_gap: float) -> bool:
	var box := Rect2(p - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
	for r in _keep:
		if r.intersects(box):
			return false
	return spots.is_free(p, radius, road_gap, lot_gap)


## Kreise, die die Grundfläche eines Teils abdecken (x, z, Radius).
static func circles(size: Vector3, xf: Transform3D) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var s := xf.basis.get_scale().x
	var long := maxf(size.x, size.z) * s
	var wide := minf(size.x, size.z) * s
	var axis := (xf.basis.x if size.x >= size.z else xf.basis.z).normalized()
	var n := maxi(1, ceili(long / maxf(wide, 0.4)))
	var r := wide * 0.5
	for i in n:
		var t := 0.0 if n == 1 else lerpf(-0.5, 0.5, float(i) / float(n - 1)) * maxf(long - wide, 0.0)
		out.append(Vector3(xf.origin.x + axis.x * t, xf.origin.z + axis.z * t, r))
	return out


# --- Gruppen ------------------------------------------------------------------------------------

## Stellt eine Gruppe auf, wenn jedes Teil Platz hat, sonst nichts. at = Punkt an der Wand,
## out = Richtung von der Wand weg.
func place(group: StringName, parts: Array, at: Vector2, out: Vector2, road_gap := ROAD_GAP, lot_gap := 0.05) -> Array[Dictionary]:
	var made: Array[Dictionary] = []
	var taken: Array[Vector3] = []
	var facing := Basis(Vector3.UP, atan2(-out.x, -out.y))
	var base := layout.height(at.x + out.x * 0.8, at.y + out.y * 0.8)
	for part: Array in parts:
		var model: StringName = part[0]
		var size: Vector3 = SIZES[model]
		var up: float = part[4] if part.size() > 4 else 0.0
		var scale: float = part[5] if part.size() > 5 else 1.0
		var side := Vector2(-out.y, out.x)
		var p: Vector2 = at + side * float(part[1]) + out * (float(part[2]) + WALL_GAP)
		var xf := Transform3D(facing * Basis(Vector3.UP, deg_to_rad(part[3])), Vector3(p.x, 0.0, p.y))
		xf.basis = xf.basis.scaled(Vector3.ONE * scale)
		var low := INF
		for c in circles(size, xf):
			for corner: Vector2 in [Vector2.ZERO, Vector2(c.z, 0), Vector2(-c.z, 0), Vector2(0, c.z), Vector2(0, -c.z)]:
				var h := layout.height(c.x + corner.x, c.y + corner.y)
				low = minf(low, h)
				if absf(h - base) > LEVEL:
					return []
			if up == 0.0 and not _free(Vector2(c.x, c.y), c.z, road_gap, lot_gap):
				return []
			taken.append(c)
		xf.origin.y = low + up + float(LIFT.get(model, 0.0)) * scale
		made.append({"file": FILES.get(model, DECOR), "model": model, "xf": xf, "group": group, "cluster": "%s %d" % [group, _count], "floats": false,
			"solid": Vector3.ZERO if model in SOFT else size, "tint": _tint(model)})
	for c in taken:
		spots.claim(Vector2(c.x, c.y), c.z)
	items.append_array(made)
	_count += 1
	return made


func _tint(model: StringName) -> Color:
	match model:
		&"drum":
			return _pick(DRUMS)
		&"pipe_bundle":
			return _pick(PIPES)
		&"cable_drum":
			return _pick(CABLES)
		&"skip":
			return _pick(SKIPS)
		&"site_toilet":
			return _pick(TOILETS)
		&"palette_server":
			return CARDBOARD
		&"mesh_box_scrap":
			return SCRAP
		&"site_fence_tarp":
			return TARP
	return Color.WHITE


func _pick(from: Array) -> Variant:
	return from[_rng.randi() % from.size()]


## Reihum aus einer Liste, damit nicht zweimal dasselbe nebeneinander steht.
func _next(key: String, list: Array) -> StringName:
	var i: int = _turn.get(key, 0)
	_turn[key] = i + 1
	return list[i % list.size()]


## An jeder Halle: eine Gruppe neben dem Tor, eine je Seite, manchmal eine hinten.
func _halls(zone: StringName) -> void:
	for lot in town.in_zone(zone):
		if lot.kind not in [&"warehouse", &"factory"]:
			continue
		var n := TownPlan.front(lot)
		var r := Vector2(-n.y, n.x)
		var w: float = lot.size.x
		var d: float = lot.size.y
		var center := Vector2(lot.pos)
		var first := -1.0 if _rng.randf() < 0.5 else 1.0
		for s: float in [first, -first]:
			if _try(zone, "front", FRONT[zone], center + n * d * 0.5 + r * s * (w * 0.5 - 2.9), n):
				break
		for s: float in [first, -first]:
			_try(zone, "side", SIDE[zone], center + r * s * w * 0.5 + n * _rng.randf_range(0.05, 0.25) * d, r * s)
		if _rng.randf() < 0.4:
			_try(zone, "side", SIDE[zone], center - n * d * 0.5 + r * first * w * 0.2, -n)


func _try(zone: StringName, key: String, list: Array, at: Vector2, out: Vector2) -> bool:
	for attempt in 3:
		var group := _next("%s/%s" % [zone, key], list)
		if not place(group, GROUPS[group], at, out).is_empty():
			return true
	return false


# --- Baustelle, Protest -----------------------------------------------------------------------------

## Eine Baustelle je Zone: ebene freie Fläche nah an einer Straße, Bauschild und Plane zur Straße.
func _building_site(zone: StringName) -> void:
	var f := layout.flat(zone)
	var c: Vector2 = f.center
	var half: Vector2 = f.half
	var middle := Vector2.ZERO
	var lots := town.in_zone(zone)
	for lot in lots:
		middle += Vector2(lot.pos) / lots.size()
	# Raster über die Fläche, von der Mitte der Zone nach außen: der erste freie Platz gewinnt
	var points: Array[Vector2] = []
	var x := c.x - half.x + 8.0
	while x < c.x + half.x - 8.0:
		var z := c.y - half.y + 8.0
		while z < c.y + half.y - 8.0:
			points.append(Vector2(x, z))
			z += 6.0
		x += 6.0
	points.sort_custom(func(p: Vector2, q: Vector2) -> bool:
		var dp := p.distance_squared_to(middle)
		var dq := q.distance_squared_to(middle)
		return dp < dq if dp != dq else p < q)
	var best := {}
	for p in points:
		var out := _to_road(p, SITE_SIZE.y * 0.5 + ROAD_GAP, SITE_SIZE.y * 0.5 + 9.0)
		if out != Vector2.ZERO and _site_free(p, out):
			best = {"pos": p, "out": out}
			break
	if best.is_empty():
		return
	var out: Vector2 = best.out
	var back: Vector2 = Vector2(best.pos) - out * SITE_SIZE.y * 0.5
	var i := ZONES.find(zone)
	var made := place(&"site", SITE, back, out)
	if made.is_empty():
		return
	for it in made:
		match it.model:
			&"sign_board":
				var b: Array = BOARDS[i % BOARDS.size()]
				it.tint = b[3]
				_write(it.xf, Vector3(0, 2.645, -0.042), b[0], 72, Color("fbf8f2"), 2.8)
				_write(it.xf, Vector3(0, 1.88, -0.030), b[1], 128, Color("33313d"), 2.8)
				_write(it.xf, Vector3(0, 1.13, -0.030), b[2], 38, Color("5a5866"), 2.8)
			&"wall_sign":
				_notice(it, NOTICES[1 + i % (NOTICES.size() - 1)], Color("b98a3e"))
			&"barrier":
				_dress(it)
				for s: float in [-1.0, 1.0]:
					_add(&"warn_lamp", it.xf * Transform3D(Basis(), it.form.light * Vector3(s, 1, 1)), &"site")
					items[-1].cluster = it.cluster
	var tarps := made.filter(func(it: Dictionary) -> bool: return it.model == &"site_fence_tarp")
	_write(tarps[0].xf, Vector3(0, 1.15, -0.062), TARPS[i % TARPS.size()], 60, Color("3f6f73"), 3.1)
	_write(tarps[1].xf, Vector3(0, 1.15, -0.062), TARPS[(i + 1) % TARPS.size()], 60, Color("3f6f73"), 3.1)
	# Der Bürgerprotest steht daneben, ordentlich angemeldet
	var side := Vector2(-out.y, out.x)
	for s: float in [-1.0, 1.0]:
		var signs := place(&"protest", PROTEST, Vector2(best.pos) + side * s * (SITE_SIZE.x * 0.5 + 3.2) + out * (SITE_SIZE.y * 0.5 - 1.6), out, 1.2)
		if signs.is_empty():
			continue
		for k in signs.size():
			signs[k].tint = PROTEST_COLORS[k % PROTEST_COLORS.size()]
			signs[k].xf = signs[k].xf * Transform3D(Basis(Vector3.BACK, _rng.randf_range(-0.09, 0.09)), Vector3(0, -0.04, 0))
			_write(signs[k].xf, Vector3(0, 1.10, -0.0145), PLACARDS[(i * PROTEST.size() + k) % PLACARDS.size()], 30, Color("33313d"), 0.72)
		break


## Richtung (Achse) zur nächsten Straße, wenn ihr Rand zwischen near und far liegt, sonst null.
func _to_road(p: Vector2, near: float, far: float) -> Vector2:
	var hit := layout.roads.nearest(p.x, p.y)
	if int(hit.road) < 0:
		return Vector2.ZERO
	var d := float(hit.dist) - float(layout.roads.roads[hit.road].half)
	if d < near or d > far:
		return Vector2.ZERO
	var to := layout.roads.point_at(hit.road, float(hit.s)) - p
	return Vector2(signf(to.x), 0) if absf(to.x) > absf(to.y) else Vector2(0, signf(to.y))


func _site_free(p: Vector2, out: Vector2) -> bool:
	var side := Vector2(-out.y, out.x)
	var base := layout.height(p.x, p.y)
	for u: float in [0.0, -1.0, 1.0, -0.5, 0.5]:
		for v: float in [0.0, -1.0, 1.0, -0.33, 0.33]:
			var q := p + side * u * (SITE_SIZE.x * 0.5 - 0.4) + out * v * (SITE_SIZE.y * 0.5 - 0.2)
			if absf(layout.height(q.x, q.y) - base) > LEVEL or not _free(q, 1.0, 1.0, 1.0):
				return false
	return true


# --- Kai ------------------------------------------------------------------------------------------

## Poller (genau um die alten Zylinder aus Scenery), Festmacher, Tauwerk, Möwen, Bojen und Dalben.
func _quay() -> void:
	var b: Dictionary = ValleyLayout.BASIN
	var c: Vector2 = b.center
	var half: Vector2 = b.half
	var south := c.y + half.y
	var top := quay_top()
	var to_water := Basis(Vector3.UP, PI)      # Taue gehen über die Kante ins Becken (-Z)
	var i := 0
	var x := c.x - half.x + 4.0
	while x < c.x + half.x:
		var roped := i % 3 == 1
		_add(&"bollard_rope" if roped else &"bollard", Transform3D(to_water if roped else Basis(), Vector3(x, top, south + 0.6)), &"quay", Color.WHITE, Vector3(0.62, 0.58, 0.62))
		if roped:
			_add(&"rope_coil", Transform3D(Basis(Vector3.UP, x), Vector3(x + 1.5, top, south + 0.85)), &"quay")
		if i % 4 == 2:
			_add(&"gull", Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.9, 0.9)), Vector3(x, top + 0.575, south + 0.6)), &"quay")
		elif i % 4 == 0:
			for k in _rng.randi_range(1, 3):
				_add(&"gull", Transform3D(Basis(Vector3.UP, _rng.randf_range(-1.4, 1.4)), Vector3(x + 3.0 + k * 0.9, top, south + _rng.randf_range(0.35, 0.9))), &"quay")
		x += 12.0
		i += 1
	_add(&"wall_sign", Transform3D(Basis(Vector3.UP, PI), Vector3(c.x - half.x + 9.4, top, south + 2.5)), &"quay")
	_notice(items[-1], NOTICES[0], Color("62799e"))
	# Dalben vor den Ecken, darauf Möwen; Fahrwassertonnen zeigen den Weg hinaus auf den See
	var water := ValleyLayout.WATER_LEVEL
	for s: float in [-1.0, 1.0]:
		for z: float in [south - 7.0, c.y - half.y * 0.15]:
			var p := Vector2(c.x + s * (half.x - 5.0), z)
			if _deep(p):
				_add(&"pile", Transform3D(Basis(Vector3.UP, p.x), Vector3(p.x, water, p.y)), &"water", Color.WHITE, Vector3(0.7, 1.2, 0.7))
				_add(&"gull", Transform3D(Basis(Vector3.UP, _rng.randf_range(-3, 3)), Vector3(p.x, water + 1.27, p.y) + Basis(Vector3.UP, p.x) * Vector3(-0.084, 0, -0.1455)), &"water")
		for z: float in [c.y - half.y * 0.55, c.y - half.y - 22.0]:
			var p := Vector2(c.x + s * half.x * 0.42, z)
			if _deep(p):
				_add(&"buoy", Transform3D(Basis(Vector3.UP, 0.4 * s), Vector3(p.x, water, p.y)), &"water", Color("b55f55") if s < 0.0 else Color("638a6c"), Vector3.ZERO, true)
	for k in 5:
		var p := Vector2(c.x - half.x * 0.7 + k * half.x * 0.35, south - 11.0 - (k % 2) * 3.0)
		if _deep(p):
			_add(&"buoy_ball", Transform3D(Basis(Vector3.UP, k), Vector3(p.x, water, p.y)), &"water", Color("cd8a56") if k % 2 == 0 else Color("e6e2d6"), Vector3.ZERO, true)


## Hinweistafel am Rohrpfosten beschriften.
func _notice(it: Dictionary, text: Array, frame: Color) -> void:
	it.tint = frame
	_write(it.xf, Vector3(0, 1.80, -0.0175), text[0], 40, Color("33313d"), 0.82)
	_write(it.xf, Vector3(0, 1.53, -0.0175), text[1], 20, Color("5a5866"), 0.82)


## Oberkante der Kaimauer (Scenery._quay: Mauer bis 1,3, darauf die helle Kante).
static func quay_top() -> float:
	return 1.44


func _deep(p: Vector2) -> bool:
	return layout.height(p.x, p.y) < ValleyLayout.WATER_LEVEL - 1.4


# --- Hilfen ---------------------------------------------------------------------------------------

func _add(model: StringName, xf: Transform3D, group: StringName, tint := Color.WHITE, solid := Vector3.ZERO, floats := false) -> void:
	var near := "%s %d %d" % [group, floori(xf.origin.x / QUAY_CLUSTER), floori(xf.origin.z / QUAY_CLUSTER)]
	items.append({"file": DECOR, "model": model, "xf": xf, "group": group, "cluster": near, "tint": tint, "solid": solid, "floats": floats})


## Schrift vor eine Fläche, die nach -Z zeigt. width = Platz in Metern, längere Zeilen werden kleiner.
func _write(on: Transform3D, at: Vector3, text: String, size: int, color: Color, width: float) -> void:
	texts.append({"xf": on * Transform3D(Basis(Vector3.UP, PI), at), "text": text, "size": size, "color": color, "width": width})
