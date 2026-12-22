extends GutTest
## Regeln rund ums Whiteboard: was der Host annimmt, wer zuerst kommt, wann Stifte zurückfinden.

const EYE := Vector3(0.8, 0.4, 1.2)
const PENS := [0, 4]


func _piece(tool: int, pts: Array, flags: int) -> BoardLog.Piece:
	var p := BoardLog.Piece.new()
	p.tool = tool
	p.flags = flags
	p.at = PackedVector2Array(pts)
	if tool != BoardLog.WIPE:
		p.wide.resize(pts.size())
		p.wide.fill(50)
	return p


func _ask(g: BoardGate, log: BoardLog, p: BoardLog.Piece, peer := 2, held := PENS, eye := EYE) -> int:
	return g.admit(peer, 0, log, p, held, eye)


func test_strich_bekommt_eine_nummer() -> void:
	var g := BoardGate.new()
	var log := BoardLog.new()
	var a := _piece(0, [Vector2(1000, 800)], BoardLog.BEGIN)
	assert_eq(_ask(g, log, a), BoardGate.Verdict.OK)
	var b := _piece(0, [Vector2(1100, 800)], BoardLog.BEGIN)
	assert_eq(_ask(g, log, b, 3), BoardGate.Verdict.OK)
	assert_ne(a.sid, b.sid)
	var c := _piece(0, [Vector2(1010, 800)], BoardLog.END)
	assert_eq(_ask(g, log, c), BoardGate.Verdict.OK)
	assert_eq(c.sid, a.sid)
	assert_eq(_ask(g, log, _piece(0, [Vector2(1010, 800)], 0)), BoardGate.Verdict.REFUSED, "Strich ist schon zu Ende")


func test_falsche_farbe_zu_weit_weg_zu_viel() -> void:
	var g := BoardGate.new()
	var log := BoardLog.new()
	var at := [Vector2(1000, 800)]
	assert_eq(_ask(g, log, _piece(2, at, BoardLog.BEGIN)), BoardGate.Verdict.REFUSED, "diesen Stift hat er nicht")
	assert_eq(_ask(g, log, _piece(0, at, BoardLog.BEGIN), 2, PENS, Vector3(0.8, 0.4, 6.0)), BoardGate.Verdict.REFUSED, "zu weit weg")
	assert_eq(_ask(g, log, _piece(0, at, BoardLog.BEGIN), 2, PENS, Vector3(0.8, 0.4, -0.5)), BoardGate.Verdict.REFUSED, "von hinten")
	var many := []
	many.resize(BoardLog.MAX_POINTS + 1)
	many.fill(at[0])
	assert_eq(_ask(g, log, _piece(0, many, BoardLog.BEGIN)), BoardGate.Verdict.REFUSED, "zu viele Punkte im Paket")
	assert_eq(_ask(g, log, _piece(0, [], 0)), BoardGate.Verdict.REFUSED, "leeres Paket")


func test_punkte_je_sekunde_sind_begrenzt() -> void:
	var g := BoardGate.new()
	var log := BoardLog.new()
	var many := []
	many.resize(BoardLog.MAX_POINTS)
	many.fill(Vector2(1000, 800))
	assert_eq(_ask(g, log, _piece(0, many, BoardLog.BEGIN)), BoardGate.Verdict.OK)
	var ok := 1
	while _ask(g, log, _piece(0, many, 0)) == BoardGate.Verdict.OK:
		ok += 1
	assert_eq(ok, int(BoardGate.BURST) / BoardLog.MAX_POINTS)
	g.tick(1.0)
	assert_eq(_ask(g, log, _piece(0, many, 0)), BoardGate.Verdict.OK, "nach einer Pause geht es weiter")


func test_volles_board() -> void:
	var g := BoardGate.new()
	var log := BoardLog.new()
	log.bytes = BoardLog.MAX_INK + 1
	assert_eq(_ask(g, log, _piece(0, [Vector2(1000, 800)], BoardLog.BEGIN)), BoardGate.Verdict.FULL)
	assert_eq(_ask(g, log, _piece(4, [Vector2(1000, 800)], BoardLog.BEGIN)), BoardGate.Verdict.OK, "wischen geht")


func test_abgang_schliesst_den_strich() -> void:
	var g := BoardGate.new()
	var log := BoardLog.new()
	var a := _piece(0, [Vector2(1000, 800)], BoardLog.BEGIN)
	_ask(g, log, a)
	var end := g.close(2)
	assert_eq(end[0], 0)
	assert_eq(end[1].sid, a.sid)
	assert_true(end[1].ends())
	assert_eq(g.close(2), [])


# --- Reihenfolge bei mehreren Spielern -------------------------------------------------------

func test_gleiches_protokoll_trotz_gleichzeitigem_malen() -> void:
	# Host nimmt abwechselnd Stücke zweier Gäste an, alle hören dieselbe Folge
	var feeds: Array[BoardFeed] = [BoardFeed.new(), BoardFeed.new(), BoardFeed.new()]
	var gate := BoardGate.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var own := [[], [], []]
	for guest: int in [1, 2]:
		for k in 6:
			var tool: int = 4 if guest == 2 else 0
			for part in 3:
				var flags := (BoardLog.BEGIN if part == 0 else 0) | (BoardLog.END if part == 2 else 0)
				var p := _piece(tool, [Vector2(900 + k * 30 + part * 9, 700 + k)], flags)
				own[guest].append([p, feeds[guest].predict(p)])
	while not own[1].is_empty() or not own[2].is_empty():
		var guest := rng.randi_range(1, 2)
		if own[guest].is_empty():
			guest = 3 - guest
		var next: Array = own[guest].pop_front()
		var sent: BoardLog.Piece = BoardLog.unpack(BoardLog.pack_piece(_as_sent(next[0])))[0]
		assert_eq(gate.admit(guest + 1, 0, feeds[0].log, sent, PENS, EYE), BoardGate.Verdict.OK)
		var data := BoardLog.pack_piece(sent)
		for i in 3:
			feeds[i].accept(_list(data), next[1] if i == guest else 0)
	assert_eq(feeds[1].log.checksum(), feeds[0].log.checksum())
	assert_eq(feeds[2].log.checksum(), feeds[0].log.checksum())
	assert_eq(feeds[1].waiting(), 0)


func _as_sent(p: BoardLog.Piece) -> BoardLog.Piece:
	var q := _piece(p.tool, Array(p.at), p.flags)
	q.sid = 0
	return q


func _list(data: PackedByteArray) -> Array[BoardLog.Piece]:
	var out: Array[BoardLog.Piece] = []
	out.assign(BoardLog.unpack(data))
	return out


func test_eigenes_wird_nicht_doppelt_gemalt() -> void:
	var f := BoardFeed.new()
	var p := _piece(0, [Vector2(100, 100)], BoardLog.BEGIN)
	var n := f.predict(p)
	assert_lt(p.sid, 0, "vorläufige Nummer")
	var back := _piece(0, [Vector2(100, 100)], BoardLog.BEGIN)
	back.sid = 12
	assert_eq(f.accept([back] as Array[BoardLog.Piece], n).size(), 0)
	assert_eq(f.known, {p.sid: 12})
	assert_false(f.stale)
	assert_eq(f.log.pieces[0].sid, 12)


func test_fremder_wischer_unter_eigenem_strich() -> void:
	var f := BoardFeed.new()
	f.predict(_piece(0, [Vector2(500, 500)], BoardLog.BEGIN))
	var far := _piece(4, [Vector2(2500, 1500)], BoardLog.BEGIN)
	assert_eq(f.accept([far] as Array[BoardLog.Piece]).size(), 1)
	assert_false(f.stale, "weit weg stört nicht")
	var near := _piece(4, [Vector2(550, 500)], BoardLog.BEGIN)
	f.accept([near] as Array[BoardLog.Piece])
	assert_true(f.stale, "der Wischer gehört unter den eigenen Strich")


func test_abgelehntes_verschwindet() -> void:
	var f := BoardFeed.new()
	var n := f.predict(_piece(0, [Vector2(500, 500)], BoardLog.BEGIN))
	f.refuse(n)
	assert_true(f.stale)
	assert_eq(f.waiting(), 0)
	assert_eq(f.log.pieces.size(), 0)


# --- Ablage --------------------------------------------------------------------------------

func test_ablage_gibt_jeden_stift_nur_einmal() -> void:
	var t := BoardTray.new()
	assert_true(t.give(1, 77))
	assert_false(t.give(1, 78), "der Platz ist leer")
	assert_eq(t.slot_of(77), 1)
	assert_eq(t.slot_of(0), -1)
	assert_eq(t.take_back(77), 1)
	assert_true(t.is_home(1))
	assert_eq(t.take_back(77), -1)


func test_stifte_finden_zurueck() -> void:
	var t := BoardTray.new()
	t.give(0, 5)
	assert_false(t.tick(0, BoardTray.Where.HELD, 9999.0), "in der Hand bleibt er")
	assert_true(t.tick(0, BoardTray.Where.LOST, 0.1))
	t.give(1, 6)
	var s := 0.0
	while not t.tick(1, BoardTray.Where.ALONE, 0.5):
		s += 0.5
	assert_almost_eq(s, 45.0, 1.0)
	assert_false(t.tick(2, BoardTray.Where.GONE, 999.0), "liegt schon da")


func test_boards_tauschen_ihre_stifte() -> void:
	var here := BoardTray.new()
	var there := BoardTray.new()
	here.give(2, 10)
	there.give(2, 20)
	BoardTray.swap(here, there, 2)      # Stift 20 (vom anderen Board) landet hier
	assert_true(here.is_home(2))
	assert_eq(there.slot_of(10), 2)
	assert_eq(there.slot_of(20), -1)
