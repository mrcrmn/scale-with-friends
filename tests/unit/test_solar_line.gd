extends GutTest
## Freileitung vom Solarfeld zum Umspannwerk: Die Trasse ist frei, und sie steht genau dann da, wenn das Feld
## der Firma gehört, auch nach dem Laden und für späte Gäste.

const ROTOR := 13.5              ## m, so weit reicht ein Rotorblatt (TurbineRotor in town.glb)

static var layout: ValleyLayout
static var town: TownPlan
static var plan: RenewablesPlan
static var line: SolarLinePlan
static var nature: NaturePlan
var _was: GameSim


func before_all() -> void:
	layout = ValleyLayout.new()
	town = TownPlan.new(layout)
	plan = RenewablesPlan.new(town)
	line = plan.line
	nature = NaturePlan.new(layout, town)


func after_all() -> void:
	layout = null
	town = null
	plan = null
	line = null
	nature = null


func before_each() -> void:
	_was = Game.sim
	Game.sim = GameSim.new(SimConfig.from_site(SimConfig.load_site(), 1))


func after_each() -> void:
	Game.sim = _was


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


## Punkte aller Seile, gut alle zwei Meter: [Ort, Feld]
func _points() -> Array:
	var out := []
	for i in line.stops().size() - 1:
		for w in line.wires(i):
			for k in w.size() - 1:
				for j in 4:
					out.append([w[k].lerp(w[k + 1], j / 4.0), i])
	return out


func test_line_runs_from_the_field_to_the_substation() -> void:
	assert_eq(line.masts.size(), 20, "steht so auf dem Schild (SolarLine.BOARD_TEXT)")
	assert_true(line.yard_rect().intersects(plan.rect.grow(8.0)), "Umspannplatz liegt am Solarfeld")
	assert_false(line.yard_rect().intersects(plan.rect), "aber nicht darauf")
	var works := TownPlan.footprint(town.of_kind(&"substation")[0])
	assert_true(works.has_point(_flat(line.end.origin)), "Ende im Umspannwerk")
	var stops := line.stops()
	for i in stops.size() - 1:
		assert_between(_flat(stops[i].origin).distance_to(_flat(stops[i + 1].origin)), 25.0, SolarLinePlan.SPAN + 0.1, "Feld %d" % i)
	for i in range(1, stops.size() - 1):
		var in_dir := (_flat(stops[i].origin) - _flat(stops[i - 1].origin)).normalized()
		var out_dir := (_flat(stops[i + 1].origin) - _flat(stops[i].origin)).normalized()
		assert_lt(rad_to_deg(absf(in_dir.angle_to(out_dir))), 65.0, "kein spitzer Knick an Mast %d" % i)


func test_masts_stand_clear_of_everything() -> void:
	var no_go: Array[Rect2] = [TownPlan.JUMP]
	no_go.append_array(TownPlan.RESERVED)
	no_go.append_array(TownPlan.OPEN)
	for lot in town.lots:
		no_go.append(TownPlan.footprint(lot))
	for i in line.masts.size():
		var p := _flat(line.masts[i].origin)
		var foot := Rect2(p, Vector2.ZERO).grow(SolarLinePlan.FOOT)
		assert_false(layout.roads.on_road(p.x, p.y, 5.0), "Mast %d an der Straße" % i)
		assert_lt(layout.water_weight(p.x, p.y), 0.01, "Mast %d im Wasser" % i)
		for r in no_go:
			assert_false(r.intersects(foot), "Mast %d in %s" % [i, r])
		assert_gt(p.distance_to(_flat(TownPlan.ARCHERY)), 100.0)
		for t in plan.turbines:
			assert_gt(p.distance_to(t.pos), 20.0, "Mast %d am Windrad" % i)
		for c: Vector2 in [Vector2(1.6, 1.6), Vector2(-1.6, 1.6), Vector2(1.6, -1.6), Vector2(-1.6, -1.6)]:
			assert_almost_eq(layout.height(p.x + c.x, p.y + c.y), layout.height(p.x, p.y), 1.2, "Mast %d steht am Hang" % i)
	for it in nature.items:
		assert_false(line.blocks(_flat(it.pos)), "%s im Mast" % it.piece)


func test_wires_hang_high_enough() -> void:
	var trees := {}                  # Kachel von 16 m → Bäume
	for it in nature.items:
		var key := Vector2i((_flat(it.pos) / 16.0).floor())
		if not trees.has(key):
			trees[key] = []
		trees[key].append(it)
	var low := INF
	for e: Array in _points():
		var p: Vector3 = e[0]
		var over := p.y - layout.height(p.x, p.z)
		low = minf(low, over)
		if layout.roads.on_road(p.x, p.z, 1.0):
			assert_gt(over, 8.0, "Straße unter Feld %d" % e[1])
		for t in plan.turbines:
			assert_gt(_flat(p).distance_to(t.pos), ROTOR + 5.0, "Rotor neben Feld %d" % e[1])
		var cell := Vector2i((_flat(p) / 16.0).floor())
		for x in 3:
			for y in 3:
				for it: Dictionary in trees.get(cell + Vector2i(x - 1, y - 1), []):
					if _flat(it.pos).distance_to(_flat(p)) < 4.0:
						assert_gt(p.y - it.pos.y - Kit.mesh(it.piece).get_aabb().end.y * it.scale, 2.0, "Krone unter Feld %d" % e[1])
	assert_gt(low, 6.0, "nirgends hängt ein Seil in Reichweite")


## Häuser, Kühltürme und Kulissen unter der Leitung sind niedriger als die Seile
func test_wires_pass_no_tall_building() -> void:
	var tall := town.lots.filter(func(l: Dictionary) -> bool: return not l.kind in [&"substation", &"solar_field", &"pylon"])
	for e: Array in _points():
		for lot: Dictionary in tall:
			assert_false(TownPlan.footprint(lot).grow(2.0).has_point(_flat(e[0])), "%s unter Feld %d" % [lot.kind, e[1]])


func test_line_appears_with_the_field() -> void:
	var v := SolarLine.new(line)
	add_child_autofree(v)
	assert_false(v.visible, "Ruine: noch keine Leitung")
	assert_true(v._bodies.all(func(b: StaticBody3D) -> bool: return b.collision_layer == 0), "unsichtbare Masten halten nichts auf")
	Renewables.open_field(Game.sim, RenewablesData.current().old_rows)
	v.refresh()
	assert_true(v.visible)
	assert_true(v._bodies.all(func(b: StaticBody3D) -> bool: return b.collision_layer == SolidBuilder.LAYER))
	assert_eq(v._bodies.size(), line.masts.size() + 1, "je Mast ein Körper, dazu der Umspannplatz")


## Gäste und geladene Spielstände bekommen nur das Dictionary
func test_line_is_there_after_loading() -> void:
	Renewables.open_field(Game.sim, 4)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(Game.sim.to_dict()))
	Game.sim = GameSim.new(SimConfig.from_site(SimConfig.load_site(), 1))
	Game.sim.load_dict(saved)
	var v := SolarLine.new(line)
	add_child_autofree(v)
	assert_true(v.visible)


func test_new_mast_waits_until_nobody_stands_there() -> void:
	var blocked := [line.masts[4].origin]
	var v := SolarLine.new(line, func(at: Vector3, _reach: float) -> bool: return at in blocked)
	add_child_autofree(v)
	Renewables.open_field(Game.sim, 2)
	v.refresh()
	assert_eq(v._bodies[4].collision_layer, 0)
	assert_eq(v._bodies[5].collision_layer, SolidBuilder.LAYER)
	blocked.clear()
	v.refresh()
	assert_eq(v._bodies[4].collision_layer, SolidBuilder.LAYER)


## Was der Van rammen kann, muss in der Tabelle fürs Umfahren stehen
func test_parts_are_in_the_break_table() -> void:
	for piece: StringName in [&"pylon", &"transformer"]:
		assert_eq(BreakTable.of_piece(piece).mode, BreakKind.Mode.HOLDS, String(piece))
	for model: StringName in [&"sub_fence", &"sub_board", &"sub_warning"]:
		assert_true(ModelShelf.has("substation.glb", model), String(model))
		assert_eq(BreakTable.find("substation.glb", model).mode, BreakKind.Mode.HOLDS, String(model))
