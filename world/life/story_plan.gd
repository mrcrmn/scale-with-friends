class_name StoryPlan
extends RefCounted
## Wer wohnt in Valley County, und was sieht man davon? Ohne Nodes und reproduzierbar aus dem TownPlan:
## je Wohnhaus ein Haushalt (Stories, Nachbarn nie dieselbe Geschichte) mit Hausnummer und Fassade, und
## für jedes Gebäude, auch Büros, Läden und Hallen, die Fenster mit Zimmer, Licht und Bewohnern.
##
## Scenery fragt beim Bauen je Wandteil custom() ab; TownLife zeichnet Fassadenteile und Bewohner.

const R := Stories.Room
const NEAR := 75.0               ## so weit auseinander steht dieselbe Geschichte mindestens, wenn es geht
const HUM := 130.0               ## bis hier hört man die Garage
const EDGE := 0.3                ## empfindlicher als das: beschwert sich
const FORTY_TWO := Vector2(-8.2, 4.4)    ## Vorderseite von Nr. 42 (garage.glb)
const SHOP_FLOOR := 0.0
const HALL_SCALE := 2.2          ## Hallenfenster zeigen ein Regal in Hallengröße

var homes := {}                  ## id der Parzelle → Household
var facades := {}                ## id der Parzelle → FacadePlan
var tenants := {}                ## id eines Bürohauses → Array[String], je Geschoss
var doris: Household
var windows := WindowTable.new()
var _index := {}                 ## "id|Seite|Geschoss|Modul" → Nummer des Fensters
var _walks := {}                 ## id der Parzelle → Array[PackedVector2Array], siehe on_walk()


## Der Plan zur Karte; mehrere Stellen brauchen ihn, gerechnet wird er einmal.
static func of(town: TownPlan) -> StoryPlan:
	if not town.has_meta(&"stories"):
		town.set_meta(&"stories", StoryPlan.new(town))
	return town.get_meta(&"stories")


func _init(town: TownPlan) -> void:
	var houses := town.of_kind(&"house")
	var types := GardenPlan.assign(houses)
	var stories := assign(houses, types)
	var numbers := house_numbers(town, houses)
	for i in houses.size():
		var lot := houses[i]
		var home := Household.new(stories[i], int(lot.seed))
		home.number = numbers[i]
		home.upset = float(home.data.mood) >= EDGE and Vector2(lot.pos).length() < HUM
		homes[lot.id] = home
		facades[lot.id] = FacadePlan.new(lot, home, room_in_front(town, lot) < 4.0, side_gaps(town, lot))
		_house_windows(lot)
	doris = Household.new(&"doris", 42)
	doris.number = 42
	doris.upset = true
	for lot in town.lots:
		match lot.kind:
			&"office": _office(lot)
			&"cafe", &"diner": _cafe(lot)
			&"shack": _shack(lot)
			&"warehouse", &"factory": _warehouse(lot)


## Steht oder geht hier (Weltkarte) jemand, der in der Nähe wohnt? Laternen und Möbel halten Abstand.
func on_walk(town: TownPlan, p: Vector2, margin := 0.5) -> bool:
	for lot in town.lots:
		if not facades.has(lot.id) or Vector2(lot.pos).distance_to(p) > 14.0:
			continue
		for way: PackedVector2Array in walks(lot):
			for i in way.size() - 1:
				if Geometry2D.get_closest_point_to_segment(p, way[i], way[i + 1]).distance_to(p) < margin:
					return true
	return false


## Wege der Bewohner von der Haustür zu ihren Plätzen auf der Weltkarte.
func walks(lot: Dictionary) -> Array:
	if not _walks.has(lot.id):
		var facade: FacadePlan = facades[lot.id]
		var xf := Transform2D(-float(lot.yaw), Vector2(lot.pos))
		var out := []
		for spot: Dictionary in Errands.of(facade.home, facade).spots.values():
			var flat := PackedVector2Array()
			for q: Vector3 in spot.way:
				flat.append(xf * Vector2(q.x, q.z))
			out.append(flat)
		_walks[lot.id] = out
	return _walks[lot.id]


# --- Verteilung -------------------------------------------------------------------------------

## Geschichte je Haus: passt zum Gartentyp, gleiche Geschichten weit auseinander und gleich oft.
static func assign(houses: Array[Dictionary], types: Array[StringName]) -> Array[StringName]:
	var out: Array[StringName] = []
	var count := {}
	for i in houses.size():
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([int(houses[i].seed), 5])
		var best := &""
		var best_cost := INF
		for id in Stories.of_type(types[i]):
			var cost := float(count.get(id, 0)) * 60.0 + rng.randf() * 20.0
			for k in i:
				if out[k] == id:
					cost += maxf(0.0, NEAR - Vector2(houses[k].pos).distance_to(houses[i].pos)) * 10.0
			if cost < best_cost:
				best = id
				best_cost = cost
		out.append(best)
		count[best] = int(count.get(best, 0)) + 1
	return out


## Hausnummern je Straße: eine Seite gerade, die andere ungerade. An der Main Street zählt alles von
## Nr. 42 aus, dem Haus neben der Garage.
static func house_numbers(town: TownPlan, houses: Array[Dictionary]) -> Array[int]:
	var rows := {}               # Straße und Seite → [[Strecke, Haus], …]
	var roads := town.layout.roads
	for i in houses.size():
		var door := Vector2(houses[i].pos) + TownPlan.front(houses[i]) * (float(houses[i].size.y) * 0.5 + 2.0)
		var hit := roads.nearest(door.x, door.y)
		var road := int(hit.road)
		var s := float(hit.s)
		var even := false
		if road >= 0:
			var ahead := roads.point_at(road, s + 1.0) - roads.point_at(road, s - 1.0)
			even = ahead.cross(TownPlan.front(houses[i])) > 0.0
		var key := Vector2i(road, 0 if even else 1)
		if not rows.has(key):
			rows[key] = []
		rows[key].append([s, i])
	var garage := roads.nearest(FORTY_TWO.x, FORTY_TWO.y + 4.0)
	var out: Array[int] = []
	out.resize(houses.size())
	for key: Vector2i in rows:
		var row: Array = rows[key]
		row.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var at := 0
		if key.x == int(garage.road):
			while at < row.size() and float(row[at][0]) < float(garage.s):
				at += 1
		var base := 42 if key.x == int(garage.road) else 2
		for k in row.size():
			var step := k - at + (1 if key.x == int(garage.road) and key.y == 0 and k >= at else 0)
			out[row[k][1]] = maxi(1, base + step * 2 + (1 if key.y == 1 else 0))
	return out


## Freier Platz zwischen Vorderwand und Fahrbahn.
static func room_in_front(town: TownPlan, lot: Dictionary) -> float:
	var ahead := TownPlan.front(lot)
	var out := 0.5
	while out < 8.0:
		var p := Vector2(lot.pos) + ahead * (float(lot.size.y) * 0.5 + out)
		if town.layout.roads.on_road(p.x, p.y):
			return out
		out += 0.5
	return out


## Platz bis zum Nachbarhaus links und rechts (von der Straße aus).
static func side_gaps(town: TownPlan, lot: Dictionary) -> Vector2:
	var out := Vector2(9, 9)
	var right := Vector2(cos(float(lot.yaw)), -sin(float(lot.yaw)))
	for other in town.lots:
		if is_same(other, lot) or Vector2(other.pos).distance_to(lot.pos) > 40.0:
			continue
		var foot := TownPlan.footprint(other)
		for k in 2:
			var dir := right * (-1.0 if k == 0 else 1.0)
			for d: float in [0.5, 1.5, 2.5, 4.0, 6.0]:
				for back: float in [-0.35, 0.0, 0.35]:
					var p := Vector2(lot.pos) + dir * (float(lot.size.x) * 0.5 + d) + TownPlan.front(lot) * float(lot.size.y) * back
					if foot.has_point(p):
						out[k] = minf(out[k], d)
	return out


# --- Fenster ----------------------------------------------------------------------------------

## Zusatzdaten für ein Wandteil der Kulisse (INSTANCE_CUSTOM der Shader in world/life).
func custom(lot: Dictionary, side: int, f: int, module: int) -> Color:
	var id: String = lot.get("id", "")
	var index: int = _index.get("%s|%d|%d|%d" % [id, side, f, module], 0)
	if not homes.has(id):
		return WindowTable.custom(index)
	var home: Household = homes[id]
	var edge: float = (facades[id] as FacadePlan).fresh.get(Vector3i(side, f, module), 0.0)
	return WindowTable.custom(index, home.door, home.data.get("fresh", Color.TRANSPARENT), home.style, edge)


func _add(lot: Dictionary, side: int, f: int, module: int, window: Dictionary) -> void:
	_index["%s|%d|%d|%d" % [lot.id, side, f, module]] = windows.add(window)


## Seite 4 rechter und 5 linker Giebel, 6 Dachgauben.
func _house_windows(lot: Dictionary) -> void:
	var home: Household = homes[lot.id]
	var facade: FacadePlan = facades[lot.id]
	var k := 0
	for key: Vector3i in facade.walls:
		var piece: StringName = facade.walls[key]
		if not WindowTable.PANES.has(piece):
			continue
		_add(lot, key.x, key.y, key.z, window_of(home, piece, key.x, key.y, key.z, k, lot.floors))
		k += 1
	for side in 2:
		_add(lot, 4 + side, 0, 0, window_of(home, facade.gable, 4, 9, side, k + side, lot.floors))
	for i in facade.dormers.size():
		_add(lot, 6, 0, i, window_of(home, &"dormer", 6, 9, i, k + 2 + i, lot.floors))


## Ein Fenster eines Haushalts. f = 9: Dachboden.
static func window_of(home: Household, piece: StringName, side: int, f: int, module: int, k: int, floors: int) -> Dictionary:
	var rng := home._rng(400 + k)
	var d := home.data
	var pane: Vector4 = WindowTable.PANES[piece]
	var is_door := String(piece).begins_with("wall_door")
	var pool: Array = d.down if f == 0 else d.up
	var room: int = R.HALL if is_door else R.ATTIC if f == 9 else pool[(module + (0 if side == 0 else side + 1)) % pool.size()]
	if piece == &"wall_small" and room not in [R.RIG, R.SIGNALS, R.JUNGLE]:
		room = R.HALL
	var drape: int = d.drapes[k % d.drapes.size()]
	if is_door or f == 9 and drape != Stories.Drape.FOIL:
		drape = Stories.Drape.NONE
	var sills: Array = d.sill
	var out := {
		"room": room, "mirror": rng.randf() < 0.5, "pane": pane, "lamp": home.lamp(room, k), "tv": home.television(room, k),
		"drape": drape, "cloth": d.cloth[k % d.cloth.size()], "shut": home.drawn(drape, room, k),
		"seed": rng.randf(), "upset": home.upset and side == 0 and not is_door and f != 9, "porch": home.porch_light(),
	}
	if f == 9:                                              # Dachboden: Boden auf Traufhöhe, niedriger Raum
		out.scale = 0.85
		out.ground = -0.1
	if not is_door and piece != &"wall_tall" and f != 9 and drape not in [Stories.Drape.PLASTIC, Stories.Drape.BOARDS, Stories.Drape.FOIL]:
		out.sill = sills[k % sills.size()]
		out.sill_x = rng.randf_range(-0.28, 0.28) * (pane.z - pane.x)
		if out.sill in [Stories.Sill.CAT_ORANGE, Stories.Sill.CAT_DARK, Stories.Sill.CAT_ASLEEP]:
			var from := rng.randf_range(5.0, 11.0)          # Katzen wechseln den Platz, wann sie wollen
			out.cat = Vector2(from, fposmod(from + rng.randf_range(9.0, 16.0), 24.0))
	# Wer im Fenster steht: vorn je Geschoss ein Platz, der erste oben, damit man ihn über dem Zaun sieht
	var seen: Array = d.seen
	if side == 0 and not is_door and f != 9 and not seen.is_empty():
		var slot := (floors - 1 - f) + (0 if module % 2 == 0 else 2)
		if slot < seen.size() or rng.randf() < 0.3:
			var who: Array = seen[slot % seen.size()]
			var person: Array = d.people[slot % d.people.size()]
			out.merge({"cast": who[0], "move": who[1], "seen": Vector2(who[2], fposmod(who[3], 24.0)), "place": rng.randf(),
				"skin": person[0], "hat": Color("5f6f94") if slot % 2 == 0 else Color("b8584a")})
	return out


## Büro: je Geschoss ein Mieter. Abends geht die Putzkolonne von unten nach oben durch, und irgendwo
## brennt bis zwei Uhr Licht, weil jemand noch ein Deck fertig macht.
func _office(lot: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(lot.seed), 11])
	var names: Array[String] = []
	var from := rng.randi() % Stories.TENANTS.size()
	for f in int(lot.floors):
		names.append(Stories.TENANTS[(from + f * 5) % Stories.TENANTS.size()])
	tenants[lot.id] = names
	var late := Vector3i(0, int(lot.floors) - 1, rng.randi() % maxi(1, int(lot.size.x / TownPlan.MODULE)))
	for f in int(lot.floors):
		var empty := names[f].contains("vacated")
		var home_time := rng.randf_range(17.2, 19.4)
		var clean := 21.6 + f * 0.5
		for side in 4:
			var count := int((lot.size.x if side % 2 == 0 else lot.size.y) / TownPlan.MODULE)
			for i in count:
				var door := side == 0 and f == 0 and i == count / 2
				var w := {"room": R.HALL if door else R.MEETING if rng.randf() < 0.22 else R.OFFICE, "mirror": rng.randf() < 0.5,
					"pane": WindowTable.PANES[&"wall_door" if door else &"wall_office"], "seed": rng.randf(), "porch": Vector2(20.0, 6.0),
					"lamp": Household._times(rng.randf_range(7.2, 8.8), home_time + rng.randf_range(-0.8, 1.6), clean + i * 0.04, clean + 0.5 + i * 0.04),
					"cloth": Color("d5d6d2"), "drape": Stories.Drape.SLATS if rng.randf() < 0.35 else Stories.Drape.NONE,
					"sill": [Stories.Sill.PLANT, Stories.Sill.CACTUS, Stories.Sill.TROPHY][rng.randi() % 3] if rng.randf() < 0.3 and not door else -1,
					"sill_x": rng.randf_range(-0.8, 0.8)}
				if empty:
					w.merge({"room": R.MOVING, "lamp": Vector4.ZERO, "drape": Stories.Drape.NONE, "sill": -1}, true)
				elif Vector3i(side, f, i) == late:
					w.merge({"lamp": Household._times(8.0, 2.1), "cast": Stories.Cast.WALK, "move": Stories.Move.PACE, "seen": Vector2(9.0, 2.0),
						"skin": Color("a89fb4"), "hat": Color("4f6f9c"), "drape": Stories.Drape.NONE}, true)
				elif not door and rng.randf() < 0.22:
					w.merge({"cast": [Stories.Cast.WALK, Stories.Cast.WALK, Stories.Cast.WATERING, Stories.Cast.WAVE][rng.randi() % 4],
						"move": Stories.Move.PACE, "seen": Vector2(rng.randf_range(8.5, 11.0), home_time - rng.randf()),
						"skin": Household.new(&"doris", 1).data.people[0][0].lerp(Color("8fa3b0"), rng.randf()), "hat": Color("6a7a9c")})
				_add(lot, side, f, i, w)


## Café (6–18 Uhr) und Diner (immer offen).
func _cafe(lot: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(lot.seed), 12])
	var always: bool = lot.kind == &"diner"
	for side in 4:
		var count := int((lot.size.x if side % 2 == 0 else lot.size.y) / TownPlan.MODULE)
		for i in count:
			var door := side == 0 and i == count / 2
			var w := {"room": R.CAFE if side != 2 else R.STORE, "mirror": i % 2 == 1, "seed": rng.randf(),
				"pane": WindowTable.PANES[&"wall_door" if door else &"wall_shop" if side == 0 else &"wall_window"],
				"lamp": Vector4(0.0, 24.0, 0.0, 0.0) if always else Vector4(5.6, 18.4, 0.0, 0.0), "porch": Vector2(20.0, 6.0) if always else Vector2(5.0, 22.5)}
			if side == 0 and not door:
				w.merge({"cast": Stories.Cast.WALK if i % 2 == 0 else Stories.Cast.WAVE, "move": Stories.Move.PACE if i % 2 == 0 else Stories.Move.SWAY,
					"seen": Vector2(0.0, 24.0) if always else Vector2(6.0, 18.0), "skin": Color("b89a86"), "hat": Color("a8483c")})
			_add(lot, side, 0, i, w)


## Hütte in der Wüste: jemand funkt.
func _shack(lot: Dictionary) -> void:
	for side in 4:
		for i in int((lot.size.x if side % 2 == 0 else lot.size.y) / TownPlan.MODULE):
			_add(lot, side, 0, i, {"room": R.SIGNALS if side == 0 else R.BEDROOM, "lamp": Vector4(19.0, 3.0, 0.0, 0.0), "seed": 0.3 * i, "porch": Vector2(20.0, 6.0),
				"drape": Stories.Drape.BLIND if i == 0 else Stories.Drape.NONE, "cloth": Color("c9a46a"), "sill": Stories.Sill.CACTUS,
				"cast": Stories.Cast.BINOCULARS if side == 0 and i == 0 else -1, "seen": Vector2(8.0, 23.0), "skin": Color("b0a07c"), "hat": Color("8a5a3c")})


## Halle: tagsüber Betrieb. Nachts zieht der Wachmann mit dem Licht von Fenster zu Fenster; die Fabrik
## arbeitet in zwei Schichten.
func _warehouse(lot: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(lot.seed), 13])
	var rows := 2 if lot.kind == &"factory" else 1
	var round := 0
	for r in rows:
		for side in 4:
			for i in int((lot.size.x if side % 2 == 0 else lot.size.y) / TownPlan.MODULE):
				var patrol := 22.5 + fposmod(round * 0.17, 5.0)
				round += 1
				_add(lot, side, r, i, {"room": R.STORE, "mirror": rng.randf() < 0.5, "pane": WindowTable.PANES[&"hall_window"], "scale": HALL_SCALE,
					"ground": SHOP_FLOOR, "lamp": Vector4(5.5, 22.3, 0.0, 0.0) if rows == 2 else Household._times(6.4 + rng.randf(), 17.6 + rng.randf(), patrol, patrol + 0.25),
					"seed": rng.randf(), "porch": Vector2(20.2, 5.8)})
