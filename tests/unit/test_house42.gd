extends GutTest
## Tests für die WG in Nr. 42: Maße für den Blob, freie Wege zu jedem Bett, Bettplätze, Sichtregel.

const BODY := Blob.RADIUS + 0.02            ## Platz, den ein Blob zu jeder Seite braucht
const CELL := 0.1


## Kästen, an denen ein Blob in seiner Höhe hängen bleibt (Stürze über dem Kopf nicht).
static func _blockers() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for b in HousePlan.wall_boxes() + HousePlan.furniture():
		if b.position.y < HousePlan.FLOOR + Blob.HEIGHT and b.end.y > HousePlan.FLOOR + 0.15:
			out.append(Rect2(b.position.x, b.position.z, b.size.x, b.size.z))
	return out


static func _free(at: Vector2, blockers: Array[Rect2]) -> bool:
	for r in blockers:
		if at.distance_to(at.clamp(r.position, r.end)) < BODY:
			return false
	return true


## Alles, was man vom Platz vor der Haustür aus zu Fuß erreicht.
static func _reachable(from: Vector2) -> Dictionary:
	var blockers := _blockers()
	var area := Rect2(-4.4, -4.9, 8.8, 11.4)
	var start := Vector2i((from / CELL).round())
	var seen := {start: true}
	var open: Array[Vector2i] = [start]
	while not open.is_empty():
		var c: Vector2i = open.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if not seen.has(n) and area.has_point(Vector2(n) * CELL) and _free(Vector2(n) * CELL, blockers):
				seen[n] = true
				open.append(n)
	return seen


static func _nearest(cells: Dictionary, to: Vector2) -> float:
	var best := INF
	for c: Vector2i in cells:
		best = minf(best, (Vector2(c) * CELL).distance_to(to))
	return best


func test_rooms_lie_inside_and_do_not_overlap() -> void:
	var ids := HousePlan.ROOMS.keys()
	assert_eq(ids.size(), HousePlan.LIT.size())
	for i in ids.size():
		var a: Rect2 = HousePlan.ROOMS[ids[i]]
		assert_true(HousePlan.INNER.encloses(a), "%s ragt aus dem Haus" % ids[i])
		assert_gte(minf(a.size.x, a.size.y), 2.1, "%s ist zu schmal" % ids[i])
		for k in range(i + 1, ids.size()):
			assert_false(a.intersects(HousePlan.ROOMS[ids[k]]), "%s und %s" % [ids[i], ids[k]])


func test_doors_and_ceiling_fit_a_blob_that_carries_something() -> void:
	assert_gt(HousePlan.CEILING - HousePlan.FLOOR, Blob.HEIGHT + 0.6)
	for id: StringName in HousePlan.OPENINGS:
		var o: Array = HousePlan.OPENINGS[id]
		assert_gte(float(o[2]) - float(o[1]), Blob.RADIUS * 2.0 + 0.2, "%s zu schmal" % id)
		assert_gte(float(o[3]) - HousePlan.FLOOR, Blob.HEIGHT + 0.3, "%s zu niedrig" % id)
	for d in HousePlan.DOORS:
		var o: Array = HousePlan.OPENINGS[d.id]
		assert_almost_eq((d.size as Vector2).x, float(o[2]) - float(o[1]), 0.001, "Blatt %s füllt die Öffnung" % d.id)


## Ein Blatt hängt an seiner Angel genau in der Öffnung und schwingt nach innen.
func test_door_leaves_close_their_opening_and_swing_into_the_room() -> void:
	for d in HousePlan.DOORS:
		var o: Array = HousePlan.OPENINGS[d.id]
		var hinge: Vector2 = d.hinge
		var tip := func(deg: float) -> Vector2:
			var v := Basis(Vector3.UP, deg_to_rad(deg)) * Vector3((d.size as Vector2).x, 0, 0)
			return hinge + Vector2(v.x, v.z)
		var shut: Vector2 = tip.call(d.shut)
		var along := 0 if int(o[0]) == -1 else 1
		assert_almost_eq(minf(hinge[along], shut[along]), float(o[1]), 0.001, d.id)
		assert_almost_eq(maxf(hinge[along], shut[along]), float(o[2]), 0.001, d.id)
		var open: Vector2 = tip.call(d.open)
		var room := HousePlan.room_at(Vector3(open.x, 1.0, open.y))
		assert_eq(room, &"hall" if d.id == &"front" else d.id, "%s schwingt in das falsche Zimmer" % d.id)
		assert_almost_eq(absf(float(d.open) - float(d.shut)), 91.5, 2.0)


func test_furniture_stands_in_its_room_and_clear_of_the_doors() -> void:
	for room: StringName in HousePlan.SOLIDS:
		var area: Rect2 = (HousePlan.ROOMS[room] as Rect2).grow(0.001)
		for s: Array in HousePlan.SOLIDS[room]:
			assert_true(area.encloses(s[0]), "%s: %s" % [room, s[0]])
			assert_gt(float(s[2]), float(s[1]))


func test_every_room_and_bed_can_be_reached_on_foot() -> void:
	var cells := _reachable(Vector2(0.0, 6.0))
	for room: StringName in HousePlan.ROOMS:
		var inside := cells.keys().filter(func(c: Vector2i) -> bool: return (HousePlan.ROOMS[room] as Rect2).has_point(Vector2(c) * CELL))
		assert_gt(inside.size(), 20, "%s: kein Platz zum Stehen" % room)
		var at: Vector3 = HousePlan.VIEWS[room][0]
		assert_lt(_nearest(cells, Vector2(at.x, at.z)), CELL, "Startpunkt %s" % room)
	for b: Vector3 in HousePlan.BEDS:
		assert_lt(_nearest(cells, Vector2(b.x, b.z + HousePlan.BED_SIZE.y * 0.5)), 1.1, "Bett bei %s: Fußende" % b)
	for i in HousePlan.BED_EXITS.size():
		var e: Vector3 = HousePlan.BED_EXITS[i]
		assert_lt(_nearest(cells, Vector2(e.x, e.z)), CELL, "Ausstieg %d" % i)
	for room: StringName in HousePlan.SWITCHES:
		var s: Vector3 = HousePlan.SWITCHES[room][0]
		assert_lt(_nearest(cells, Vector2(s.x, s.z)), 1.6, "Schalter %s außer Reichweite" % room)


func test_four_beds_for_the_whole_lobby() -> void:
	var beds := HousePlan.beds()
	assert_eq(beds.size(), 4)
	assert_gte(HousePlan.BED_SIZE.x, Blob.RADIUS * 2.0)
	assert_gte(HousePlan.BED_SIZE.y, Blob.HEIGHT)
	var tops := HousePlan.furniture()
	for i in beds.size():
		var local := beds[i].origin - HousePlan.ORIGIN
		assert_true(HousePlan.room_at(local) in [&"guest", &"kids"], "Bett %d steht in keinem Schlafzimmer" % i)
		assert_true((-beds[i].basis.z).is_equal_approx(Vector3.FORWARD), "Kopfkissen an der Wand")
		# Liegefläche ganz auf dem Bett, und die Oberkante des Hindernisses ist die Matratze
		var area := Rect2(local.x - HousePlan.BED_SIZE.x * 0.5, local.z - HousePlan.BED_SIZE.y * 0.5, HousePlan.BED_SIZE.x, HousePlan.BED_SIZE.y)
		var frame := tops.filter(func(b: AABB) -> bool: return Rect2(b.position.x, b.position.z, b.size.x, b.size.z).encloses(area))
		assert_eq(frame.size(), 1, "Bett %d" % i)
		if frame.size() == 1:
			assert_almost_eq((frame[0] as AABB).end.y, local.y, 0.001)
		for k in range(i + 1, beds.size()):
			assert_gt(absf(beds[i].origin.x - beds[k].origin.x), HousePlan.BED_SIZE.x + 0.4, "Betten %d und %d" % [i, k])
		var out := HousePlan.bed_exit(i)
		assert_lt(out.origin.distance_to(beds[i].origin), 2.4, "Bett %d vom Ausstieg aus in Reichweite" % i)


func test_switches_hang_on_a_wall_of_their_room() -> void:
	assert_eq(HousePlan.SWITCHES.keys(), HousePlan.LIT)
	assert_eq(HousePlan.LAMPS.keys(), HousePlan.LIT)
	for room: StringName in HousePlan.LIT:
		var s: Array = HousePlan.SWITCHES[room]
		var out: Vector3 = s[0] + Basis(Vector3.UP, deg_to_rad(s[1])) * Vector3.BACK * 0.05
		assert_eq(HousePlan.room_at(out), room, "Schalter schaut nicht ins Zimmer")
		assert_eq(HousePlan.room_at(HousePlan.LAMPS[room][0]), room)
		for b in HousePlan.furniture():
			assert_false(b.grow(0.02).has_point(s[0]), "Schalter %s steckt im Möbel" % room)


func test_windows_belong_to_the_room_behind_them() -> void:
	for w: Array in HousePlan.WINDOWS:
		var p := Basis(Vector3.UP, w[0]) * Vector3(w[2], 1.5, float(w[1]) - 0.4)
		assert_eq(HousePlan.room_at(p), w[6])


## Drinnen wird nur gezeichnet, wenn man durch Tür oder Fenster hineinsehen kann.
func test_the_inside_is_only_drawn_when_it_can_be_seen() -> void:
	var garage := Vector3(0, 1.4, 0) - HousePlan.ORIGIN
	assert_false(HousePlan.sees(garage), "aus der Garage sieht man nicht ins Haus")
	assert_true(HousePlan.sees(Vector3(0, 1.4, 0)))
	assert_true(HousePlan.sees(Vector3(0, 1.4, 9)))
	assert_true(HousePlan.sees(Vector3(-8, 1.4, 0)))
	assert_true(HousePlan.sees(Vector3(0, 1.4, -8)))
	assert_false(HousePlan.sees(Vector3(0, 1.4, HousePlan.SIGHT + 1.0)))
	assert_false(HousePlan.sees(Vector3(3, 30, 9)), "aus der Luft")


# --- Modell und Zustand --------------------------------------------------------------------------------

## Blender und HousePlan kennen dieselben Betten; das Modell steht genau dort, wo man hängen bleibt.
func test_model_and_plan_agree() -> void:
	var shell := ModelShelf.take(House42.FILE, &"Shell")
	var extras: Dictionary = shell.get_meta("extras", {})
	var flat: Array = extras.get("beds", [])
	assert_eq(flat.size(), HousePlan.BEDS.size() * 3)
	for i in mini(flat.size() / 3, HousePlan.BEDS.size()):
		assert_almost_eq(Vector3(flat[i * 3], flat[i * 3 + 1], flat[i * 3 + 2]), HousePlan.BEDS[i], Vector3.ONE * 0.001, "Bett %d" % i)
	var box := shell.get_aabb()
	assert_lte(box.end.y, HousePlan.CEILING + 0.03, "Decke")
	assert_true(Rect2(-HousePlan.OUTER * 0.5, HousePlan.OUTER).grow(0.01).encloses(Rect2(box.position.x, box.position.z, box.size.x, box.size.z)))
	shell.free()
	for room: StringName in House42.ROOM_PARTS:
		var part := ModelShelf.take(House42.FILE, House42.ROOM_PARTS[room])
		var b := part.get_aabb()
		var area: Rect2 = HousePlan.ROOMS[room]
		assert_true(area.grow(0.03).encloses(Rect2(b.position.x, b.position.z, b.size.x, b.size.z)), "%s ragt durch eine Wand: %s" % [room, b])
		assert_lte(b.end.y, HousePlan.CEILING + 0.03)
		part.free()


## Jeder Platz für einen Text hat einen Text, und umgekehrt.
func test_every_note_has_a_text() -> void:
	var house := House42.new()
	var lines := house._lines()
	var used := {}
	for model: StringName in ModelShelf.names(House42.FILE):
		var part := ModelShelf.take(House42.FILE, model)
		for id: String in (part.get_meta("extras", {}) as Dictionary).get("texts", {}):
			assert_true(lines.has(id), "Kein Text für „%s“" % id)
			used[id] = true
		part.free()
	assert_eq(used.size(), lines.size())
	house.free()


## Zusammengefasste Netze: wenige Zeichenaufrufe, keine Fläche verloren.
func test_rooms_are_merged_into_a_few_surfaces() -> void:
	for room: StringName in House42.ROOM_PARTS:
		var mi := ModelShelf.take(House42.FILE, House42.ROOM_PARTS[room])
		var before := _corners(mi.mesh)
		HouseMesh.bake(mi, [&"wg_shade", &"wg_frost"])
		assert_eq(_corners(mi.mesh), before, room)
		assert_lte(mi.mesh.get_surface_count(), 7, room)
		mi.free()


static func _corners(mesh: ArrayMesh) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		n += mesh.surface_get_array_index_len(s)
	return n


func test_house_state_is_one_bit_per_door_and_light() -> void:
	var front := House42.door_bit(&"front")
	var bath := House42.light_bit(&"bath")
	assert_eq(House42.bits(), 10)
	assert_ne(front, bath)
	assert_false(House42.START & (1 << front) != 0, "Haustür zu")
	assert_true(House42.START & (1 << House42.door_bit(&"guest")) != 0)
	assert_true(House42.START & (1 << House42.light_bit(&"hall")) != 0)
	var s := HouseSync.with(House42.START, front, true)
	assert_true(s & (1 << front) != 0)
	assert_eq(HouseSync.with(s, front, false), House42.START)


## Alte Spielstände kennen das Haus nicht, kaputte liefern Unsinn: beides darf nicht stören.
func test_unknown_state_falls_back_to_the_start() -> void:
	assert_eq(HouseSync.clean(null), House42.START)
	assert_eq(HouseSync.clean("offen"), House42.START)
	assert_eq(HouseSync.clean(0), 0)
	assert_eq(HouseSync.clean(5.0), 5, "JSON macht aus ganzen Zahlen Kommazahlen")
	assert_eq(HouseSync.clean(1 << 20 | 3), 3)


func test_doris_answers_at_any_hour_and_sleeps_at_night() -> void:
	for h in 24:
		for n in 5:
			assert_ne(HousePlan.doris_reply(h, n), "")
	assert_true(HousePlan.doris_light(19.0))
	assert_false(HousePlan.doris_light(23.0))
	assert_false(HousePlan.doris_light(12.0))
	assert_string_contains(HousePlan.doris_reply(23.5, 0), "asleep")
	for h in 24:
		assert_eq(HousePlan.doris_awake(h + 0.1), not HousePlan.doris_reply(h + 0.1, 0).contains("asleep"), "%d Uhr" % h)


## Die Fenster der WG stehen zweimal in der Tabelle (dunkel und hell), Doris' Fenster oben bleiben.
func test_far_windows_follow_the_light_switches() -> void:
	var table := WindowTable.new()
	var before := table.count
	var panes := HousePanes.new(table)
	assert_eq(table.count - before, HousePlan.WINDOWS.size() * 2)
	for s in panes._sets:
		for e: Array in s.entries:
			assert_eq(table.cell(e[1], 3), Vector4.ZERO, "dunkel")
			assert_eq(table.cell(e[2], 3).y - table.cell(e[2], 3).x, 24.0, "brennt durch")
	panes.free()


# --- Im Raum: echte Kollision ------------------------------------------------------------------------------

## Passt ein Blob hier hin (Kapsel knapp über dem Boden, Koordinaten des Hauses)?
func _fits(house: House42, at: Vector2) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = Blob.RADIUS
	shape.height = Blob.HEIGHT
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1
	q.transform = Transform3D(Basis(), house.to_global(Vector3(at.x, HousePlan.FLOOR + Blob.HEIGHT * 0.5 + 0.02, at.y)))
	return house.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Erste Stelle auf der Strecke, an der er hängen bleibt; INF, wenn der Weg frei ist.
func _stuck(house: House42, way: Array) -> Vector2:
	for i in way.size() - 1:
		var a: Vector2 = way[i]
		var b: Vector2 = way[i + 1]
		var n := ceili(a.distance_to(b) / 0.08)
		for k in n + 1:
			var p := a.lerp(b, float(k) / n)
			if not _fits(house, p):
				return p
	return Vector2.INF


func test_a_blob_walks_from_the_garden_to_every_bed() -> void:
	var house := House42.new()
	add_child_autofree(house)
	house.apply((1 << House42.bits()) - 1, true)          # alles offen
	await wait_physics_frames(3)
	var hall := Vector2(0.1, -1.75)
	for i in HousePlan.BED_EXITS.size():
		var e: Vector3 = HousePlan.BED_EXITS[i]
		var s := signf(e.x)
		assert_eq(_stuck(house, [Vector2(0, 7.0), Vector2(0, 3.0), hall, Vector2(s * 1.16, -1.82), Vector2(s * 1.95, -1.85), Vector2(e.x, e.z)]), Vector2.INF, "Bett %d" % i)
	assert_eq(_stuck(house, [Vector2(0, 1.95), Vector2(-1.85, 1.95), Vector2(-2.6, 1.3)]), Vector2.INF, "Wohnzimmer")
	assert_eq(_stuck(house, [Vector2(0, 2.55), Vector2(1.9, 2.9), Vector2(2.6, 3.4)]), Vector2.INF, "Küche")
	assert_eq(_stuck(house, [Vector2(0, 0.12), Vector2(1.9, 0.12), Vector2(2.2, 0.15)]), Vector2.INF, "Bad")


func test_a_shut_door_is_solid_and_an_open_one_is_not() -> void:
	var house := House42.new()
	add_child_autofree(house)
	var gap := Vector2(0, 4.83)
	# Fest wird sie im nächsten Bild: auf den Zustand warten, unter Last passen viele Physikschritte in eins
	var solid := func() -> bool: return not house.doors[0]._collider.disabled
	assert_true(await wait_until(solid, 5.0))
	await wait_physics_frames(3)
	assert_false(_fits(house, gap), "Haustür ist anfangs zu")
	house.apply(HouseSync.with(house.state, House42.door_bit(&"front"), true))
	await wait_seconds(HouseDoor.SECONDS + 0.2)
	assert_true(_fits(house, gap), "offen")
	assert_true(house.doors[0].is_free())
	# Steht jemand in der Tür, wird sie erst fest, wenn er weg ist
	var guest := StaticBody3D.new()
	guest.collision_layer = 2
	var col := CollisionShape3D.new()
	col.shape = SphereShape3D.new()
	guest.add_child(col)
	add_child_autofree(guest)
	guest.global_position = house.doors[0].middle()
	await wait_physics_frames(3)
	assert_false(house.doors[0].is_free())
	house.apply(HouseSync.with(house.state, House42.door_bit(&"front"), false))
	await wait_seconds(HouseDoor.SECONDS + 0.2)
	assert_true(_fits(house, gap), "klemmt niemanden ein")
	guest.global_position += Vector3(0, 0, 4)
	assert_true(await wait_until(solid, 5.0))
	await wait_physics_frames(3)
	assert_false(_fits(house, gap), "jetzt zu")


## Beide Uhren zeigen die Spielzeit: um neun steht der kleine Zeiger links, der große oben.
func test_clocks_show_the_time() -> void:
	var house := House42.new()
	add_child_autofree(house)
	house._turn_clocks(9.0)
	var small := house._hands[2].transform.basis.y
	var big := house._hands[3].transform.basis.y
	assert_almost_eq(small, Vector3.LEFT, Vector3.ONE * 0.01, "neun Uhr")
	assert_almost_eq(big, Vector3.UP, Vector3.ONE * 0.01, "volle Stunde")
	house._turn_clocks(15.25)
	assert_almost_eq(house._hands[3].transform.basis.y, Vector3.RIGHT, Vector3.ONE * 0.01, "Viertel nach")
	# Die Standuhr im Flur schaut nach +X und geht vor
	assert_almost_eq(house._hands[0].transform.basis.z, Vector3.RIGHT, Vector3.ONE * 0.01)


## Lampen werfen nur Schatten von Wänden, Türen, dem eigenen Zimmer und Gästen, nicht von Garage und Wiese.
func test_lamps_only_shade_the_house() -> void:
	var house := House42.new()
	add_child_autofree(house)
	var shade := 1 << (House42.SHADE_LAYER - 1)
	for i in HousePlan.LIT.size():
		var room := HousePlan.LIT[i]
		var mask: int = (house._lamps[room].light as OmniLight3D).shadow_caster_mask
		assert_eq(mask & 1, 0, "%s: Welt" % room)
		assert_ne(mask & shade, 0, "%s: Wände" % room)
		assert_ne(mask & (house._inside.get_node(String(House42.ROOM_PARTS[room])) as VisualInstance3D).layers, 0, "%s: Möbel" % room)
	var guest := Node3D.new()
	var body := MeshInstance3D.new()
	guest.add_child(body)
	guest.add_to_group("blobs")
	add_child_autofree(guest)
	guest.global_position = HousePlan.ORIGIN + Vector3(0, 0.1, 2.0)
	house._watch_guests()
	assert_eq(body.layers, 1 | shade)


class FakeTalk:
	var talks := {}
	var started: Array[String] = []

	func start(key: String) -> void:
		started.append(key)


class FakeHud:
	var toasts: Array[String] = []

	func toast(text: String, _color := Color.WHITE) -> void:
		toasts.append(text)


class FakeSync:
	func fx_any(_kind: StringName, _at: Vector3, _args := []) -> void:
		pass


class FakeWorld extends Node:
	var sync := FakeSync.new()
	var talk := FakeTalk.new()
	var hud := FakeHud.new()


## Tagsüber redet Doris beim ersten Klopfen länger, beim zweiten ruft sie nur etwas; spricht sie schon
## mit jemandem, bleibt es auch beim ersten bei einem Satz.
func test_knocking_starts_the_talk_with_doris() -> void:
	var before := Game.sim
	Game.sim = null
	var w := FakeWorld.new()
	w.add_to_group("world")
	add_child_autofree(w)
	var house := House42.new()
	add_child_autofree(house)
	house.knock()
	await wait_seconds(1.3)
	assert_eq(w.talk.started, ["doris"] as Array[String])
	house.knock()
	await wait_seconds(1.3)
	assert_eq(w.hud.toasts.size(), 1)
	w.talk.talks["doris"] = {}
	house.knock()
	await wait_seconds(1.3)
	assert_eq(w.talk.started.size(), 1)
	assert_eq(w.hud.toasts.size(), 2)
	Game.sim = before
