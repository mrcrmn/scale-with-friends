extends GutTest
## Gespräche ohne Nodes: Welcher Satz passt, wie blättert man, was wird aus einem Gefallen?

const State := FavorBook.State


func _line(kind: DialogLine.Kind, text: String, more := {}) -> DialogLine:
	var l := DialogLine.new()
	l.kind = kind
	l.text = text
	for k: String in more:
		l.set(k, more[k])
	return l


func _dialog(lines: Array[DialogLine]) -> DialogData:
	var d := DialogData.new()
	d.id = &"boat"
	d.names = PackedStringArray(["Norbert"])
	d.lines = lines
	return d


func _favor(goal := FavorData.Goal.BRING) -> FavorData:
	var f := FavorData.new()
	f.id = &"test"
	f.giver = &"boat"
	f.goal = goal
	f.item = &"beer"
	f.target = &"band"
	f.ask = PackedStringArray(["Hello.", "Please?"])
	f.yes = "Yes"
	f.no = "No"
	f.accepted = "Great."
	f.refused = "Pity."
	f.waiting = "Well?"
	f.hand_over = "Here"
	f.message = PackedStringArray(["We heard."])
	f.thanks = PackedStringArray(["Thanks!", "Take this."])
	f.after = "Remember the beer?"
	return f


func _texts(c: Conversation) -> Array:
	return c.beats.map(func(b: Dictionary) -> String: return b.text)


func test_genauere_saetze_gehen_vor() -> void:
	var lines: Array[DialogLine] = [_line(DialogLine.Kind.CHAT, "immer"), _line(DialogLine.Kind.CHAT, "abends", {"from": 18.0, "to": 2.0}),
		_line(DialogLine.Kind.CHAT, "sauer", {"stage": 2}), _line(DialogLine.Kind.CHAT, "nur Edna", {"who": 1})]
	var pick := func(ctx: Dictionary, visit := 0) -> String: return Conversation.pick(lines, DialogLine.Kind.CHAT, ctx, visit)
	assert_eq(pick.call({"hours": 12.0}), "immer")
	assert_eq(pick.call({"hours": 23.0}), "abends")
	assert_eq(pick.call({"hours": 1.0}), "abends", "auch über Mitternacht")
	assert_eq(pick.call({"hours": 23.0, "stage": 2}), "sauer", "Ärger geht der Uhrzeit vor")
	assert_eq(pick.call({"hours": 12.0, "who": 1}), "nur Edna")
	assert_eq(Conversation.pick(lines, DialogLine.Kind.HELLO, {}, 0), "", "ohne passenden Satz nichts")


func test_saetze_wechseln_mit_jedem_besuch() -> void:
	var lines: Array[DialogLine] = [_line(DialogLine.Kind.CHAT, "a"), _line(DialogLine.Kind.CHAT, "b"), _line(DialogLine.Kind.CHAT, "c")]
	var heard := {}
	for visit in 6:
		heard[Conversation.pick(lines, DialogLine.Kind.CHAT, {}, visit)] = true
	assert_eq(heard.size(), 3)


func test_hinweis_nur_wenn_die_bedingung_gilt() -> void:
	var d := _dialog([_line(DialogLine.Kind.HELLO, "Ahoy"), _line(DialogLine.Kind.CHAT, "Boat."), _line(DialogLine.Kind.HINT, "Look there!", {"need": &"fund"})])
	var book := FavorBook.new([_favor()])
	book.accept(&"test")
	var other := {"who": 1}
	assert_eq(_texts(Conversation.new(d, other, book)), ["Ahoy", "Boat."], "ohne Auskunft gilt sie nicht")
	other.holds = func(what: StringName) -> bool: return what == &"fund"
	assert_eq(_texts(Conversation.new(d, other, book)), ["Ahoy", "Boat.", "Look there!"])


func test_bitte_annehmen_und_blaettern() -> void:
	var c := Conversation.new(_dialog([]), {}, FavorBook.new([_favor()]))
	assert_eq(c.beat().text, "Hello.")
	assert_true(c.next())
	assert_eq(c.beat().text, "Please?")
	assert_false(c.next(), "E beantwortet keine Frage")
	assert_eq(c.choose(5), {})
	assert_eq(c.choose(0).act, Conversation.ACCEPT)
	assert_eq(c.choose(1).act, Conversation.DECLINE)
	c.answer(["Great."])
	assert_eq(c.beat().text, "Great.")
	assert_false(c.next())
	assert_true(c.over())


func test_uebergabe_nur_mit_der_sache_in_der_tasche() -> void:
	var book := FavorBook.new([_favor()])
	book.accept(&"test")
	var c := Conversation.new(_dialog([]), {}, book)
	assert_eq(c.beat().text, "Well?")
	assert_eq(c.beat().choices, [])
	c = Conversation.new(_dialog([]), {"has": func(f: FavorData) -> bool: return f.item == &"beer"}, book)
	assert_eq(c.choose(0).act, Conversation.GIVE)
	assert_eq(c.choose(1).act, Conversation.BYE)


func test_ausrichten_und_zurueck() -> void:
	var book := FavorBook.new([_favor(FavorData.Goal.TELL)])
	var band := _dialog([_line(DialogLine.Kind.HELLO, "WHAT?")])
	band.id = &"band"
	assert_eq(_texts(Conversation.new(band, {}, book)), ["WHAT?"], "noch nichts auszurichten")
	book.accept(&"test")
	var c := Conversation.new(band, {}, book)
	assert_eq(c.beat().text, "We heard.")
	assert_eq(c.beat().act, Conversation.TOLD)
	book.ready(&"test")
	c = Conversation.new(_dialog([]), {}, book)
	assert_eq(_texts(c), ["Thanks!", "Take this."])
	assert_eq(c.beat().act, Conversation.REWARD)
	assert_eq(_texts(Conversation.new(band, {}, book)), ["WHAT?"], "nur einmal")


func test_nach_dem_dank_nur_noch_plaudern() -> void:
	var book := FavorBook.new([_favor()])
	book.accept(&"test")
	book.finish(&"test")
	var d := _dialog([_line(DialogLine.Kind.HELLO, "Ahoy"), _line(DialogLine.Kind.CHAT, "Boat.")])
	assert_eq(_texts(Conversation.new(d, {}, book)), ["Remember the beer?", "Boat."])
	assert_eq(_texts(Conversation.new(d, {"visit": 1}, book)), ["Ahoy", "Boat."])


func test_nur_ein_haushalt_bittet() -> void:
	var d := _dialog([_line(DialogLine.Kind.HELLO, "Ahoy")])
	assert_eq(_texts(Conversation.new(d, {"asks": false}, FavorBook.new([_favor()]))), ["Ahoy"])


func test_waren_als_antworten() -> void:
	var c := Conversation.new(DialogData.of(&"cafe_serve"), {"hours": 12.0}, FavorBook.new())
	while c.next():
		pass
	var choices: Array = c.beat().choices
	assert_eq(choices.size(), 3)
	assert_eq(choices[0].id, &"cake")
	assert_eq(choices[0].act, Conversation.BUY)
	assert_eq(choices[2].act, Conversation.BYE)


# --- Buch der Gefallen ------------------------------------------------------------------------------

func test_gefallen_gehen_nur_der_reihe_nach_und_einmal() -> void:
	var book := FavorBook.new([_favor(FavorData.Goal.FIND)])
	assert_false(book.finish(&"test"))
	assert_false(book.ready(&"test"))
	assert_true(book.accept(&"test", "Mo", 2))
	assert_false(book.accept(&"test", "Lu", 2))
	assert_eq(book.open_list().size(), 1)
	assert_false(book.finish(&"test"), "erst finden")
	assert_true(book.ready(&"test", "Lu", 3))
	assert_eq(book.helper(&"test"), "Lu")
	assert_true(book.finish(&"test"))
	assert_false(book.finish(&"test"), "Dank gibt es einmal")
	assert_eq(book.open_list(), [])
	assert_false(book.accept(&"gibt_es_nicht"))


func test_buch_uebersteht_speichern_als_json() -> void:
	var book := FavorBook.new()
	book.accept(book.favors[0].id, "Mo", 4)
	book.accept(book.favors[1].id, "Mo", 4)
	book.ready(book.favors[1].id, "Mo", 4)
	var saved: Variant = JSON.parse_string(JSON.stringify(book.to_dict()))
	saved["alt"] = {"state": 1}
	var other := FavorBook.new()
	other.load_dict(saved)
	assert_eq(other.state(book.favors[0].id), State.OPEN)
	assert_eq(other.state(book.favors[1].id), State.READY)
	assert_eq(other.helper(book.favors[0].id), "Mo")
	assert_eq(other.open_list().size(), 2, "Unbekanntes fällt weg")
	other.load_dict(null)
	assert_eq(other.open_list(), [])


# --- Uhr im Gespräch ----------------------------------------------------------------------------------

func test_angesprochene_bleiben_stehen_und_holen_dann_auf() -> void:
	var c := TalkClock.new()
	var now := 10.0
	c.step(now)
	c.hold("a", now)
	for i in 300:
		now += 0.001
		c.step(now)
	assert_almost_eq(c.at("a", now), 10.0, 0.0001)
	assert_eq(c.at("b", now), now, "andere leben weiter")
	assert_true(c.busy("a"))
	c.release("a")
	assert_false(c.busy("a"))
	var last := c.at("a", now)
	var most := 0.0
	for i in 200:
		now += 0.001
		c.step(now)
		most = maxf(most, c.at("a", now) - last)
		last = c.at("a", now)
	assert_almost_eq(last, now, 0.0001, "wieder auf der Spieluhr")
	assert_lt(most, 0.001 * TalkClock.HURRY + 0.0001, "ohne Sprung")


func test_uhr_springt_mit_beim_schlafen_und_ueber_mitternacht() -> void:
	var c := TalkClock.new()
	c.step(23.99)
	c.hold("a", 23.99)
	c.step(0.02)
	assert_almost_eq(c.at("a", 0.02), 23.99, 0.0001)
	c.release("a")
	c.step(0.05)
	assert_lt(absf(TalkClock.gap(c.at("a", 0.05), 0.05)), 0.03)
	c.hold("b", 0.05)
	c.release("b")
	c.step(8.0)
	assert_eq(c.at("b", 8.0), 8.0)


## Gast und Spätkommer halten zu einer anderen Zeit an als der Host und zeigen am Ende dasselbe.
func test_host_und_gast_sind_sich_wieder_einig() -> void:
	var host := TalkClock.new()
	var guest := TalkClock.new()
	var now := 9.0
	host.step(now)
	guest.step(now + 0.02)
	host.hold("a", now)
	guest.hold("a", now)
	for i in 500:
		now += 0.0005
		host.step(now)
		guest.step(now + 0.02)
	assert_almost_eq(guest.at("a", now), host.at("a", now), 0.0001)
	host.release("a")
	guest.release("a")
	for i in 400:
		now += 0.0005
		host.step(now)
		guest.step(now)
	assert_almost_eq(guest.at("a", now), now, 0.0001)
	assert_almost_eq(host.at("a", now), now, 0.0001)


func test_geruecht_haengt_sich_hinten_an() -> void:
	var d := _dialog([_line(DialogLine.Kind.HELLO, "Ahoy"), _line(DialogLine.Kind.CHAT, "Boat.")])
	var c := Conversation.new(d, {"who": 1, "rumor": {"text": "A red X %s.", "args": ["by the lake"]}}, FavorBook.new([_favor()]))
	assert_eq(_texts(c), ["Ahoy", "Boat.", "A red X %s."])
	assert_eq(TalkSync.line_of(c.beats[2]), "A red X by the lake.")
	assert_eq(_texts(Conversation.new(d, {"who": 1, "rumor": {}}, FavorBook.new([_favor()]))), ["Ahoy", "Boat."], "alles gefunden: kein Gerücht")
