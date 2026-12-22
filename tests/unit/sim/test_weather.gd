extends GutTest
## Wetter ohne Szene: Abfolge aus Startwert und Spieluhr, weiche Übergänge, Nässe, Blitze,
## Hitzewelle, Schnittstelle für Solar und Wind, Speichern.

const DAYS := 60


func _weather(seed := 5) -> Weather:
	return Weather.new(SimConfig.weather(), seed)


func test_daten_sind_vollstaendig() -> void:
	var w := _weather()
	assert_eq(w.states.size(), SimConfig.WEATHER.size())
	assert_eq(w.days.size(), SimConfig.WEATHER_DAYS.size())
	for s: Dictionary in w.states.values():
		assert_gt((s.quips as Array).size(), 1, "%s hat Sprüche" % s.id)
		assert_between(float(s.fade_h), 0.5, 1.3, String(s.id))
		assert_true(ResourceLoader.exists("res://assets/ui/icons/%s.svg" % s.icon), "%s hat ein Zeichen" % s.id)
	for d: Dictionary in w.days:
		assert_eq((d.states as PackedStringArray).size(), (d.hours as PackedFloat32Array).size(), String(d.id))
		assert_eq(float(d.hours[0]), 0.0, "%s beginnt um 0 Uhr" % d.id)
		for i in (d.states as PackedStringArray).size():
			assert_true(w.states.has(StringName(d.states[i])), "%s kennt %s" % [d.id, d.states[i]])
			if i > 0:
				assert_gt(float(d.hours[i]) - float(d.hours[i - 1]), 1.3, "%s: Lage dauert länger als der Wechsel" % d.id)


func test_gleicher_startwert_gleiches_wetter() -> void:
	var a := _weather(77)
	var b := _weather(77)
	var c := _weather(78)
	var differs := false
	b.at(24.0 * 40)   # andere Reihenfolge der Abfragen darf nichts ändern
	for i in 24 * 30:
		var t := i * 1.0
		assert_eq(a.at(t), b.at(t), "Stunde %d" % i)
		differs = differs or a.at(t) != c.at(t)
	assert_true(differs, "anderer Startwert, anderes Wetter")


func test_uebergaenge_sind_weich() -> void:
	for seed in 6:
		var w := _weather(seed)
		w.heat = Vector2(300.0, 340.0)
		var before := w.at(0.0)
		var worst := 0.0
		for i in range(1, 24 * 20 * 20):
			var now := w.at(i / 20.0)   # alle 2,5 s
			for f in Weather.FIELDS:
				var step := absf(float(now[f]) - float(before[f])) / (6.0 if f == &"temp" else 1.0)
				worst = maxf(worst, step)
			before = now
		assert_lt(worst, 0.13, "kein Sprung (Startwert %d)" % seed)


func test_neues_spiel_beginnt_freundlich() -> void:
	for seed in 40:
		var w := _weather(seed)
		for i in int(24 * (1 + Weather.FRIENDLY_DAYS)):
			assert_eq(float(w.at(i).rain), 0.0, "kein Regen in Stunde %d (Startwert %d)" % [i, seed])
		assert_gt(float(w.at(9.5).sun), 0.9, "Sonne zum Start")


func test_genug_schoenes_wetter_und_jede_lage_kommt_vor() -> void:
	var hours := {}
	var wet := 0
	var total := 0
	for seed in 20:
		var w := _weather(seed)
		for i in 24 * DAYS:
			var m := w.at(i + 0.5)
			hours[m.id] = int(hours.get(m.id, 0)) + 1
			wet += 1 if float(m.rain) > 0.1 else 0
			total += 1
	var share := float(wet) / total
	assert_between(share, 0.03, 0.14, "Regenanteil %.3f" % share)
	assert_gt(float(hours[&"clear"] + hours[&"cloudy"]) / total, 0.6, "meist schön")
	for id in [&"clear", &"cloudy", &"windy", &"overcast", &"drizzle", &"rain", &"storm", &"fog"]:
		assert_gt(int(hours.get(id, 0)), 0, "%s kommt vor" % id)


func test_gewitter_kuendigt_sich_an_und_kommt_nie_doppelt() -> void:
	for seed in 12:
		var w := _weather(seed)
		for day in range(1, DAYS):
			var stormy := _has(w, day, &"storm")
			if not stormy:
				continue
			assert_false(_has(w, day + 1, &"storm"), "nicht zwei Tage hintereinander")
			var list := w.outlook((day - 1) * 24.0, day * 24.0)
			for i in list.size():
				if list[i].id == &"storm":
					assert_true(list[i - 1].id in [&"overcast", &"windy"], "vorher zieht es zu")
					assert_gt(float(list[i].from) - float(list[i - 1].from), 0.9, "mit Vorlauf")


func _has(w: Weather, day: int, id: StringName) -> bool:
	return w.outlook((day - 1) * 24.0, day * 24.0).any(func(s: Dictionary) -> bool: return s.id == id)


func test_vorhersage_passt_zum_wetter() -> void:
	var w := _weather(3)
	w.heat = Vector2(250.0, 290.0)
	var list := w.outlook(200.0, 500.0)
	assert_eq(float(list[0].from), 200.0)
	assert_eq(float(list[-1].to), 500.0)
	var hot := false
	for i in list.size():
		if i > 0:
			assert_almost_eq(float(list[i].from), float(list[i - 1].to), 0.0001, "lückenlos")
			assert_ne(list[i].id, list[i - 1].id, "gleiche Lagen zusammengefasst")
		if float(list[i].to) - float(list[i].from) > 2.0:
			assert_eq(w.at((float(list[i].from) + float(list[i].to)) * 0.5).id, list[i].id)
		hot = hot or list[i].id == Weather.HEAT
	assert_true(hot, "Hitzewelle steht darin")


func test_hitzewelle_ist_sonnig_und_trocken() -> void:
	for seed in 10:
		var w := _weather(seed)
		w.heat = Vector2(100.0, 150.0)
		for i in range(101, 150):
			var m := w.at(i)
			assert_almost_eq(float(m.rain), 0.0, 0.001)
			assert_almost_eq(float(m.storm), 0.0, 0.001)
			assert_gt(float(m.sun), 0.95)
		assert_eq(w.strikes(101.0, 150.0).size(), 0)


func test_hitzewelle_aus_dem_ereignis() -> void:
	var s := GameSim.new(SimConfig.from_site(SimConfig.load_site(), 4))
	s.weather.set_hold(&"", 9.0)
	s.step(2.0)
	var before := s.outside_temp()
	assert_true(s.force_event(&"heat_wave").ok)
	s.step(2.0)
	assert_gt(s.weather.heat_share(s.clock.total_hours()), 0.99)
	assert_gt(s.outside_temp(), before + 6.0)
	assert_gt(s.weather.heat.y - s.weather.heat.x, 30.0, "das Ende ist schon bekannt")
	s.events.stop(&"heat_wave")
	s.step(2.0)
	assert_lt(s.weather.heat_share(s.clock.total_hours()), 0.01, "vorzeitig vorbei")


func test_naesse_kommt_schnell_und_geht_langsam() -> void:
	var w := _weather()
	w.hold = &"rain"
	_run(w, 0.5, 12.0)
	assert_gt(w.wet, 0.95, "nach einer halben Stunde (25 s) ist die Straße nass")
	assert_between(w.puddles, 0.2, 0.6, "Pfützen füllen sich langsamer")
	_run(w, 1.0, 12.5)
	assert_gt(w.puddles, 0.8)
	w.hold = &"clear"
	_run(w, 0.4, 13.5)
	assert_between(w.wet, 0.3, 0.9, "trocknet langsam")
	_run(w, 1.4, 13.9)
	assert_eq(w.wet, 0.0, "nach anderthalb Stunden trocken")
	assert_gt(w.puddles, 0.2, "Pfützen halten sich länger")
	_run(w, 4.0, 15.3)
	assert_eq(w.puddles, 0.0)


func test_nachts_trocknet_es_langsamer() -> void:
	var day := _weather()
	var night := _weather()
	for w: Weather in [day, night]:
		w.hold = &"clear"
		w.wet = 1.0
	_run(day, 0.5, 13.0)
	_run(night, 0.5, 1.0)
	assert_lt(day.wet, night.wet)


func _run(w: Weather, hours: float, from: float) -> void:
	for i in int(hours / 0.02):
		w.step(0.02, from + i * 0.02)


func test_haftung_laesst_spuerbar_aber_mild_nach() -> void:
	assert_eq(Weather.grip(0.0), 1.0)
	assert_between(Weather.grip(1.0), 0.8, 0.9)
	assert_gt(Weather.grip(1.0, 1.0), Weather.grip(1.0), "Schotter leidet weniger")


func test_blitze_nur_im_gewitter_und_nie_dicht_hintereinander() -> void:
	var w := _weather()
	w.hold = &"rain"
	assert_eq(w.strikes(0.0, 100.0).size(), 0)
	w.hold = &"storm"
	var all := w.strikes(0.0, 24.0)
	assert_gt(all.size(), 50)
	var pieces: Array = []
	for i in 240:
		pieces.append_array(w.strikes(i * 0.1, (i + 1) * 0.1))
	assert_eq(pieces, all, "in Häppchen gefragt kommen dieselben Blitze")
	for i in range(1, all.size()):
		assert_gt((float(all[i].t) - float(all[i - 1].t)) * 50.0, 5.0, "mindestens 5 s Abstand")
	for s: Dictionary in all:
		assert_between((s.at as Vector2).length(), Weather.STRIKE_RING.x, Weather.STRIKE_RING.y)


func test_festhalten_und_vorfuehren() -> void:
	var w := _weather()
	assert_true(w.knows(&"storm"))
	assert_true(w.knows(&"thunder"), "auch ein Tagesablauf")
	assert_true(w.knows(&"cycle"))
	assert_false(w.knows(&"sharknado"))
	w.set_hold(&"rain", 12.0)
	assert_eq(w.at(12.0).id, &"rain")
	assert_eq(w.at(900.0).id, &"rain")
	assert_eq(w.wet, 1.0, "gleich nass")
	w.set_hold(&"thunder", 0.0)
	for day in range(1, 5):
		assert_true(_has(w, day, &"storm"))
	w.set_hold(&"cycle", 0.0)
	var seen := {}
	for i in 100:
		seen[w.at(i * 0.1).id] = true
	assert_eq(seen.size(), w.states.size(), "alle Lagen nacheinander")
	w.release(12.0)
	assert_eq(w.hold, &"")


func test_schnittstelle_fuer_solar_und_wind() -> void:
	var s := GameSim.new(SimConfig.from_site(SimConfig.load_site(), 4))
	s.weather.set_hold(&"clear", 0.0)
	assert_eq(s.sun_share(2.0), 0.0, "nachts keine Sonne")
	assert_gt(s.sun_share(13.5), 0.95)
	s.weather.set_hold(&"rain", 0.0)
	assert_lt(s.sun_share(13.5), 0.25)
	s.weather.set_hold(&"windy", 0.0)
	assert_gt(s.wind_share(13.5), 0.7)
	s.weather.set_hold(&"fog", 0.0)
	assert_lt(s.wind_share(13.5), 0.1)
	assert_gt(s.outside_temp(17.0), s.outside_temp(5.0) + 8.0)
	assert_almost_eq(s.outside_temp(), s.outside_temp(s.clock.total_hours()), 0.0001)


func test_temperatur_im_mittel_neutral() -> void:
	var sum := 0.0
	var n := 0
	for seed in 20:
		var w := _weather(seed)
		for i in 24 * DAYS:
			sum += float(w.at(i).temp)
			n += 1
	assert_between(sum / n, -0.6, 0.6, "Mittel %.2f °C" % (sum / n))


func test_speichern_und_alte_spielstaende() -> void:
	var a := GameSim.new(SimConfig.from_site(SimConfig.load_site(), 21))
	a.step(80.0)
	a.weather.wet = 0.4
	a.weather.puddles = 0.7
	var d: Dictionary = str_to_var(var_to_str(a.to_dict()))
	var b := GameSim.new(SimConfig.from_site(SimConfig.load_site(), 0))
	b.load_dict(d)
	for i in 50:
		assert_eq(b.weather.at(80.0 + i), a.weather.at(80.0 + i), "Stunde %d" % i)
	assert_almost_eq(b.weather.wet, 0.4, 0.001)
	assert_almost_eq(b.weather.puddles, 0.7, 0.001)
	d.erase("sky")
	var c := GameSim.new(SimConfig.from_site(SimConfig.load_site(), 9))
	c.load_dict(d)
	assert_eq(c.weather.seed, 9, "alter Spielstand: eigener Startwert")
	c.step(5.0)
	assert_between(c.stats().outside, 0.0, 40.0)


func test_ohne_daten_bleibt_es_schoen() -> void:
	var w := Weather.new()
	assert_eq(w.at(50.0).id, &"clear")
	assert_eq(float(w.at(50.0).temp), 0.0)
	w.step(0.05, 50.0)
	assert_eq(w.wet, 0.0)
	assert_eq(w.outlook(0.0, 48.0).size(), 1)
