extends GutTest
## Protest vor der Garage umfahren, mit echter Physik: Schilder brechen, die Nachbarn springen weg, und mit
## der nächsten Stimmung stehen neue Schilder da.

const Drive := preload("res://tests/unit/test_break_drive.gd")
const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")

var _stage: Drive.Stage
var _wreck: BreakSync
var _group: Neighbors
var _sim_before: GameSim


func before_each() -> void:
	Van.ensure_input_actions()
	_sim_before = Game.sim
	Game.sim = GameSim.new(Fixture.config())
	_stage = Drive.Stage.new()
	add_child_autofree(_stage)
	_stage.add_child(_stage.body)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(400, 1, 400)
	col.shape = shape
	col.position.y = -0.5
	_stage.body.add_child(col)


func after_each() -> void:
	Game.sim = _sim_before


## Nachbarn auf dieser Stufe, dazu der Van weit weg.
func _build(level: int) -> void:
	Game.sim.force_footprint(level)
	_group = Neighbors.new()
	_stage.add_child(_group)
	_wreck = BreakSync.new(_stage)
	_stage.add_child(_wreck)
	_group.join(_wreck)
	_stage.van = Van.new()
	_stage.add_child(_stage.van)
	_stage.van.free_roll = true
	_stage.van.global_position = Vector3(60, 0.1, 60)
	await wait_physics_frames(3)


## Von der Straße her über diese Stelle fahren.
func _ram(at: Vector3, speed := 10.0) -> void:
	_stage.van.place(Transform3D(Basis(), Vector3(at.x, 0.1, at.z + 9.0)))
	_stage.van.linear_velocity = Vector3(0, 0, -speed)


func _of(model: StringName) -> Array[BreakPiece]:
	return _wreck.index.pieces.filter(func(p: BreakPiece) -> bool: return p.id == model)


func _gone() -> int:
	return _wreck.index.pieces.filter(func(p: BreakPiece) -> bool: return p.state == BreakPiece.State.GONE).size()


## Stufe wechseln, wie es im Spiel geschieht: Ereignis der Simulation über Game.
func _change(level: int) -> void:
	Game.sim.take_events()
	Game.sim.force_footprint(level)
	Game._emit_events(Game.sim.take_events())


func test_alle_schilder_sind_verzeichnet() -> void:
	await _build(3)
	assert_eq(_of(&"yard_sign").size(), 3)
	assert_eq(_of(&"protest_sign").size(), 3)
	assert_eq(_of(&"banner").size(), 1)
	assert_eq(_of(&"thermos").size(), 1)
	for p in _wreck.index.pieces:
		assert_false(p.absent, p.id)
		assert_eq(p.trim, [] as Array[VisualInstance3D], "Schrift gehört zum Knoten")
		assert_eq(_wreck.index.find(p.id, p.foot()), p)
		assert_lt(absf(p.foot().y), 0.05, "%s steht am Boden" % p.id)
		# Trifft ihn der Van überhaupt?
		var at := p.frame * p.low_box().get_center()
		assert_true(BreakHit.touches(Transform3D(Basis(), Vector3(at.x, 0, at.z + BreakSync.HALF.z + 0.05)), BreakSync.HALF, Vector3(0, 0, -10), 1.0 / 120.0, p), p.id)


func test_protest_umfahren() -> void:
	await _build(3)
	var hits := []
	_wreck.van_struck.connect(func(_p: Vector3, _d: Vector3, k: float) -> void: hits.append(k))
	_ram(Vector3(-3.6, 0, 12))
	var least := INF
	for i in 150:
		await wait_physics_frames(1)
		for r in _group._residents:
			var p := _stage.van.global_transform.affine_inverse() * r.model.global_position
			least = minf(least, maxf(absf(p.x) - BreakSync.HALF.x, absf(p.z) - BreakSync.HALF.z))
	var broken := _of(&"protest_sign").filter(func(p: BreakPiece) -> bool: return p.state == BreakPiece.State.GONE)
	assert_gt(broken.size(), 1, "Schilder in der Spur")
	assert_eq(hits.size(), _gone())
	assert_eq(_wreck.book.entries.size(), _gone())
	assert_gt(least, 0.1, "niemand kommt unter den Van")
	assert_lt(_stage.van.global_position.z, 5.0, "der Van fährt weiter")
	assert_eq(_of(&"yard_sign").filter(func(p: BreakPiece) -> bool: return p.state != BreakPiece.State.WHOLE).size(), 0)
	for r in _group._residents:
		assert_eq(r.has_sign(), not broken.any(func(p: BreakPiece) -> bool: return p.prop == r.sign_root))


func test_vorgarten_schild_bricht_auch_langsam() -> void:
	await _build(2)
	var p: BreakPiece = _of(&"yard_sign")[1]
	_ram(p.foot(), 2.5)
	await wait_physics_frames(500)
	assert_eq(p.state, BreakPiece.State.GONE)
	assert_false(p.prop.visible, "samt Schrift")
	assert_false(_group._crowd.visible, "die Gruppe kommt erst auf Stufe 3")


func test_was_nicht_dasteht_trifft_niemand() -> void:
	await _build(1)
	for p in _wreck.index.pieces:
		assert_true(p.absent, p.id)
	_ram(Vector3(-3.6, 0, 12))
	await wait_physics_frames(150)
	assert_eq(_gone(), 0)
	assert_eq(_wreck.book.entries, [] as Array[Dictionary])
	# Auch einem Gast glaubt der Host so einen Treffer nicht
	var ghost: BreakPiece = _of(&"yard_sign")[0]
	_stage.van.place(Transform3D(Basis(), ghost.foot()))
	assert_false(_wreck._is_likely(_stage.van.seats.authority(), ghost.id, ghost.foot(), Vector2.ZERO, Vector3.FORWARD))


func test_mit_der_naechsten_stimmung_stehen_neue_schilder() -> void:
	await _build(3)
	_wreck.apply_save(_everything())
	await wait_physics_frames(3)
	assert_eq(_gone(), 8)
	_change(2)
	assert_eq(_gone(), 0, "alles neu")
	assert_eq(_wreck.book.entries.size(), 0)
	assert_false(_group._crowd.visible)
	assert_true(_of(&"yard_sign").all(func(p: BreakPiece) -> bool: return p.prop.is_visible_in_tree()))
	assert_true(_of(&"protest_sign").all(func(p: BreakPiece) -> bool: return p.absent))
	_wreck.apply_save(_everything().slice(0, 1))
	_change(3)
	assert_eq(_gone(), 0, "auch wenn es schlimmer wird")
	assert_true(_group._crowd.visible)


func test_ein_fest_ohne_wirkung_repariert_nichts() -> void:
	await _build(2)
	_wreck.apply_save(_everything())
	Game.sim_event.emit({"type": &"street_party", "site": Neighbors.SITE, "before": 2, "stage": 2})
	Game.sim_event.emit({"type": &"neighbors", "site": &"hall", "stage": 3, "up": true})
	assert_eq(_gone(), 8)
	Game.sim_event.emit({"type": &"street_party", "site": Neighbors.SITE, "before": 2, "stage": 1})
	assert_eq(_gone(), 0)
	assert_false(_group._signs.visible)


func test_geladener_stand_bleibt_kaputt() -> void:
	# Spielstand auf Stufe 3 mit umgefahrenen Schildern: Das Laden selbst ist kein Stufenwechsel
	Game.sim.force_footprint(3)
	Game.sim.take_events()
	await _build(3)
	var saved: Array = str_to_var(var_to_str(_everything()))
	_wreck.apply_save(saved)
	await wait_seconds(Neighbors.POLL_S + 0.3)
	assert_eq(_gone(), 8)
	assert_eq(_wreck.to_save().size(), 8)
	assert_false(_group._residents[0].has_sign())


## Ein Stand, in dem alles umgefahren ist
func _everything() -> Array:
	return _wreck.index.pieces.map(func(p: BreakPiece) -> Dictionary: return {"id": p.id, "foot": p.foot(), "lean": Vector2.ZERO, "at": 0.0})
