extends GutTest
## Vorhersage im Telefon: Zeichen, Texte und Temperaturen passen zum Wetter der Simulation.


func _sim(hold: StringName) -> GameSim:
	var s := GameSim.new(SimConfig.from_site(SimConfig.load_site(), 4))
	s.weather.set_hold(hold, s.clock.total_hours())
	return s


func test_gewitter_steht_in_kurzfassung_und_tagen() -> void:
	var s := _sim(&"thunder")   # zugezogen wird ab etwa 15 Uhr
	s.step(6.6)
	var d := ForecastView.build(s)
	assert_eq(d.days.size(), ForecastView.DAYS)
	for day: Dictionary in d.days:
		assert_eq(day.name, "Thunderstorm")
		assert_eq(day.icon, "weather-storm")
		assert_ne(day.quip, "")
	assert_eq(d.days[0].title, "Today")
	assert_eq(d.days[2].title, "Day 3")
	assert_eq(d.steps.size(), ForecastView.STEPS)


func test_naechster_wechsel_mit_uhrzeit() -> void:
	var s := _sim(&"rainy")
	var now := ForecastView.now(s)
	assert_string_contains(now.next_text, "from")
	assert_string_ends_with(now.temp_text, "°C")
	assert_eq(ForecastView.now(_sim(&"rain")).next_text, "No change in sight")


func test_strassenzustand() -> void:
	assert_eq(ForecastView.build(_sim(&"clear")).ground_text, "Roads are dry.")
	assert_string_contains(ForecastView.build(_sim(&"rain")).ground_text, "wet")


func test_ohne_simulation() -> void:
	assert_eq(ForecastView.now(null).temp_text, "")
