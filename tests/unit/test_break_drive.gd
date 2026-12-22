extends GutTest
## Umfahren mit echter Physik: Der Van fährt auf einer Platte in einen Zaun, eine Laterne, eine Leitplanke.

## Gerade so viel Welt, wie BreakSync braucht
class Stage:
	extends Node3D
	class Flat:
		func height(_x: float, _z: float) -> float:
			return 0.0
	class Clock:
		var clock := DayClock.new()
	var valley := Flat.new()
	var day_night := Clock.new()
	var blobs := {}
	var local_blob: Blob
	var van: Van
	var body := StaticBody3D.new()

const AT := Vector3(0, 0, -16)

var _stage: Stage
var _wreck: BreakSync
var _hits: Array = []


func before_each() -> void:
	Van.ensure_input_actions()
	_hits = []
	_stage = Stage.new()
	add_child_autofree(_stage)
	_stage.add_child(_stage.body)
	_solid(Vector3(400, 1, 400), Vector3(0, -0.5, 0))
	_wreck = BreakSync.new(_stage)
	_stage.add_child(_wreck)


func _solid(size: Vector3, pos: Vector3) -> CollisionShape3D:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = pos
	_stage.body.add_child(col)
	return col


## Stücke wie Street zeichnen, Van davor und los.
func _start(items: Array, speed := 13.0) -> void:
	_stage.add_child(Instances.merged(items, Vector3.ZERO, Instances.material()))
	_stage.van = Van.new()
	_stage.add_child(_stage.van)
	_stage.van.free_roll = true               # ohne Fahrer bremst er sonst von selbst
	_stage.van.global_position = Vector3(0, 0.1, 0)
	_wreck.van_struck.connect(func(p: Vector3, d: Vector3, k: float) -> void: _hits.append([p, d, k]))
	await wait_physics_frames(60)
	_stage.van.linear_velocity = Vector3(0, 0, -speed)


static func _item(piece: StringName, pos: Vector3, yaw := 0.0) -> Dictionary:
	return {"piece": piece, "color": Color.WHITE, "pos": pos, "yaw": yaw, "scale": 1.0}


func test_zaun_bricht_und_der_van_faehrt_weiter() -> void:
	var width: float = Kit.mesh(&"fence").get_aabb().size.x
	var row := _solid(Vector3(width * 5.0, 1.2, 0.1), AT + Vector3.UP * 0.6)
	var items := []
	for i in range(-2, 3):
		items.append(_item(&"fence", AT + Vector3(i * width, 0, 0)))
	await _start(items)
	assert_eq(_wreck.index.pieces.size(), 5)
	await wait_physics_frames(200)
	var gone := _wreck.index.pieces.filter(func(p: BreakPiece) -> bool: return p.state == BreakPiece.State.GONE)
	assert_between(gone.size(), 1, 3, "nur die Felder vor dem Van")
	assert_eq(_hits.size(), gone.size(), "ein Signal je Stück")
	assert_eq(_wreck.book.entries.size(), gone.size())
	assert_true(row.disabled, "die Reihe hat eine Lücke")
	assert_lt(_stage.van.global_position.z, AT.z - 3.0, "der Van ist hindurch")
	assert_between(_stage.van.linear_velocity.length(), 5.0, 12.5, "und etwas langsamer")
	for h: Array in _hits:
		assert_lt((h[1] as Vector3).z, -0.9, "Richtung des Van")
		assert_between(h[2], 0.05, 1.0)


func test_bruchstuecke_stoeren_niemanden() -> void:
	await _start([_item(&"fence", AT)])
	# Ohne Bild fliegen sonst keine; noch nicht zerlegt heißt: ein paar Bilder später
	_wreck.debris.burst(_wreck.index.pieces[0], Vector3(0, 0, -10), AT)
	await wait_process_frames(40)
	var flying := _wreck.debris.find_children("*", "RigidBody3D", true, false)
	assert_between(flying.size(), 1, 3)
	for b: RigidBody3D in flying:
		assert_eq(b.collision_layer, 0, "Van, Verkehr und Paketbote bemerken sie nicht")
		assert_true(b.position.is_finite())


func test_langsam_ist_der_zaun_ein_hindernis() -> void:
	_solid(Vector3(8, 1.2, 0.1), AT + Vector3(0, 0.6, 11.0))
	await _start([_item(&"fence", AT + Vector3(0, 0, 11.0))], 2.0)
	await wait_physics_frames(200)
	assert_eq(_wreck.index.pieces[0].state, BreakPiece.State.WHOLE)
	assert_gt(_stage.van.global_position.z, AT.z + 11.0)


func test_laterne_biegt_sich_und_bleibt() -> void:
	var post := _solid(Vector3(0.2, 3.0, 0.2), AT + Vector3.UP * 1.5)
	await _start([_item(&"lamp", AT)])
	await wait_physics_frames(200)
	var p := _wreck.index.pieces[0]
	assert_eq(p.state, BreakPiece.State.BENT)
	assert_gt(_wreck.book.entries[0].lean.length(), 0.3)
	assert_lt(_wreck.book.entries[0].lean.y, 0.0, "in Fahrtrichtung")
	assert_true(post.disabled, "man kommt daran vorbei")


func test_leitplanke_haelt() -> void:
	_solid(Vector3(8, 0.9, 0.3), AT + Vector3.UP * 0.45)
	await _start([_item(&"guardrail", AT)])
	await wait_physics_frames(200)
	assert_eq(_wreck.index.pieces.size(), 0, "gar nicht erst verzeichnet")
	assert_gt(_stage.van.global_position.z, AT.z, "Der Van bleibt davor")


func test_steht_nach_einem_tag_wieder_und_stand_laesst_sich_laden() -> void:
	var post := _solid(Vector3(0.4, 1.0, 0.4), AT + Vector3.UP * 0.5)
	await _start([_item(&"mailbox", AT)])
	await wait_physics_frames(260)
	assert_eq(_wreck.index.pieces[0].state, BreakPiece.State.GONE)
	assert_true(post.disabled)
	var saved := _wreck.to_save()
	_stage.van.place(Transform3D(Basis(), Vector3(0, 0.1, 60)))
	_stage.day_night.clock.advance_hours(BreakLog.KEEP + 1.0)
	await wait_physics_frames(150)
	assert_eq(_wreck.index.pieces[0].state, BreakPiece.State.WHOLE, "repariert")
	assert_false(post.disabled)
	assert_eq(_wreck.book.entries.size(), 0)
	# Nachzügler und Spielstand
	_wreck.apply_save(saved)
	await wait_physics_frames(4)
	assert_eq(_wreck.index.pieces[0].state, BreakPiece.State.GONE)
	assert_true(post.disabled)


func test_blumenkasten_auf_dem_tisch_geht_mit() -> void:
	await _start([_item(&"bench", AT), _item(&"bin", AT + Vector3.UP * 0.45)])
	assert_eq(_wreck.index.pieces[1].host, _wreck.index.pieces[0], "steht auf der Bank")
	await wait_physics_frames(200)
	assert_eq(_hits.size(), 1, "zusammen ein Treffer")
