extends GutTest
## Vom Blick zum Strich: Glättung, Breite, Dreiecke, Handschrift.

const INKS := [Color.BLACK, Color.BLUE, Color.RED, Color.GREEN]


func _draw(frames: int, dt: float, path: Callable, tool := 0) -> Array[BoardLog.Piece]:
	var pen := BoardPen.new()
	var out: Array[BoardLog.Piece] = []
	pen.start(path.call(0.0), tool)
	for i in range(1, frames + 1):
		pen.move(path.call(float(i) / frames), dt)
		if i % 3 == 0:
			var p := pen.take()
			if p:
				out.append(p)
	pen.finish()
	out.append(pen.take())
	assert_false(pen.drawing())
	return out


func _points(pieces: Array[BoardLog.Piece]) -> PackedVector2Array:
	var all := PackedVector2Array()
	for p in pieces:
		all.append_array(p.at)
	return all


func test_schneller_bogen_ohne_luecken() -> void:
	# Halbkreis von 1,2 m Breite in einer Viertelsekunde bei 60 Bildern
	var arc := func(t: float) -> Vector2: return Vector2(1600, 1300) + Vector2.from_angle(PI + PI * t) * 1200.0
	var pieces := _draw(15, 1.0 / 60.0, arc)
	assert_true(pieces[0].begins())
	assert_true(pieces[-1].ends())
	var ink := BoardInk.new(PackedColorArray(INKS))
	var trails := {}
	for p in pieces:
		p.sid = 1
		ink.add(p, trails)
	assert_eq(trails.size(), 0, "Strich ist zu Ende")
	# Aufeinanderfolgende Kanten des Bands knicken kaum: rund trotz weniger Punkte
	var mids := PackedVector2Array()
	for i in range(0, ink.points.size() - 1):
		if ink.uvs[i].x < 0.0 and ink.uvs[i + 1].x > 0.0:
			mids.append((ink.points[i] + ink.points[i + 1]) * 0.5)
	assert_gt(mids.size(), 14)
	for i in range(2, mids.size()):
		var a := mids[i - 1] - mids[i - 2]
		var b := mids[i] - mids[i - 1]
		if a.length() > 1.0 and b.length() > 1.0:
			assert_lt(absf(a.angle_to(b)), 0.45)


func test_paketgrenzen_aendern_das_bild_nicht() -> void:
	var wave := func(t: float) -> Vector2: return Vector2(300 + 1500 * t, 800 + 200 * sin(t * 18.0))
	var pieces := _draw(90, 1.0 / 60.0, wave, 2)
	var parts := BoardInk.new(PackedColorArray(INKS))
	var trails := {}
	var whole := BoardLog.Piece.new()
	whole.tool = 2
	whole.flags = BoardLog.BEGIN | BoardLog.END
	for p in pieces:
		p.sid = 7
		parts.add(p, trails)
		whole.at.append_array(p.at)
		whole.wide.append_array(p.wide)
	var one := BoardInk.new(PackedColorArray(INKS))
	one.add(whole, {})
	assert_eq(parts.points, one.points)
	assert_eq(parts.indices, one.indices)


func test_ruhige_hand_macht_keine_punkte() -> void:
	var still := func(_t: float) -> Vector2: return Vector2(500, 500)
	assert_eq(_points(_draw(120, 1.0 / 60.0, still)).size(), 1, "ein Tupfer ist ein Punkt")
	var ink := BoardInk.new(PackedColorArray(INKS))
	var dot := _draw(5, 1.0 / 60.0, still)
	for p in dot:
		ink.add(p, {})
	assert_eq(ink.indices.size() / 3, BoardInk.DISC)


func test_breite_folgt_dem_tempo() -> void:
	assert_almost_eq(BoardPen.width(0.0), BoardPen.SLOW_WIDTH, 0.001)
	assert_almost_eq(BoardPen.width(5.0), BoardPen.FAST_WIDTH, 0.001)
	var line := func(t: float) -> Vector2: return Vector2(200 + 2400 * t, 700)
	var slow := _draw(480, 1.0 / 60.0, line)
	var quick := _draw(30, 1.0 / 60.0, line)
	assert_gt(slow[4].wide[0], quick[-2].wide[0])


func test_scharfe_ecke_bleibt_scharf() -> void:
	var ink := BoardInk.new(PackedColorArray(INKS))
	var p := BoardLog.Piece.new()
	p.flags = BoardLog.BEGIN | BoardLog.END
	p.at = PackedVector2Array([Vector2(100, 100), Vector2(300, 100), Vector2(110, 130)])
	p.wide = PackedByteArray([50, 50, 50])
	ink.add(p, {})
	var reach := 0.0
	for v in ink.points:
		reach = maxf(reach, v.x)
	assert_gt(reach, 303.0, "die Spitze ist nicht abgeschnitten")


func test_schwamm_ist_breit() -> void:
	var line := func(t: float) -> Vector2: return Vector2(600 + 900 * t, 900)
	var ink := BoardInk.new(PackedColorArray(INKS))
	for p in _draw(40, 1.0 / 60.0, line, BoardLog.WIPE):
		p.sid = 1
		assert_eq(p.wide.size(), 0)
		ink.add(p, {} if p.begins() else {})
	var lo := INF
	var hi := -INF
	for v in ink.points:
		lo = minf(lo, v.y)
		hi = maxf(hi, v.y)
	assert_almost_eq(hi - lo, BoardLog.WIPE_WIDTH + 2.0 * BoardInk.PAD, 3.0)
	assert_eq(ink.colors[0].a, BoardInk.DAB, "der Shader erkennt das Aufsetzen …")
	assert_true(ink.colors.has(Color(0, 0, 0, 0)), "… und den Schwamm an der Farbe")


func test_handschrift_kann_alle_zeichen_der_startbilder() -> void:
	for id: StringName in [&"garage", &"hall", &"bar"]:
		var seen := []
		var log := BoardScript.start_picture(id, func(t: String) -> String:
			seen.append(t)
			return t)
		assert_gt(seen.size(), 5)
		for text: String in seen:
			for c in text.to_upper():
				assert_true(c == " " or BoardScript.GLYPHS.has(c), "Zeichen %s in „%s“" % [c, text])
		assert_between(log.bytes, 2000, 9000, "Startbild %s bleibt klein" % id)
		assert_not_null(BoardLog.unpack(log.pack()))
		assert_eq(BoardScript.start_picture(id, func(t: String) -> String: return t).checksum(), log.checksum(), "bei allen gleich")


func test_lange_uebersetzungen_bleiben_auf_dem_board() -> void:
	for id: StringName in [&"garage", &"hall", &"bar"]:
		var log := BoardScript.start_picture(id, func(t: String) -> String: return t + " ÄÖÜß und noch viel mehr Text")
		for p in log.pieces:
			var b := p.bounds().grow(-8.0)
			assert_true(b.position.x > 20 and b.end.x < BoardLog.SIZE.x - 20, "Rand frei in %s" % id)


func test_schrift_haelt_ihre_breite() -> void:
	var s := BoardScript.new()
	assert_almost_eq(s.write("HELLO 42", Vector2(100, 100), 120, 0), BoardScript.width("HELLO 42", 120), 12.0)
	s.fit("A VERY LONG LINE OF TEXT", Vector2(100, 400), 120, 500, 0)
	assert_lt(s.log.pieces[-1].bounds().end.x, 640.0)
