extends GutTest
## Pitch & Guess: Begriffe, ähnliche falsche Antworten, Punkte, Wechsel, Ein- und Aussteigen und was
## jeder Spieler wissen darf.

const S := PitchRound.Stage


func _round(peers: Array, seed_value := 5) -> PitchRound:
	var r := PitchRound.new(null, seed_value)
	for p: int in peers:
		assert_true(r.join(p))
	return r


## Partie starten und bis zum Malen vorspulen.
func _drawing(peers: Array, seed_value := 5) -> PitchRound:
	var r := _round(peers, seed_value)
	assert_true(r.start())
	r.step(PitchRound.READY_S)
	assert_eq(r.stage, S.DRAW)
	return r


func _right(r: PitchRound) -> int:
	return r.options.find(r.word)


func _wrong(r: PitchRound, nth := 0) -> int:
	for i in r.options.size():
		if r.options[i] != r.word:
			if nth == 0:
				return i
			nth -= 1
	return -1


# --- Begriffe -----------------------------------------------------------------------------------

func test_word_list_is_big_and_clean() -> void:
	var deck := PitchDeck.standard()
	var seen := {}
	for w in deck.words():
		assert_false(seen.has(w.to_lower()), "%s steht doppelt" % w)
		seen[w.to_lower()] = true
		assert_eq(w, w.strip_edges(), w)
		assert_lt(w.length(), 21, "%s passt nicht auf die Karte" % w)
	assert_gt(seen.size(), 80)
	for t in deck.topics:
		assert_gt(deck.topics[t].size(), 7, "Thema %s ist zu dünn" % t)


func test_no_word_comes_twice_until_all_were_used() -> void:
	var deck := PitchDeck.standard()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var used := {}
	var seen := {}
	var n := deck.words().size()
	for i in n:
		seen[deck.draw_word(rng, used)] = true
	assert_eq(seen.size(), n)
	assert_true(deck.words().has(deck.draw_word(rng, used)), "danach geht es von vorn los")
	assert_eq(used.size(), 1)


func test_bot_only_gets_words_it_can_draw() -> void:
	var deck := PitchDeck.standard()
	var rng := RandomNumberGenerator.new()
	var used := {}
	for i in 7:
		assert_true(deck.draw_word(rng, used, PackedStringArray(["Robot", "Pie chart", "Cloud"])) in ["Robot", "Pie chart", "Cloud"])


func test_wrong_answers_are_similar_and_give_nothing_away() -> void:
	var deck := PitchDeck.standard()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var places := {}
	for i in 300:
		var used := {}
		var word := deck.draw_word(rng, used)
		var six := deck.options_for(rng, word, used)
		assert_eq(six.size(), PitchDeck.OPTIONS)
		var topics := {}
		var once := {}
		for w in six:
			once[w] = true
			topics[deck.topic_of(w)] = int(topics.get(deck.topic_of(w), 0)) + 1
		assert_eq(once.size(), 6, "keine Antwort doppelt")
		assert_true(six.has(word))
		assert_eq(topics.values(), [3, 3], "zwei Themen zu je drei: keiner fällt auf")
		places[six.find(word)] = true
	assert_eq(places.size(), 6, "die richtige Antwort steht mal hier, mal da")


func test_old_answers_do_not_come_back_as_decoys() -> void:
	var deck := PitchDeck.standard()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var used := {}
	var repeats := 0
	for i in 40:
		var word := deck.draw_word(rng, used)
		for w in deck.options_for(rng, word, used):
			if w != word and used.has(w):
				repeats += 1
				# Nur erlaubt, wenn das Thema nicht mehr genug frische Begriffe hat
				assert_lt(PitchDeck._without(deck.topics[deck.topic_of(w)], used).size(), 3, w)
	assert_lt(repeats, 12, "nach einem Drittel der Liste noch selten")


# --- Punkte -------------------------------------------------------------------------------------

func test_fast_answers_are_worth_more() -> void:
	assert_eq(PitchRound.points(1.0), 100)
	assert_eq(PitchRound.points(0.0), 40)
	assert_eq(PitchRound.points(0.5), 70)
	assert_eq(PitchRound.points(1.0, 1), 50, "zweiter Versuch zählt halb")
	var last := 101
	for i in 11:
		var p := PitchRound.points(1.0 - i / 10.0)
		assert_lt(p, last + 1)
		last = p


func test_drawer_earns_the_average_of_the_guessers() -> void:
	var r := _drawing([1, 2, 3])
	assert_eq(r.guess(2, r.turn_no, _right(r)), PitchRound.Answer.RIGHT)
	assert_eq(r.stage, S.DRAW, "einer rät noch")
	assert_eq(r.game.score(2), 0, "Punkte gibt es erst bei der Auflösung")
	r.step(PitchRound.DRAW_S * 0.5)
	r.guess(3, r.turn_no, _right(r))
	assert_eq(r.stage, S.REVEAL, "alle fertig: gleich auflösen")
	assert_eq([r.game.score(2), r.game.score(3), r.game.score(1)], [100, 70, 85])


func test_nobody_gets_it() -> void:
	var r := _drawing([1, 2])
	r.step(PitchRound.DRAW_S + 1.0)
	assert_eq(r.stage, S.REVEAL)
	assert_eq(r.view(2).word, r.word)
	assert_eq([r.game.score(1), r.game.score(2)], [0, 0])


func test_two_tries_then_out() -> void:
	var r := _drawing([1, 2, 3])
	assert_eq(r.guess(2, r.turn_no, _wrong(r)), PitchRound.Answer.WRONG)
	assert_eq(r.guess(2, r.turn_no, _wrong(r)), PitchRound.Answer.IGNORED, "zweimal dasselbe kostet nichts")
	assert_eq(r.guess(2, r.turn_no, _wrong(r, 1)), PitchRound.Answer.OUT)
	assert_eq(r.guess(2, r.turn_no, _right(r)), PitchRound.Answer.IGNORED)
	r.guess(3, r.turn_no, _wrong(r))
	r.guess(3, r.turn_no, _right(r))
	assert_eq(r.stage, S.REVEAL)
	assert_eq(r.game.score(3), 50)
	assert_eq(r.game.score(1), 25)


func test_who_may_not_guess() -> void:
	var r := _drawing([1, 2, 3])
	var ignored := PitchRound.Answer.IGNORED
	assert_eq(r.guess(1, r.turn_no, _right(r)), ignored, "der Zeichner")
	assert_eq(r.guess(9, r.turn_no, _right(r)), ignored, "ein Fremder")
	assert_eq(r.guess(2, r.turn_no - 1, _right(r)), ignored, "Antwort auf den vorigen Zug")
	assert_eq(r.guess(2, r.turn_no, -1), ignored)
	assert_eq(r.guess(2, r.turn_no, 6), ignored)
	r.step(PitchRound.DRAW_S)
	assert_eq(r.guess(2, r.turn_no, _right(r)), ignored, "die Zeit ist um")


# --- Ablauf -------------------------------------------------------------------------------------

func test_everyone_draws_equally_often() -> void:
	for n: int in [2, 3, 4]:
		var r := _round(range(1, n + 1))
		r.start()
		var drew := {}
		var words := {}
		var guard := 0
		while r.live() and guard < 50:
			guard += 1
			assert_eq(r.stage, S.READY)
			drew[r.drawer] = int(drew.get(r.drawer, 0)) + 1
			words[r.word] = true
			r.step(PitchRound.READY_S)
			assert_true(r.can_draw(r.drawer))
			r.step(PitchRound.DRAW_S)
			assert_false(r.can_draw(r.drawer))
			r.step(PitchRound.REVEAL_S)
		assert_eq(r.stage, S.OVER)
		assert_eq(drew.size(), n)
		for p: int in drew:
			assert_eq(drew[p], 3 if n == 2 else 2)
		assert_eq(words.size(), guard, "kein Begriff zweimal")


func test_winner_and_rematch() -> void:
	var r := _round([1, 2, 3])
	r.start()
	while r.live():
		if r.may_guess(2):
			r.guess(2, r.turn_no, _right(r))
		r.step(1.0)
	assert_eq(r.view(1).winners, [2] as Array[int])
	var before := r.used.size()
	assert_true(r.start(), "Revanche")
	assert_eq(r.drawer, 2, "jetzt fängt der andere an")
	assert_eq(r.game.score(2), 0)
	assert_eq(r.used.size(), before + 1, "alte Begriffe bleiben verbraucht")


func test_two_players_win_or_lose_together() -> void:
	var r := _round([1, 2])
	r.start()
	while r.live():
		if r.may_guess(2):
			r.guess(2, r.turn_no, _right(r))
		r.step(1.0)
	var v := r.view(1)
	assert_eq(v.scores[1], v.scores[2], "schlecht malen lohnt sich nie")
	assert_eq(v.winners, [1, 2] as Array[int])
	assert_eq(v.turns, 6)


func test_verdict_of_the_investors() -> void:
	assert_eq(PitchRound.verdict(600, 6), 3)
	assert_eq(PitchRound.verdict(360, 6), 2)
	assert_eq(PitchRound.verdict(200, 6), 1)
	assert_eq(PitchRound.verdict(0, 6), 0)
	assert_eq(PitchRound.verdict(0, 0), 0)


func test_table_closes_after_a_while() -> void:
	var r := _round([1, 2])
	r.start()
	r.leave(2)
	assert_eq(r.stage, S.OVER)
	assert_eq(r.view(1).winners, [1] as Array[int])
	r.step(PitchRound.OVER_S)
	assert_eq(r.stage, S.LOBBY)
	assert_true(r.empty())


func test_needs_two_players() -> void:
	var r := _round([1])
	assert_false(r.start())
	r.join(2)
	assert_true(r.start())
	assert_false(r.start(), "läuft schon")


# --- Ein- und Aussteigen ------------------------------------------------------------------------

func test_drawer_leaves_while_drawing() -> void:
	var r := _drawing([1, 2, 3])
	r.guess(3, r.turn_no, _right(r))
	r.leave(1)
	assert_eq(r.stage, S.REVEAL, "erst auflösen")
	assert_eq(r.game.score(3), 100, "wer es wusste, behält seine Punkte")
	r.step(PitchRound.REVEAL_S)
	assert_eq(r.drawer, 2, "dann ist der Nächste dran, keiner wird übersprungen")


func test_drawer_leaves_before_drawing() -> void:
	var r := _round([1, 2, 3])
	r.start()
	var word := r.word
	r.leave(1)
	assert_eq(r.stage, S.READY)
	assert_eq(r.drawer, 2)
	assert_ne(r.word, word)


func test_last_drawer_leaving_ends_the_match() -> void:
	var r := _round([1, 2, 3])
	r.start()
	while not (r.game.round_no == r.rounds and r.drawer == 3 and r.stage == S.DRAW):
		r.step(1.0)
	r.leave(3)
	r.step(PitchRound.REVEAL_S)
	assert_eq(r.stage, S.OVER)


func test_guesser_leaving_does_not_block() -> void:
	var r := _drawing([1, 2, 3])
	r.guess(2, r.turn_no, _right(r))
	r.leave(3)
	assert_eq(r.stage, S.REVEAL, "auf niemanden mehr warten")


func test_joining_in_the_middle() -> void:
	var r := _drawing([1, 2, 3])
	r.guess(2, r.turn_no, _right(r))
	r.guess(3, r.turn_no, _right(r))
	r.step(PitchRound.REVEAL_S)
	r.step(PitchRound.READY_S)
	assert_eq(r.drawer, 2)
	assert_true(r.join(4))
	assert_eq(r.game.score(4), 100, "steigt mit dem kleinsten Stand ein")
	assert_false(r.join(5), "mehr als vier passen nicht")
	r.guess(1, r.turn_no, _right(r))
	r.guess(3, r.turn_no, _right(r))
	assert_eq(r.stage, S.DRAW, "der Neue darf gleich mitraten")
	r.step(PitchRound.DRAW_S)
	assert_eq(r.gains[2], 100, "wer eben erst kam, drückt den Schnitt des Zeichners nicht")
	var order: Array[int] = []
	while r.live():
		if r.stage == S.READY:
			order.append(r.drawer)
			r.step(PitchRound.READY_S)
		r.step(1.0)
	assert_eq(order.slice(0, 3), [3, 4, 1] as Array[int], "hinten in der Reihe")


# --- Geheimnis ----------------------------------------------------------------------------------

func test_only_the_drawer_knows_the_word() -> void:
	var r := _drawing([1, 2, 3])
	r.guess(3, r.turn_no, _wrong(r))
	assert_eq(r.view(1).word, r.word)
	for peer: int in [2, 3, 9]:
		assert_false(r.view(peer).has("word"), str(peer))
	assert_false(r.view(2).has("wrong"), "der Fehlversuch eines anderen verrät etwas")
	assert_true(r.view(3).has("wrong"))


## Stärker als „das Feld fehlt“: Wäre ein anderer der sechs Begriffe gesucht, sähe die Nachricht an alle
## anderen Byte für Byte gleich aus. Also steckt der gesuchte Begriff auch nicht versteckt darin.
func test_views_do_not_depend_on_the_answer() -> void:
	for stage: int in [S.READY, S.DRAW]:
		var r := _round([1, 2, 3])
		r.start()
		if stage == S.DRAW:
			r.step(PitchRound.READY_S)
			r.guess(3, r.turn_no, _wrong(r))
		for peer: int in [2, 3, 9]:
			var seen := {}
			for w in r.options:
				if r.wrong.has(peer) and r.options[r.wrong[peer][0]] == w:
					continue
				r.word = w
				seen[var_to_bytes(r.view(peer)).hex_encode()] = true
			assert_eq(seen.size(), 1, "Spieler %d, Stufe %d" % [peer, stage])


func test_ready_hides_even_the_options() -> void:
	var r := _round([1, 2])
	r.start()
	assert_false(r.view(2).has("options"))
	assert_true(r.view(1).has("word"), "der Zeichner liest schon")
