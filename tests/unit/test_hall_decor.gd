extends GutTest
## Halleneinrichtung: Schübe folgen dem Fortschritt (beim Gast genauso), gesperrte Flächen bleiben
## frei, nichts steht ineinander, das Budget an Dreiecken und Zeichenaufrufen stimmt.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")
const FILE := "hall_decor.glb"
const BUDGET := 62000
const S := HallPlan.Stage
const ROUND := [&"Beanbag", &"CableDrum"]

var room: HallDecor


func _spawn() -> HallDecor:
	room = HallDecor.new()
	add_child_autofree(room)
	room.set_process(false)   # der Test bestimmt den Schub
	return room


# --- Schübe ---

func test_schub_nach_fortschritt() -> void:
	assert_eq(HallPlan.stage_for(false, 4, 9, true), S.VACANT, "ohne Miete bleibt alles leer")
	assert_eq(HallPlan.stage_for(true, 0, 0, false), S.MOVED_IN)
	assert_eq(HallPlan.stage_for(true, 1, 2, false), S.MOVED_IN)
	assert_eq(HallPlan.stage_for(true, 2, 0, false), S.TEAM, "zwei Angestellte")
	assert_eq(HallPlan.stage_for(true, 0, 3, false), S.TEAM, "drei Firmenkunden")
	assert_eq(HallPlan.stage_for(true, 0, 0, true), S.SERIES_A)
	assert_eq(HallPlan.stage_of(null), S.VACANT)


func test_gast_sieht_denselben_schub() -> void:
	var host := GameSim.new(Fixture.config_with_hall())
	var guest := GameSim.new(Fixture.config_with_hall())
	assert_eq(HallPlan.stage_of(host), S.VACANT)
	host.funding.seed_done = true
	host.ledger.cash = 100000.0
	assert_true(host.rent_site(&"hall").ok, "Halle gemietet")
	assert_eq(HallPlan.stage_of(host), S.MOVED_IN)
	host.clients.signed = 3
	guest.load_dict(host.to_dict())
	assert_eq(HallPlan.stage_of(guest), S.TEAM)
	host.funding.series_a_done = true
	guest.load_dict(host.to_dict())
	assert_eq(HallPlan.stage_of(guest), S.SERIES_A)


func test_es_wird_von_schub_zu_schub_mehr() -> void:
	var before := 0
	for s: int in S.values():
		var n := HallPlan.visible_in(s).size()
		assert_gt(n, before, "Schub %d" % s)
		before = n
	assert_lt(HallPlan.visible_in(S.VACANT).size(), 9, "vor der Miete nur Kram des Vormieters")


# --- Plätze ---

func test_gesperrte_flaechen_bleiben_frei() -> void:
	for s: int in S.values():
		for f: Dictionary in _footprints(s):
			for key: StringName in HallPlan.BLOCKED:
				assert_false((HallPlan.BLOCKED[key] as Rect2).intersects(f.rect), "%s steht in „%s“ (Schub %d)" % [f.model, key, s])


func test_nichts_steht_ineinander() -> void:
	for s: int in S.values():
		var list := _footprints(s).filter(func(f: Dictionary) -> bool: return f.solid)
		for i in list.size():
			for j in range(i + 1, list.size()):
				if _pair_ok(list[i].model, list[j].model):
					continue
				assert_false((list[i].box as Rect2).grow(-0.02).intersects(list[j].box), "%s und %s (Schub %d)" % [list[i].model, list[j].model, s])


func test_alles_steht_in_der_halle() -> void:
	var inner := AABB(Vector3(-Hall.INNER.x * 0.5, 0.0, -Hall.INNER.z * 0.5), Hall.INNER).grow(0.005)
	for e: Dictionary in HallPlan.items():
		assert_true(inner.encloses(_bounds(e)), "%s ragt aus der Halle: %s" % [e.model, _bounds(e)])


## Die Sperrflächen passen noch zur Halle: Racks samt zwei Metern, Steckdosen, Kasten, Tor, Van.
func test_sperrflaechen_decken_die_technik_ab() -> void:
	var hall := Hall.new()
	add_child_autofree(hall)
	for r: Rack in hall.racks:
		var front := r.position.z + Rack.DEPTH * 0.5
		assert_true(_blocked(Vector2(r.position.x, r.position.z)), "Rack")
		assert_true(_blocked(Vector2(r.position.x, front + 1.99)), "zwei Meter vor dem Rack")
	for strip: Dictionary in hall.strips:
		assert_true(_blocked(Vector2(strip.pos.x, strip.pos.z)), "Steckdose %s" % strip.pos)
	assert_true(_blocked(Vector2(hall.breaker.position.x - 0.1, hall.breaker.position.z)), "Sicherungskasten")
	assert_true(_blocked(Vector2(Hall.DOOR_WIDTH * 0.5 + 0.35, Hall.INNER.z * 0.5 - 0.1)), "Torschalter")
	var lane: Rect2 = HallPlan.BLOCKED.lane
	assert_gte(lane.size.x, 3.0, "Gasse mindestens drei Meter breit")
	assert_gte(lane.size.x, VanBody.WIDTH + 2.0, "neben dem Van kommt man noch vorbei")
	assert_gte(lane.size.y, VanBody.LENGTH + 2.0, "der Van passt ganz hinein")
	assert_almost_eq(lane.end.y, Hall.INNER.z * 0.5, 0.01, "die Gasse beginnt am Tor")
	assert_lte(lane.position.y, (HallPlan.BLOCKED.racks as Rect2).end.y + 0.01, "und reicht bis vor die Racks")


## Sitzsäcke und Kabeltrommel sind rund: der Abstand der Mitten zählt.
func test_sitzecke_hat_luft() -> void:
	var round_ones := HallPlan.items().filter(func(e: Dictionary) -> bool: return e.model in ROUND)
	for i in round_ones.size():
		for j in range(i + 1, round_ones.size()):
			var d: Vector3 = round_ones[i].xf.origin - round_ones[j].xf.origin
			assert_gt(Vector2(d.x, d.z).length(), 0.94, "%s und %s" % [round_ones[i].model, round_ones[j].model])


# --- Modelle ---

func test_modelle_und_budget() -> void:
	assert_true(ResourceLoader.exists(ModelLib.DIR + FILE), "Datei fehlt")
	var tris := {}
	for e: Dictionary in HallPlan.items():
		if tris.has(e.model):
			continue
		var n := 0
		for part: Dictionary in DecorSet._model_parts(FILE, e.model):
			for s in part.mesh.get_surface_count():
				n += (part.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		assert_gt(n, 0, "Modell fehlt: %s" % e.model)
		assert_lte(n, 8000, "%s ist zu schwer" % e.model)
		tris[e.model] = n
	for s: int in S.values():
		var sum := 0
		for e: Dictionary in HallPlan.visible_in(s):
			sum += tris[e.model]
		gut.p("Schub %d: %d Teile, %d Dreiecke" % [s, HallPlan.visible_in(s).size(), sum])
		assert_lte(sum, BUDGET, "Schub %d" % s)


func test_beschriftung_gehoert_zu_modellen() -> void:
	var used := {}
	for e: Dictionary in HallPlan.items():
		used[e.model] = true
	for m: StringName in HallTexts.models():
		assert_true(used.has(m), "Text für unbekanntes Modell %s" % m)


func test_wenige_zeichenaufrufe() -> void:
	_spawn()._apply(S.SERIES_A)
	var draws := 0
	for mi: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
		if mi.get_parent() is HallGroup:
			draws += mi.mesh.get_surface_count()
	gut.p("%d Zeichenaufrufe ohne Schrift" % draws)
	assert_lte(draws, 45)


# --- Wechsel im Betrieb ---

func test_abgeloeste_moebel_verlassen_die_physik() -> void:
	_spawn()._apply(S.MOVED_IN)
	await wait_physics_frames(2)
	assert_true(_solid_at(Vector3(5.5, 0.3, -1.3)), "Umzugskartons stehen")
	room._apply(S.SERIES_A)
	await wait_physics_frames(2)
	assert_true(_solid_at(Vector3(3.2, 0.5, 3.45)), "Kicker steht")
	assert_true(_solid_at(Vector3(5.02, 0.4, 5.61)), "Küche steht")
	room._apply(S.VACANT)
	await wait_physics_frames(2)
	assert_false(_solid_at(Vector3(5.02, 0.4, 5.61)), "Küche ist wieder weg")


func test_moebel_warten_bis_die_halle_leer_ist() -> void:
	_spawn()
	assert_false(room._someone_inside())
	var someone := Node3D.new()
	someone.add_to_group("blobs")
	add_child_autofree(someone)
	assert_true(room._someone_inside(), "jemand steht in der Halle")
	someone.position = Vector3(0, 0, 9)
	assert_false(room._someone_inside(), "auf dem Hof stört er nicht")


## Ein Gast, der dazukommt, während der Host in der Halle steht, sieht die Möbel trotzdem.
func test_gast_richtet_beim_beitritt_sofort_ein() -> void:
	_spawn()
	assert_false(room._joining(), "beim Host nie")
	Game.mirror = true
	assert_true(room._joining())
	room._join_left = 0.0
	assert_false(room._joining(), "danach gilt dieselbe Regel wie beim Host")
	Game.mirror = false


func test_kiste_im_weg_haelt_nur_ihr_moebel_auf() -> void:
	_spawn()._apply(S.MOVED_IN)
	var crate := Node3D.new()
	crate.position = Vector3(-5.61, 0.2, -0.9)   # hier kommt der Tisch der Nachteule hin
	crate.add_to_group("props")
	add_child_autofree(crate)
	room._apply(S.TEAM)
	await wait_physics_frames(2)
	assert_true(room._waiting, "ein Tisch wartet")
	assert_false(_solid_at(Vector3(-5.61, 0.4, -0.76)), "kein Tisch über der Kiste")
	assert_true(_solid_at(Vector3(-4.19, 0.4, -0.76)), "der Tisch daneben steht")
	assert_true(_solid_at(Vector3(5.02, 0.4, 5.61)), "die Küche auch")
	for i: int in room._plan.size():
		if room._plan[i].model == &"KitNight":
			assert_false(room._placed.has(i), "sein Kram schwebt nicht in der Luft")
	crate.position = Vector3(-6, 0.2, 4.5)
	room._apply(S.TEAM)
	await wait_physics_frames(2)
	assert_false(room._waiting)
	assert_true(_solid_at(Vector3(-5.61, 0.4, -0.76)), "nach dem Aufräumen kommt er nach")


# --- Hilfen ---

## Grundflächen aller Teile, die bis unter einen Meter reichen und auf dem Boden stehen.
func _footprints(stage: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in HallPlan.visible_in(stage):
		var b := _bounds(e)
		if e.solid != Vector3.ZERO:
			var half: Vector3 = e.solid * 0.5
			var a: AABB = e.xf * AABB(e.solid_at - Vector3(half.x, 0, half.z), e.solid)
			b = a if e.model in [&"PlantBig", &"PlantSnake", &"Planter", &"FloorLamp", &"DeadPlant"] else b   # Laub und Lampenarm ragen über
			out.append({"model": e.model, "solid": true, "rect": Rect2(b.position.x, b.position.z, b.size.x, b.size.z), "box": Rect2(a.position.x, a.position.z, a.size.x, a.size.z)})
		elif b.position.y < 0.5:
			out.append({"model": e.model, "solid": false, "rect": Rect2(b.position.x, b.position.z, b.size.x, b.size.z)})
	return out


## Stühle dürfen unter Tische, die Kordel hängt an ihren Pfosten.
func _pair_ok(a: StringName, b: StringName) -> bool:
	var both := [a, b]
	if a in ROUND and b in ROUND:
		return true   # eigener Test über den Abstand
	return (&"Rope" in both and &"RopePost" in both) or ((&"MeetChair" in both or &"OfficeChair" in both) and (&"MeetingTable" in both or &"Desk" in both))


func _bounds(e: Dictionary) -> AABB:
	var out := AABB()
	var first := true
	for part: Dictionary in DecorSet._model_parts(FILE, e.model):
		var b: AABB = e.xf * part.xf * (part.mesh as Mesh).get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


func _blocked(p: Vector2) -> bool:
	for r: Rect2 in HallPlan.BLOCKED.values():
		if r.has_point(p):
			return true
	return false


func _solid_at(p: Vector3) -> bool:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = room.to_global(p)
	q.collision_mask = 1
	return not get_tree().root.world_3d.direct_space_state.intersect_point(q).is_empty()


func test_laptop_kommt_mit_seinem_schreibtisch() -> void:
	var laptop := Laptop.new()
	laptop.site = Hall.SITE
	add_child_autofree(laptop)
	_spawn()
	room._apply(S.VACANT)
	assert_false(laptop.shown, "leere Halle")
	room._apply(S.MOVED_IN)
	assert_true(laptop.shown)
	room._apply(S.SERIES_A)
	assert_true(laptop.shown, "bleibt in jedem Schub")


func test_laptop_steht_auf_dem_tisch() -> void:
	var desk: Dictionary = HallPlan.items().filter(func(e: Dictionary) -> bool: return e.get("laptop", false))[0]
	var at: Vector3 = desk.xf.affine_inverse() * HallPlan.LAPTOP.origin
	assert_lt(absf(at.x), 0.5)
	assert_lt(absf(at.z), 0.22)
	assert_almost_eq(at.y, HallPlan.DESK_TOP - HallPlan.FLOOR, 0.001)
