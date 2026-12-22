extends GutTest
## Meldungen zum Stromverkauf: Schlagzeilen, Post vom Bürgermeister, Feier.


func _feed(event: Dictionary) -> Array:
	var f := PhoneFeed.new()
	var e := {"t": 5.0, "company": "Garage AI"}
	e.merge(event, true)
	return [f, f.push_events([e])]


func test_each_new_stage_brings_a_headline_and_two_letters() -> void:
	for s in range(1, PowerMarket.ALL_OF_IT):
		var r := _feed({"type": &"town_stage", "stage": s, "up": true, "first": true, "share": 0.3})
		var f: PhoneFeed = r[0]
		assert_eq(r[1].size(), 1)
		assert_string_contains(r[1][0].title, PhoneFeed.LOCAL_PAPER)
		assert_string_contains(r[1][0].body, "Garage AI")
		assert_true(f.threads.has(TownNews.MAYOR) and f.threads.has(PhoneFeed.NEIGHBOR))
	var again := _feed({"type": &"town_stage", "stage": 2, "up": true, "first": false, "share": 0.3})
	assert_eq((again[0] as PhoneFeed).threads.size(), 0, "die Vorstellung kommt nur einmal")


func test_losing_a_stage_is_quiet_news() -> void:
	for s in PowerMarket.ALL_OF_IT:
		var n: Dictionary = _feed({"type": &"town_stage", "stage": s, "up": false, "share": 0.1})[1][0]
		assert_false(n.buzz)
		assert_false(n.title.contains("%s"))
		assert_false(n.body.contains("%s"))


func test_the_mayor_asks_and_reacts() -> void:
	var m := PowerMarket.new(PowerMarketData.config())
	for id: StringName in m.pleas:
		var f := PhoneFeed.new()
		var n := f.push_events([m.ask(id, 1.0)])
		assert_eq(n[0].thread, TownNews.MAYOR)
		f.push_events([m.answer(true, 2.0).event])
		var msgs: Array = f.threads[TownNews.MAYOR].messages
		assert_eq(msgs.size(), 3, "Bitte, Antwort, Reaktion")
		assert_true(msgs[1].mine)


func test_every_event_has_a_text() -> void:
	for e: Dictionary in [{"type": &"town_first_power", "kw": 120.0}, {"type": &"town_powered"}, {"type": &"town_switch"},
			{"type": &"town_contract", "kw": 200.0, "price": 0.17}, {"type": &"town_contract_end"}, {"type": &"town_short", "gap_kw": 20.0},
			{"type": &"town_penalty", "penalty": 500.0, "served": 0.7, "strikes": 1, "max": 3}, {"type": &"town_contract_lost", "hours": 48.0},
			{"type": &"town_line_ordered", "kw": 800.0, "hours": 12.0}, {"type": &"town_line_ready", "kw": 800.0},
			{"type": &"town_answer", "answer": PowerMarket.SILENT, "text": "Hm"}]:
		var n: Array = _feed(e)[1]
		assert_eq(n.size(), 1, str(e.type))
		assert_false(String(n[0].title + n[0].body).replace("70%", "").contains("%"), str(n[0]))


func test_the_big_moments_are_celebrated() -> void:
	assert_eq(Milestones.of({"type": &"town_powered"}).tier, Milestones.Tier.HUGE)
	assert_eq(Milestones.of({"type": &"town_switch"}).tier, Milestones.Tier.HUGE)
	assert_eq(Milestones.headline({"type": &"town_powered", "company": "Garage AI"}), "Garage AI")
	assert_eq(Milestones.of({"type": &"town_stage", "stage": 1, "first": true}).tier, Milestones.Tier.BIG)
	assert_true(Milestones.of({"type": &"town_stage", "stage": 1, "first": false}).is_empty())
	assert_true(Milestones.of({"type": &"town_stage", "stage": 4, "first": true}).is_empty(), "das feiert town_powered")
	assert_true(Milestones.of({"type": &"town_contract_lost"}).bad)
