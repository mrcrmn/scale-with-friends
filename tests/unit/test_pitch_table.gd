extends GutTest
## Pitch & Guess an den Whiteboards: Wer bekommt welche Nachricht, wem gehört das Board, ist das alte
## Bild danach wieder da, und lassen die Zahlentasten die Hotbar in Ruhe?

const S := PitchRound.Stage


class FakeSync extends Node:
	var has_snapshot := true


class FakeWorld extends Node:
	var boards: BoardSync
	var pitch: PitchTable
	var sync := FakeSync.new()
	var blobs := {}
	var local_blob: Blob
	func _init() -> void:
		add_child(sync)


## Boards ohne echte Blobs: Arme gibt es nicht, geliehene Stifte werden nur gezählt.
class Boards extends BoardSync:
	var lent := 0
	func _blob(_peer: int) -> Blob:
		return null
	func take(_b: Whiteboard, _slot: int) -> void:
		lent += 1


## Tisch, der mitschreibt, statt zu senden.
class Table extends PitchTable:
	var sent := {}                 ## Peer → alle Nachrichten an ihn
	func me() -> int:
		return 1
	func decides() -> bool:
		return true
	func _send(peer: int, _index: int, view: Dictionary) -> void:
		sent.get_or_add(peer, []).append(view)


var world: FakeWorld
var table: Table
var _players := {}


func before_each() -> void:
	Controls.ensure()
	_players = Net.players
	Net.players = {1: {}, 2: {}, 3: {}, 4: {}}
	world = FakeWorld.new()
	add_child_autofree(world)
	world.boards = autofree(Boards.new(world))
	for key: StringName in [&"garage", &"hall", &"bar"]:
		var b := Whiteboard.new(key, false, world.boards.boards.size())
		b.boards = world.boards
		b.position = Vector3(30.0 * b.index, 1.55, 0)
		add_child_autofree(b)
		world.boards.boards.append(b)
		world.boards._stamp.append(0)
		world.boards._tidy_at.append(BoardSync.TIDY_FROM)
	world.boards.start_pictures()
	table = Table.new(world)
	world.pitch = table
	world.add_child(table)
	for p in 4:
		_stand(p + 1, 0)


func after_each() -> void:
	Net.players = _players


## Spieler vor dieses Board stellen.
func _stand(peer: int, board: int, distance := 2.0) -> void:
	if not world.blobs.has(peer):
		world.blobs[peer] = Node3D.new()
		add_child_autofree(world.blobs[peer])
	world.blobs[peer].global_position = Vector3(30.0 * board, 0, distance)


func _play(peers: Array, board := 0) -> void:
	for p: int in peers:
		table._host_wish(p, board, PitchTable.Wish.JOIN)
	table._host_wish(peers[0], board, PitchTable.Wish.START)


func _ink(b: Whiteboard) -> int:
	return b.feed.log.checksum()


## Zeit in kleinen Schritten vergehen lassen, wie im Spiel.
func _run(seconds: float) -> void:
	for i in ceili(seconds / 0.5):
		table._process(0.5)


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	return e


# --- Geheimnis ----------------------------------------------------------------------------------

## Eine ganze Partie zu dritt mit einem Zuschauer: In keiner Nachricht an jemand anderen als den
## Zeichner steht der Begriff vor der Auflösung, auch nicht als Teil eines anderen Feldes.
func test_word_only_ever_reaches_the_drawer() -> void:
	_play([1, 2, 3])
	var truth := {}
	var guard := 0
	while table.match_round.live() and guard < 2000:
		guard += 1
		var r := table.match_round
		truth[r.turn_no] = r.word
		if r.stage == S.DRAW and guard % 7 == 0:
			for p: int in [2, 3]:
				table._host_guess(p, r.turn_no, guard % 6)
		table._process(0.5)
	assert_eq(truth.size(), 6)
	var checked := 0
	for peer: int in [2, 3, 4]:
		for v: Dictionary in table.sent[peer]:
			if not (v.stage in [S.READY, S.DRAW]):
				continue
			checked += 1
			var secret: String = truth[v.turn]
			if v.drawer == peer:
				assert_eq(v.word, secret)
				continue
			assert_false(v.has("word"), "an %d in Zug %d" % [peer, v.turn])
			var rest := v.duplicate()
			var six: Array = Array(rest.get("options", []))
			rest.erase("options")
			assert_false(str(rest).contains(secret), str(rest))
			assert_eq(six.size(), 6 if v.stage == S.DRAW else 0)
	assert_gt(checked, 30)


func test_only_the_word_itself_differs_between_drawer_and_others() -> void:
	_play([1, 2, 3])
	_run(PitchRound.READY_S)
	var r := table.match_round
	var a := r.view(1)
	a.erase("word")
	assert_eq(a, r.view(4), "Zuschauer sehen alles außer dem Begriff")


# --- Board --------------------------------------------------------------------------------------

func test_old_picture_comes_back() -> void:
	for board in 3:
		var b := world.boards.boards[board]
		var before := _ink(b)
		for p: int in [1, 2]:
			_stand(p, board)
		_play([1, 2], board)
		assert_eq(b.feed.log.pieces.size(), 0, "zum Malen ist das Board leer")
		_run(PitchRound.READY_S)
		for piece in PitchSketches.of("Robot").pieces:
			b.feed.log.append(piece)
		_run((PitchRound.DRAW_S + PitchRound.REVEAL_S + PitchRound.READY_S + 2.0) * 6)
		assert_eq(table.stage(), S.OVER)
		_run(PitchRound.OVER_S + 1.0)
		assert_eq(table.stage(), S.LOBBY)
		assert_eq(_ink(b), before, "Board %s" % b.key)
		assert_eq(b.artist, -1, "jeder darf wieder malen")
		assert_eq(table.board, -1)


func test_picture_comes_back_when_everybody_leaves() -> void:
	var b := world.boards.boards[0]
	var before := _ink(b)
	_play([1, 2, 3])
	for p: int in [3, 1, 2]:
		table.host_player_left(p)
	assert_eq(_ink(b), before)
	assert_eq(table.board, -1)


func test_saving_in_the_middle_keeps_the_old_picture() -> void:
	var b := world.boards.boards[1]
	for p: int in [1, 2]:
		_stand(p, 1)
	var before := b.feed.log.to_text()
	_play([1, 2], 1)
	_run(PitchRound.READY_S)
	b.feed.log.append(PitchSketches.of("Cloud").pieces[0])
	var saved := table.original(world.boards.state())
	assert_eq(saved.list[1].ink, before)
	assert_ne(world.boards.state().list[1].ink, before, "wer gerade beitritt, bekommt das laufende Bild")
	assert_eq(saved.list[0].ink, world.boards.boards[0].feed.log.to_text(), "andere Boards bleiben, wie sie sind")


func test_board_belongs_to_the_drawer() -> void:
	var b := world.boards.boards[0]
	_play([1, 2, 3])
	assert_eq([b.free_for(1), b.free_for(2)], [false, false], "erst lesen, dann malen")
	_run(PitchRound.READY_S)
	assert_eq([b.free_for(1), b.free_for(2), b.free_for(4)], [true, false, false])
	assert_true(world.boards.boards[1].free_for(2), "die anderen Boards gehören weiter allen")
	_run(PitchRound.DRAW_S)
	assert_false(b.free_for(1), "Zeit um, Stift weg")


# --- Mitmachen ----------------------------------------------------------------------------------

func test_joining_needs_to_be_close() -> void:
	_stand(2, 0, 30.0)
	_play([1, 2])
	assert_eq(table.players(), [1])
	assert_eq(table.stage(), S.LOBBY)
	_stand(2, 0)
	_play([2])
	assert_eq(table.stage(), S.READY)


func test_one_game_at_a_time() -> void:
	_play([1, 2])
	_stand(3, 2)
	table._host_wish(3, 2, PitchTable.Wish.JOIN)
	assert_false(table.plays(3))
	assert_eq(table.board, 0)
	assert_eq(table.prompt(world.boards.boards[2]), "")


func test_walking_away_leaves_the_game() -> void:
	_play([1, 2, 3])
	_stand(3, 0, 40.0)
	_run(PitchTable.AWAY_S - 1.0)
	assert_true(table.plays(3), "kurz Kaffee holen ist erlaubt")
	_run(2.0)
	assert_false(table.plays(3))
	assert_true(table.live())


func test_late_guest_gets_the_running_turn_without_the_word() -> void:
	assert_eq(table.snapshot_for(4), {}, "ohne Partie gibt es nichts zu erzählen")
	_play([1, 2])
	_run(PitchRound.READY_S + 10.0)
	var d := table.snapshot_for(4)
	assert_eq(d.board, 0)
	assert_eq(d.view.stage, S.DRAW)
	assert_false(d.view.has("word"))
	assert_almost_eq(float(d.view.time), 65.0, 1.1)
	table._host_wish(4, 0, PitchTable.Wish.JOIN)
	assert_true(table.match_round.may_guess(4), "darf gleich mitraten")


# --- Tasten -------------------------------------------------------------------------------------

func test_number_keys_guess_and_leave_the_hotbar_alone() -> void:
	world.local_blob = autofree(Blob.new())
	_play([2, 1])
	assert_true(table.takes_keys(), "auch vor dem Malen schaltet keiner mehr um")
	_run(PitchRound.READY_S)
	table._input(_key(KEY_4))
	assert_eq(table.last_guess, 3)
	assert_true(get_viewport().is_input_handled())
	assert_eq(table.match_round.solved.size() + table.match_round.wrong.size(), 1)


func test_drawer_keeps_the_hotbar() -> void:
	world.local_blob = autofree(Blob.new())
	_play([1, 2])
	_run(PitchRound.READY_S)
	assert_false(table.takes_keys(), "der Zeichner wechselt mit 1–6 die Farbe")
	table._input(_key(KEY_4))
	assert_eq((world.boards as Boards).lent, 1, "und bekommt genau einmal einen Stift in die Hand")
	assert_eq(table.last_guess, -1)


func test_nobody_steals_keys_outside_the_game() -> void:
	world.local_blob = autofree(Blob.new())
	_play([2, 3])
	_run(PitchRound.READY_S)
	assert_false(table.takes_keys())
	world.local_blob.phone_open = true
	_play([1])
	assert_true(table.plays(1))
	table._input(_key(KEY_1))
	assert_eq(table.last_guess, -1, "mit dem Telefon in der Hand gehören die Tasten dem Telefon")


func test_x_twice_to_leave() -> void:
	world.local_blob = autofree(Blob.new())
	_play([1, 2, 3])
	table._input(_key(KEY_X))
	assert_true(table.plays(1))
	assert_true(table.leaving())
	table._input(_key(KEY_X))
	assert_false(table.plays(1))
	assert_true(table.live(), "die anderen spielen weiter")


# --- Bot ----------------------------------------------------------------------------------------

func test_every_sketch_fits_the_board_and_the_word_list() -> void:
	var known := PitchDeck.standard().words()
	for w in PitchSketches.words():
		assert_true(known.has(w), w)
		var ink := PitchSketches.of(w)
		assert_gt(ink.pieces.size(), 4, w)
		assert_lt(ink.bytes, BoardLog.MAX_INK / 4, w)
		var way := 0.0
		for p in ink.pieces:
			for i in range(1, p.at.size()):
				way += p.at[i].distance_to(p.at[i - 1])
		var seconds := way * BoardLog.STEP / PitchBot.SPEED + ink.pieces.size() * PitchBot.PAUSE
		assert_lt(seconds, PitchRound.DRAW_S * 0.7, "%s dauert zu lange" % w)
	assert_null(PitchSketches.of("Unicorn"))


## Durchscheinender Zeichner: Augen, Brauen und Mund verschwinden stärker als der Bauch davor.
func test_ghost_knows_the_face() -> void:
	var model: BlobModel = add_child_autofree(BlobModel.new(Color.CORAL, &""))
	var face := []
	var rest := []
	for p in model.find_children("*", "GeometryInstance3D", true, false):
		(face if PitchGhost._belongs_to_face(p, model) else rest).append(String(p.name))
	assert_gt(face.size(), 6, str(face))
	assert_gt(rest.size(), 4, str(rest))
	for word: String in ["Mouth", "Eye", "Brow", "Pupil"]:
		assert_false(rest.any(func(n: String) -> bool: return n.contains(word)), str(rest))
