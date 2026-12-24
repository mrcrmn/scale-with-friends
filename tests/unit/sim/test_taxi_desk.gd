extends GutTest
## Bereitschaft für die Robotaxis: wann der nächste Einsatz kommt, was er bringt, was das Trinkgeld kostet
## und was in den Spielstand gehört. Dazu die CAPTCHAs.

var board: GigBoard
var desk: TaxiDesk
var rng := RandomNumberGenerator.new()


func before_each() -> void:
	board = GigBoard.new()
	board.tipped = true
	desk = TaxiDesk.new()
	rng.seed = 5


func test_der_erste_kommt_erst_nach_dem_ersten_training() -> void:
	board.tipped = false
	assert_false(desk.due(board, 5.0, 1, 12.0))
	assert_eq(desk.next_h, -1.0, "die Uhr läuft noch nicht")
	board.tipped = true
	assert_false(desk.due(board, 10.0, 1, 12.0))
	assert_false(desk.due(board, 10.0 + TaxiDesk.FIRST - 0.1, 1, 13.0))
	assert_true(desk.due(board, 10.0 + TaxiDesk.FIRST, 1, 13.0))
	desk.on_call = false
	assert_false(desk.due(board, 20.0, 1, 13.0), "Schalter in der App")


func test_immer_nur_einer_offen_und_fuenf_am_tag() -> void:
	var now := 0.0
	var paid := 0.0
	var done := 0
	desk.due(board, now, 1, 8.0)
	for i in 400:
		now += 0.1
		if desk.due(board, now, 1, 12.0):
			var c := desk.begin(desk.pick(rng), 7)
			assert_false(desk.due(board, now + 50.0, 1, 12.0), "einer offen")
			c.stuck(Vector3.ZERO, "Main Street", now)
			c.help("Marta")
			var got := desk.solve(board, now, 1, 12.0, rng)
			paid += got.pay + got.tip
			done += 1
			desk.close()
	assert_eq(done, 5)
	assert_eq(paid, 1000.0, "höchstens 1.000 € am Tag")
	assert_eq(paid, float(board.find(GigBoard.TAXI).most_per_day()))
	assert_almost_eq(float(board.today(GigBoard.TAXI, 1, 12.0).earned), paid, 0.01)
	assert_true(desk.due(board, now + 24.0, 2, 12.0), "morgen wieder")


func test_ursachen_wechseln_sich_ab() -> void:
	var seen := []
	for i in 9:
		var cause := desk.pick(rng)
		if i > 0:
			assert_ne(cause, seen[-1], "nie zweimal dasselbe hintereinander")
		seen.append(cause)
		desk.begin(cause, 1)
		desk.solve(board, 0.0, i, 12.0, rng)
	assert_eq(seen[0], TaxiCall.Cause.CONE, "zum Kennenlernen der Pylon")
	for cause: int in TaxiCall.Cause.values():
		assert_gte(seen.count(cause), 2, "alle kommen dran")


func test_trinkgeld_schwindet_mit_der_zeit_und_mit_fehlern() -> void:
	var c := TaxiCall.new(TaxiCall.Cause.RING)
	c.stuck(Vector3.ZERO, "", 10.0)
	assert_eq(c.tip(50.0, 10.0 + TaxiCall.FULL_H), 50.0, "gut zwei Minuten Zeit")
	assert_between(c.tip(50.0, 13.7), 20.0, 35.0)
	assert_eq(c.tip(50.0, 10.0 + TaxiCall.NONE_H), 0.0)
	c.knocked = 1
	assert_eq(c.tip(50.0, 10.0), 40.0)
	c.bumps = 1
	assert_eq(c.tip(50.0, 10.0), 25.0)
	c.knocked = 6
	assert_eq(c.tip(50.0, 10.0), 0.0, "umfahren geht, bringt aber nur den festen Lohn")
	assert_false(c.expired(10.0 + TaxiCall.GIVES_UP_H))
	assert_true(c.expired(10.1 + TaxiCall.GIVES_UP_H))


func test_alle_helfer_teilen_sich_den_lohn() -> void:
	var c := desk.begin(TaxiCall.Cause.RING, 3)
	c.stuck(Vector3.ZERO, "", 0.0)
	for who: String in ["Marta", "Ben", "Marta"]:
		c.help(who)
	var got := desk.solve(board, 0.5, 1, 12.0, rng)
	assert_eq(got.each, 100.0)
	assert_eq(board.earners(), [["Marta", 100.0], ["Ben", 100.0]])
	assert_eq(board.tours_left(GigBoard.TAXI, 1, 12.0), 4)
	assert_eq(c.stage, TaxiCall.Stage.FREE)


func test_verpasst_zaehlt_nicht() -> void:
	desk.begin(TaxiCall.Cause.CONE, 3).stuck(Vector3.ZERO, "", 0.0)
	desk.drop(8.0, rng)
	assert_null(desk.call)
	assert_eq(board.tours_left(GigBoard.TAXI, 1, 12.0), 5)
	assert_between(desk.next_h, 8.0 + TaxiDesk.PAUSE.x, 8.0 + TaxiDesk.PAUSE.y)
	desk.begin(TaxiCall.Cause.RING, 4)
	desk.drop(20.0, rng, true)
	assert_almost_eq(desk.next_h, 20.0 + TaxiDesk.AGAIN, 0.001, "gar nicht angekommen: gleich noch einmal")


func test_spielstand() -> void:
	var c := desk.begin(TaxiCall.Cause.RING, 9)
	c.stuck(Vector3(1, 2, 3), "Birch Road", 4.0)
	c.help("Ben")
	c.knocked = 2
	c.left = 3
	desk.on_call = false
	desk.helped = 6
	var other := TaxiDesk.new()
	other.load_dict(bytes_to_var(var_to_bytes(desk.to_dict())))
	assert_eq(other.to_dict(), desk.to_dict())
	assert_eq(other.call.road, "Birch Road")
	other.load_dict({})
	assert_true(other.on_call and other.call == null and other.helped == 0, "alter Spielstand")


func test_hut_nach_fuenf_einsaetzen() -> void:
	var sim := GameSim.new()
	assert_false(sim.milestone_flags()[&"taxi_hero"])
	sim.taxis.helped = TaxiDesk.HERO
	assert_true(sim.milestone_flags()[&"taxi_hero"])


func test_ring_steht_ums_auto_und_im_weg() -> void:
	var car: CarData = load("res://data/cars/robotaxi.tres")
	var ring := TaxiCall.ring(car.width, car.span)
	assert_eq(ring.size(), TaxiCall.CONES)
	for i in ring.size():
		var p := ring[i]
		assert_true(TaxiCall.blocks(p, car.width, car.span), "steht im Weg")
		assert_true(absf(p.x) > car.width * 0.5 + 0.25 or p.z < car.span.x - 0.25 or p.z > car.span.y + 0.25, "nicht im Auto: %s" % p)
		assert_gt(p.distance_to(ring[(i + 1) % ring.size()]), 1.0, "Platz dazwischen")
	assert_false(TaxiCall.blocks(Vector3(3.0, 0, 0), car.width, car.span))
	assert_false(TaxiCall.blocks(Vector3(0, 0, -4.0), car.width, car.span))


# --- CAPTCHA --------------------------------------------------------------------------------------

func _answer(r: CaptchaRound) -> void:
	for i in CaptchaRound.GRID:
		if r.is_right(i) != r.picked.has(i):
			r.toggle(i, 1)


func test_jede_aufgabe_fuellt_neun_kacheln() -> void:
	for id in CaptchaRound.IDS:
		var data: CaptchaData = load(CaptchaRound.DIR % id)
		assert_eq(data.id, id)
		assert_true(data.task != "" and data.yes != "" and data.no != "", id)
		for tile: String in Array(data.right) + Array(data.wrong) + ([data.if_profit] if data.if_profit != "" else []):
			var part := tile.split("|")
			assert_eq(part.size(), 2, tile)
			assert_true(ResourceLoader.exists("res://assets/ui/icons/%s.svg" % part[0]), "Icon %s" % part[0])
			assert_lte(part[1].length(), 30, "passt unter die Kachel: %s" % part[1])
		for profit: bool in [false, true]:
			for n in 20:
				var r := CaptchaRound.new()
				r.deal(rng, profit, id)
				assert_eq(r.tiles.size(), CaptchaRound.GRID)
				var texts := {}
				var hits := 0
				for i in r.tiles.size():
					texts[r.tiles[i][1]] = true
					hits += int(r.is_right(i))
				assert_eq(texts.size(), CaptchaRound.GRID, "%s: keine Kachel doppelt" % id)
				if data.right.is_empty():
					assert_eq(hits, 0, "hier ist nichts richtig")
				else:
					assert_between(hits, 1, 5, id)


func test_zwei_richtige_genuegen_und_fehler_kosten_nur_zeit() -> void:
	var r := CaptchaRound.new()
	r.deal(rng, false)
	_answer(r)
	r.toggle(0, 2)
	assert_false(r.submit(false), "eine Kachel zu viel oder zu wenig")
	assert_ne(r.note, "")
	assert_true(r.picked.is_empty(), "neue Aufgabe")
	assert_eq(r.solved, 0)
	for i in CaptchaRound.NEED:
		assert_false(r.is_done())
		_answer(r)
		assert_true(r.submit(false))
	assert_true(r.is_done())


func test_die_eigene_firma_zaehlt_nur_mit_gewinn() -> void:
	for profit: bool in [false, true]:
		var seen := 0
		for n in 12:
			var r := CaptchaRound.new()
			r.deal(rng, profit, &"startup")
			for i in r.tiles.size():
				if r.tiles[i][1] == "You":
					seen += 1
					assert_eq(r.is_right(i), profit)
		assert_eq(seen, 12, "die eigene Garage liegt immer aus")


func test_gaeste_bekommen_die_loesung_nicht() -> void:
	var r := CaptchaRound.new()
	r.deal(rng, false, &"cone")
	r.toggle(4, 77)
	var guest := CaptchaRound.new()
	guest.show(bytes_to_var(var_to_bytes(r.view())))
	assert_eq(guest.tiles, r.tiles)
	assert_eq(guest.picked, {4: 77})
	assert_eq(guest.task, "a traffic cone")
	for i in CaptchaRound.GRID:
		assert_false(guest.is_right(i))
	assert_false(str(r.view()).contains("right"))
