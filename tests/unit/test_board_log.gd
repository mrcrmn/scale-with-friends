extends GutTest
## Protokoll des Whiteboards: packen und entpacken, Reihenfolge, Grenzen, Aufräumen, Text für den Spielstand.


func _piece(sid: int, tool: int, pts: Array, flags := BoardLog.BEGIN | BoardLog.END) -> BoardLog.Piece:
	var p := BoardLog.Piece.new()
	p.sid = sid
	p.tool = tool
	p.flags = flags
	p.at = PackedVector2Array(pts)
	if tool != BoardLog.WIPE:
		p.wide.resize(pts.size())
		p.wide.fill(52)
	return p


func _line(from: Vector2, to: Vector2, gap: float) -> Array:
	var out := []
	var n := maxi(ceili(from.distance_to(to) / gap), 1)
	for i in n + 1:
		out.append(from.lerp(to, float(i) / n).round())
	return out


func test_packen_und_entpacken() -> void:
	var log := BoardLog.new()
	log.append(_piece(1, 2, [Vector2(0, 0), Vector2(3200, 2000), Vector2(3199, 0), Vector2(40, 7)]))
	log.append(_piece(300, BoardLog.WIPE, [Vector2(100, 100), Vector2(90, 180)], BoardLog.BEGIN))
	var list: Array = BoardLog.unpack(log.pack())
	assert_eq(list.size(), 2)
	assert_eq(list[0].at, log.pieces[0].at)
	assert_eq(list[0].wide, log.pieces[0].wide)
	assert_eq(list[1].sid, 300)
	assert_eq(list[1].tool, BoardLog.WIPE)
	assert_true(list[1].begins())
	assert_false(list[1].ends())
	assert_eq(list[1].wide.size(), 0, "der Schwamm hat eine feste Breite")


func test_ein_strich_braucht_etwa_drei_bytes_je_punkt() -> void:
	var p := _piece(12, 1, _line(Vector2(200, 300), Vector2(1400, 900), 8.0))
	assert_lt(BoardLog.pack_piece(p).size(), p.at.size() * 3 + 10)
	var w := _piece(12, BoardLog.WIPE, _line(Vector2(200, 300), Vector2(1400, 900), 20.0))
	assert_lt(BoardLog.pack_piece(w).size(), w.at.size() * 2 + 10)


func test_kaputte_bytes_fallen_auf() -> void:
	var good := BoardLog.pack_piece(_piece(1, 0, [Vector2(10, 10), Vector2(30, 30)]))
	assert_not_null(BoardLog.unpack(good))
	assert_null(BoardLog.unpack(good.slice(0, good.size() - 1)), "abgeschnitten")
	assert_null(BoardLog.unpack(PackedByteArray([0x07, 1, 0])), "Werkzeug gibt es nicht")
	assert_null(BoardLog.unpack(PackedByteArray([0x80, 1, 0])), "unbekannte Kopfbits")
	assert_null(BoardLog.unpack(PackedByteArray([0, 1, 0xff, 0xff, 0xff, 0x7f])), "Anzahl passt nicht")
	assert_null(BoardLog.unpack(PackedByteArray([0, 1, 1, 1, 0, 50])), "Punkt neben dem Board (x = −1)")
	assert_null(BoardLog.unpack(PackedByteArray([0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff])))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 300:
		var junk := PackedByteArray()
		for k in rng.randi_range(1, 60):
			junk.append(rng.randi_range(0, 255))
		var list: Variant = BoardLog.unpack(junk)
		if list != null:
			for p: BoardLog.Piece in list:
				for at in p.at:
					assert_true(at.x >= 0 and at.y >= 0 and at.x <= BoardLog.SIZE.x and at.y <= BoardLog.SIZE.y)


func test_nachbarn_desselben_strichs_wachsen_zusammen() -> void:
	var log := BoardLog.new()
	log.append(_piece(1, 0, [Vector2(10, 10), Vector2(20, 10)], BoardLog.BEGIN))
	log.append(_piece(1, 0, [Vector2(30, 10)], 0))
	assert_eq(log.pieces.size(), 1)
	log.append(_piece(2, BoardLog.WIPE, [Vector2(10, 10)], BoardLog.BEGIN))
	log.append(_piece(1, 0, [Vector2(40, 10)], BoardLog.END))
	assert_eq(log.pieces.size(), 3, "Fremdes dazwischen: die Reihenfolge bleibt erhalten")
	assert_eq(log.pieces[0].at.size(), 3)
	assert_eq(log.next_sid, 3)


func test_text_fuer_spielstand() -> void:
	var log := BoardLog.new()
	for i in 20:
		log.append(_piece(i + 1, i % 5, _line(Vector2(100 + i * 50, 200), Vector2(900, 1200 + i * 10), 8.0)))
	var text := log.to_text()
	var other := BoardLog.new()
	assert_true(other.from_text(JSON.parse_string(JSON.stringify(text))))
	assert_eq(other.checksum(), log.checksum())
	assert_eq(other.next_sid, log.next_sid)
	assert_eq(other.bytes, log.bytes)
	assert_true(other.from_text(""))
	assert_eq(other.pieces.size(), 0, "leeres Board")
	assert_eq(BoardLog.new().to_text(), "")


func test_kaputter_text_gibt_leeres_board() -> void:
	var log := BoardLog.new()
	log.append(_piece(1, 0, [Vector2(10, 10)]))
	assert_false(log.from_text(Marshalls.raw_to_base64(PackedByteArray([0xff, 0x01, 0x02]).compress(FileAccess.COMPRESSION_DEFLATE))))
	assert_eq(log.pieces.size(), 0)
	assert_eq(log.bytes, 0)


func test_grenzen() -> void:
	var log := BoardLog.new()
	var sid := 1
	while log.has_room(0):
		log.append(_piece(sid, 0, _line(Vector2(0, sid % 2000), Vector2(3000, sid % 2000), 6.0)))
		sid += 1
	assert_between(log.bytes, BoardLog.MAX_INK, BoardLog.MAX_INK + 4096)
	assert_true(log.has_room(BoardLog.WIPE), "wischen geht noch")
	assert_lt(absi(log.pack().size() - log.bytes), 1024, "die mitgeführte Größe stimmt ungefähr")


func test_aufraeumen_wirft_ueberwischtes_weg() -> void:
	var log := BoardLog.new()
	log.append(_piece(1, 0, _line(Vector2(600, 600), Vector2(1000, 600), 8.0)))
	log.append(_piece(2, 1, _line(Vector2(600, 1500), Vector2(1000, 1500), 8.0)))
	# Zweimal breit über den ersten Strich, der zweite bleibt stehen
	for sid in [3, 4]:
		for y in [560, 640]:
			log.append(_piece(sid * 10 + y, BoardLog.WIPE, _line(Vector2(400, y), Vector2(1200, y), 20.0)))
	log.append(_piece(9999, 2, _line(Vector2(700, 610), Vector2(900, 610), 8.0)))
	var gone := BoardLog.spare(log.pack())
	assert_true(gone.has(0), "Strich unter dem Schwamm")
	assert_false(gone.has(1), "unberührter Strich")
	assert_false(gone.has(log.pieces.size() - 1), "danach Gemaltes")
	for i in [2, 3, 4, 5]:
		assert_true(gone.has(i), "Wischer ohne Farbe darunter")
	var before := log.bytes
	log.drop(gone)
	assert_eq(log.pieces.size(), 2)
	assert_lt(log.bytes, before)
	assert_eq(log.bytes, _packed_size(log))


func test_aufraeumen_laesst_halb_gewischtes_stehen() -> void:
	var log := BoardLog.new()
	log.append(_piece(1, 0, _line(Vector2(200, 600), Vector2(2400, 600), 8.0)))
	log.append(_piece(2, BoardLog.WIPE, _line(Vector2(1200, 600), Vector2(2600, 600), 20.0)))
	log.append(_piece(3, BoardLog.WIPE, _line(Vector2(1200, 600), Vector2(2600, 600), 20.0)))
	log.append(_piece(4, 0, [Vector2(10, 10)]))
	assert_eq(BoardLog.spare(log.pack()).size(), 0)


func test_offene_striche_bleiben() -> void:
	var log := BoardLog.new()
	log.append(_piece(1, 0, [Vector2(600, 600), Vector2(640, 600)], BoardLog.BEGIN))
	for sid in [2, 3]:
		log.append(_piece(sid, BoardLog.WIPE, _line(Vector2(300, 600), Vector2(900, 600), 20.0)))
	log.append(_piece(4, 0, [Vector2(3000, 10)]))
	assert_false(BoardLog.spare(log.pack()).has(0))


func _packed_size(log: BoardLog) -> int:
	var n := 0
	for p in log.pieces:
		n += BoardLog.pack_piece(p).size()
	return n
