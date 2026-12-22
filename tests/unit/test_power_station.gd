extends GutTest
## Das Kraftwerk: Farben und Zustände, Modell, Grundstück und freie Wege. Die Wege prüft eine Flutfüllung
## mit echten Physikabfragen: Kapsel so groß wie ein Blob, Schritt für Schritt vom Tor aus.

const BUDGET := 215000                      ## Dreiecke im ganzen Modell, einschließlich beider Zustände
const STEP := 0.4
const RADIUS := 0.5
const HEIGHT := 1.65
## Ziele, die man in jedem Zustand zu Fuß erreicht (lokal)
const GOALS := {
	"Hof": Vector3(26, 0, 30), "Halle": Vector3(18, 0, 25), "Pult": Vector3(-1.3, 3.6, 18.2), "Planungstisch": Vector3(-3.0, 3.6, 13.6),
	"Pausenecke": Vector3(1.0, 0, 13.4), "Podest der Turbine": Vector3(6.0, 0.9, 33.6), "Becken": Vector3(-23.4, 0, 30),
	"hinter dem Becken": Vector3(-39.6, 0, 27.0), "Südseite der Halle": Vector3(7.4, 0, 37.6), "Seitentür": Vector3(-15.5, 0, 17.6),
	"Kühlturm Ost": Vector3(6, 0, -26), "Kühlturm West": Vector3(-28, 0, -26), "Umspannwerk": Vector3(-42, 0, 9), "Pförtner": Vector3(38.0, 0.1, 28.0),
}

var _station: PowerStation


func before_each() -> void:
	_station = PowerStation.new()
	add_child_autofree(_station)


# --- Farben und Zustände ------------------------------------------------------------------------------

func test_farben_stimmen_mit_blender_ueberein() -> void:
	var source := FileAccess.get_file_as_string("res://tools/blender/power_station_parts.py")
	assert_ne(source, "", "Blender-Skript fehlt")
	var block := source.substr(source.find("COLORS = ["))
	block = block.left(block.find("\n]"))
	var re := RegEx.create_from_string("\"nk_(\\w+)\"")
	var there: Array = re.search_all(block).map(func(m: RegExMatch) -> String: return m.get_string(1))
	var here: Array = PowerStationLook.COLORS.map(func(c: Array) -> String: return c[0])
	assert_eq(here, there)
	assert_lte(here.size(), PowerStationLook.CODES)


func test_bau_schreitet_nur_voran() -> void:
	var before := {}
	for i in 101:
		var fresh: Dictionary = PowerStationLook.params(PowerStation.BUILDING, i / 100.0).fresh
		for stage: StringName in fresh:
			assert_between(float(fresh[stage]), 0.0, 1.0)
			assert_gte(float(fresh[stage]), float(before.get(stage, 0.0)), "%s bei %d %%" % [stage, i])
		before = fresh
	for stage: StringName in before:
		assert_eq(float(before[stage]), 1.0, "%s am Ende fertig" % stage)


func test_zustaende_unterscheiden_sich() -> void:
	var ruin := PowerStationLook.params(PowerStation.RUIN, 1.0)
	var idle := PowerStationLook.params(PowerStation.IDLE, 1.0)
	var run := PowerStationLook.params(PowerStation.RUNNING, 1.0)
	var fault := PowerStationLook.params(PowerStation.FAULT, 1.0)
	assert_eq(float(ruin.steam), 0.0)
	assert_eq(float(idle.steam), 0.0)
	assert_gt(float(run.steam), 0.5)
	assert_eq(float(fault.steam), 0.0, "Dampf reißt ab")
	assert_gt(float(fault.alarm), 0.5)
	assert_eq(float(run.alarm), 0.0)
	assert_gt(float(run.spin), float(idle.spin))
	assert_gt(float(run.rods), float(fault.rods), "Notabschaltung fährt die Stäbe ein")


func test_unbekannter_zustand_aendert_nichts() -> void:
	_station.show_state(PowerStation.IDLE, 1.0)
	_station.show_state(&"kaputt", 1.0)
	assert_push_error("unbekannter Zustand")
	assert_eq(_station.state, PowerStation.IDLE)


func test_ventile_und_anzeigen() -> void:
	_station.show_state(PowerStation.IDLE, 1.0)
	_station.turn_valve(1, 0.5)
	_station.turn_valve(9, 1.0)              # gibt es nicht, darf nichts tun
	_station.set_dials({&"heat": 0.5, &"quatsch": 1.0})
	for i in 60:
		_station._play_small(0.1)
	var wheel: Node3D = _station.get_node("Innen/Rad1")
	assert_almost_eq(wheel.position, PowerStation.VALVES[1].origin, Vector3.ONE * 0.01)
	assert_almost_eq(_station._open_shown[1], 0.5, 0.01)
	assert_almost_eq(float(_station._dial_shown[0]), 0.5, 0.02, "Hitze in der Mitte")
	assert_eq(_station._needles.size(), PowerStation.DIALS.size())


# --- Modell und Grundstück ----------------------------------------------------------------------------

func test_modell_ist_vollstaendig_und_sparsam() -> void:
	var model := (load("res://assets/models/" + PowerStationPlan.FILE) as PackedScene).instantiate()
	autofree(model)
	var sum := 0
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var tris := 0
		for s in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(s)
			tris += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		sum += tris
		assert_lt(tris, 60000, mi.name)
	assert_between(sum, 100000, BUDGET, "Dreiecke im Modell")
	for id: String in ["Tower", "Reactor", "Hall", "HallIn", "Control", "RuinOut", "RuinIn", "SiteOut", "Rods", "Wheel", "Needle"]:
		assert_not_null(model.find_child(id, true, false), id)


func test_grundstueck_eben_und_bauplatz_frei() -> void:
	var layout := ValleyLayout.new()
	var town := TownPlan.new(layout)
	var at := Vector2(TownPlan.POWER_STATION.x, TownPlan.POWER_STATION.z)
	var h := layout.height(at.x, at.y)
	var plot := TownPlan.plot_rect(TownPlan.plot(&"datacenter"))
	for run in PowerStationPlan.FENCE:
		for p: Vector2 in run:
			assert_almost_eq(layout.height(at.x + p.x, at.y + p.y), h, 0.05, "eben am Zaun bei %s" % p)
			assert_false(layout.roads.on_road(at.x + p.x, at.y + p.y, 1.0), "Zaun auf der Straße bei %s" % p)
			assert_false(plot.has_point(at + p), "Zaun auf dem Bauplatz bei %s" % p)
	var towers := town.of_kind(&"cooling_tower").map(func(l: Dictionary) -> Vector2: return l.pos)
	for t in PowerStationPlan.TOWERS:
		assert_has(towers, at + Vector2(t.x, t.z), "Parzelle unter dem Kühlturm")
	for lot in town.lots:
		if lot.kind == &"cooling_tower":
			continue
		for r in PowerStationPlan.buildings():
			assert_false(TownPlan.footprint(lot).intersects(r), "%s steht im Kraftwerk" % lot.id)


func test_steht_auf_der_karte_und_hat_eine_zufahrt() -> void:
	var layout := ValleyLayout.new()
	var town := TownPlan.new(layout)
	assert_false(Places.new(layout, town).get_place(&"power_station").is_empty())
	var ways := WayPlan.new(town).ways.filter(func(w: Dictionary) -> bool: return w.id == &"power_station")
	assert_eq(ways.size(), 1, "Zufahrt vom Foundry Loop")


func test_geruest_waechst_und_verschwindet() -> void:
	var bays := PowerStationPlan.scaffold()
	assert_gt(bays.size(), 100)
	var count := func(fresh: float) -> int: return bays.filter(func(b: Dictionary) -> bool: return PowerStationPlan.bay_stands(b, fresh)).size()
	assert_eq(count.call(0.0), 0)
	assert_eq(count.call(1.0), 0)
	assert_gt(count.call(0.6), count.call(0.1))


# --- Wege ---------------------------------------------------------------------------------------------

func test_alles_ist_zu_fuss_erreichbar() -> void:
	var ground := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(300, 1, 300)
	col.shape = box
	col.position.y = -0.5
	ground.add_child(col)
	add_child_autofree(ground)
	for s: Array in [[PowerStation.RUIN, 1.0], [PowerStation.BUILDING, 0.5], [PowerStation.RUNNING, 1.0]]:
		_station.show_state(s[0], s[1])
		await wait_physics_frames(3)
		var seen := _flood(Vector3(48, 0, 20))
		for goal: String in GOALS:
			assert_true(_reached(seen, GOALS[goal]), "%s: %s ist vom Tor aus zu erreichen" % [s[0], goal])
		for v in PowerStation.VALVES:
			assert_true(_reached(seen, Vector3(v.origin.x, 0, v.origin.z - 0.9)), "%s: Platz am Ventil %s" % [s[0], v.origin])
		assert_false(_reached(seen, PowerStationPlan.POOL + Vector3.DOWN * 0.78), "%s: niemand steht im Becken" % s[0])


## Alle Felder, die ein Blob vom Start aus zu Fuß erreicht: Vector2i → Array der Höhen
func _flood(start: Vector3) -> Dictionary:
	var space := _station.get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = RADIUS
	shape.height = HEIGHT
	var body := PhysicsShapeQueryParameters3D.new()
	body.shape = shape
	body.collision_mask = 1
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1
	var seen := {_cell(start): [start.y]}
	var open: Array[Vector3] = [start]
	while not open.is_empty():
		var p: Vector3 = open.pop_back()
		for d: Vector3 in [Vector3(STEP, 0, 0), Vector3(-STEP, 0, 0), Vector3(0, 0, STEP), Vector3(0, 0, -STEP)]:
			var q := p + d
			if absf(q.x) > 56.0 or absf(q.z) > 48.0:
				continue
			ray.from = q + Vector3.UP * 0.6
			ray.to = q + Vector3.DOWN * 0.6
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or (hit.normal as Vector3).y < 0.7:
				continue
			q.y = (hit.position as Vector3).y
			var levels: Array = seen.get(_cell(q), [])
			if levels.any(func(y: float) -> bool: return absf(y - q.y) < 0.5):
				continue
			body.transform = Transform3D(Basis(), q + Vector3.UP * (HEIGHT * 0.5 + 0.28))
			if not space.intersect_shape(body, 1).is_empty():
				continue
			seen.get_or_add(_cell(q), []).append(q.y)
			open.append(q)
	return seen


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x / STEP), roundi(p.z / STEP))


func _reached(seen: Dictionary, goal: Vector3) -> bool:
	var c := _cell(goal)
	for x in range(-1, 2):
		for z in range(-1, 2):
			for y: float in seen.get(c + Vector2i(x, z), []):
				if absf(y - goal.y) < 0.4:
					return true
	return false
