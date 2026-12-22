extends GutTest
## Dart auf dem Host: wer werfen darf, wer im Weg steht, wann die Tafel es zeigt, Beitritt und Spielstand.

class FakeHud extends Node:
	func toast(_text: String, _c: Color) -> void:
		pass

class FakeWorld extends Node3D:
	var bar := Bar.new()
	var hud := FakeHud.new()
	var blobs := {}
	var local_blob: Blob
	func _init() -> void:
		add_child(bar)
		add_child(hud)

const T20 := Vector2(0, 0.145)
const HAND := Vector3(0.1, 0.1, 2.7)

var world: FakeWorld
var darts: DartsSync
var me := 1


func before_each() -> void:
	world = FakeWorld.new()
	add_child_autofree(world)
	darts = DartsSync.new(world)
	world.add_child(darts)
	darts.set_process(false)
	me = darts.me()
	_blob(me, DartLane.LINE + 0.3)


## Blob in der Bahn, z Meter vor der Scheibe.
func _blob(id: int, z: float, x := 0.0) -> Blob:
	var b := Blob.new()
	b.setup(id, false, Color.CORAL, "Blob %d" % id)
	world.blobs[id] = b
	world.add_child(b)
	b.set_physics_process(false)
	b.global_position = darts.corner.board.global_transform * Vector3(x, Bar.FLOOR_Y - Bar.DARTS.origin.y, z)
	return b


func _run(seconds: float) -> void:
	for i in ceili(seconds / 0.05):
		darts._process(0.05)
		darts.corner._process(0.05)


func _start() -> void:
	darts.ask(&"join")
	darts.ask(&"start")
	_run(0.1)


func test_mitmachen_werfen_und_erst_nach_dem_flug_anzeigen() -> void:
	_start()
	assert_true(darts.shown.playing())
	darts.throw(HAND, T20)
	assert_eq(darts.game.state.score(me), 241, "der Host zählt sofort")
	assert_eq(darts.shown.state.score(me), 301, "die Tafel erst, wenn der Pfeil steckt")
	assert_gt(darts.waiting, 0.0)
	_run(DartLane.FLIGHT + 0.1)
	assert_eq(darts.shown.state.score(me), 241)
	assert_eq(darts.waiting, 0.0)
	assert_eq(darts.corner._stuck.size(), 1)
	assert_eq(darts.corner._flying.size(), 0)


func test_nur_hinter_der_linie_und_nur_wer_dran_ist() -> void:
	_start()
	world.blobs[me].global_position = darts.corner.board.global_transform * Vector3(0, -1.4, 1.2)
	darts._judge(me, HAND, T20)
	assert_eq(darts.game.state.score(me), 301, "zu nah")
	world.blobs[me].global_position = darts.corner.board.global_transform * Vector3(0, -1.4, DartLane.LINE + 0.3)
	darts._judge(me, Vector3(NAN, 0, 0), T20)
	darts._judge(me, HAND, Vector2(INF, 0))
	assert_eq(darts.game.state.score(me), 301, "Unsinn zählt nicht")
	darts._judge(me, Vector3(50, 0, 3), T20)
	assert_eq(darts.game.state.score(me), 241)
	assert_lt((darts._news[-1].throw.from as Vector3).length(), 5.0, "der Pfeil startet beim Werfer, nicht irgendwo")


func test_wer_im_weg_steht_bekommt_den_pfeil_und_es_zaehlt_trotzdem() -> void:
	var other := _blob(7, 1.4)
	_blob(8, 1.0, 1.4)
	assert_eq(darts.blocker(me, HAND, T20), 7)
	assert_eq(darts.blocker(7, HAND, T20), 0, "sich selbst trifft niemand")
	_start()
	darts.throw(HAND, T20)
	_run(DartLane.FLIGHT + 0.1)
	assert_eq(darts.corner.stuck_in(other), 1)
	assert_eq(darts.corner._stuck.size(), 0, "in der Scheibe steckt er nicht")
	assert_eq(darts.shown.state.score(me), 241)


func test_wer_geht_ist_raus() -> void:
	_blob(7, 3.0, 0.6)
	darts._do(7, &"join")
	_start()
	assert_eq(darts.shown.state.players.size(), 2)
	world.blobs[7].global_position += Vector3(40, 0, 0)
	_run(DartsSync.CHECK_S + 0.1)
	assert_eq(darts.shown.state.players, [me] as Array[int])
	darts._do(7, &"join")
	assert_false(darts.game.state.has(7), "von weit weg macht niemand mit")
	darts.host_player_left(me)
	_run(0.1)
	assert_eq(darts.shown.state.phase, MatchState.Phase.OVER)
	assert_true(darts.shown.state.players.is_empty())


func test_beitritt_bekommt_den_stand() -> void:
	_start()
	darts.throw(HAND, T20)
	_run(0.5)
	var data: Dictionary = bytes_to_var(var_to_bytes(darts.snapshot()))
	var late := DartsSync.new(world)
	world.add_child(late)
	late.set_process(false)
	late.apply_snapshot(data)
	assert_eq(late.shown.to_dict(), darts.shown.to_dict())
	assert_eq(late.corner._stuck.size(), 1, "der Pfeil steckt schon")
	for bad: Variant in [null, 4, {}, {"game": {}, "records": 3}]:
		late.apply_snapshot(bad)
	pass_test("kaputte Stände stören nicht")


func test_bestmarken_ueberstehen_den_spielstand() -> void:
	_start()
	for i in 3:
		darts.throw(HAND, T20)
		_run(0.6)
	assert_eq(darts.records.turn, 180)
	var d := SaveGame.decode(SaveGame.encode({"version": 1, "world": {"darts": darts.to_save()}}))
	var again := DartsSync.new(world)
	world.add_child(again)
	again.set_process(false)
	again.apply_save((d.world as Dictionary).darts)
	assert_eq(again.records.to_dict(), darts.records.to_dict())
	assert_false(again.shown.playing(), "die Partie selbst wird nicht gespeichert")
	again.apply_save(null)
	assert_eq(again.records.turn, 0)


func test_hinweise_passen_zur_lage() -> void:
	var c := darts.corner
	var b: Blob = world.blobs[me]
	assert_string_contains(c.interaction_prompt(b), "Join")
	c.interact(b)
	_run(0.05)
	assert_string_contains(c.interaction_prompt(b), "Start")
	c.interact(b)
	_run(0.05)
	assert_string_contains(c.interaction_prompt(b), "Your throw")
	b.global_position = c.board.global_transform * Vector3(0, -1.4, 1.0)
	assert_string_contains(c.interaction_prompt(b), "line")
	c.inspect(b)
	_run(0.05)
	assert_false(darts.playing_here())


func test_hand_dreht_sich_auch_leer_sauber() -> void:
	var shaft := Vector3(0.1, -0.2, 1.0).normalized()
	for held: Vector3 in [Vector3.LEFT, Vector3.BACK, Vector3.FORWARD, Vector3.ZERO, Vector3(-0.8, 0.1, 0.3)]:
		var b := DartHand.hand_turn(shaft, held)
		assert_almost_eq(b.determinant(), 1.0, 0.001, "gültige Drehung für %s" % held)
		if held != Vector3.ZERO:
			assert_almost_eq((b * held.normalized()).dot(shaft), 1.0, 0.001, "Pfeil zeigt entlang des Schafts")
