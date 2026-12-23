extends GutTest
## Abspieler, Auswahl und Musikdaten. Alle Klänge entstehen hier im Speicher.

const MusicScript := preload("res://core/music.gd")
const ArgsScript := preload("res://core/args.gd")
const DT := 0.1
const GARAGE := {"tier": 1}
const OUTSIDE := {"tier": 0}

var _music: Node
var _started: Array[String] = []


## Leiser Sinuston
func _tone(seconds: float) -> AudioStreamWAV:
	var data := PackedByteArray()
	var n := int(seconds * 8000.0)
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(sin(TAU * 220.0 * i / 8000.0) * 3000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = 8000
	s.data = data
	return s


func _track(title: String, moods: Array[StringName], seconds := 30.0) -> MusicTrack:
	var t := MusicTrack.new()
	t.title = title
	t.artist = "Test"
	t.moods = moods
	t.stream = _tone(seconds)
	return t


func _start(list: Array[MusicTrack]) -> void:
	_music = add_child_autofree(MusicScript.new())
	_music.setup(list)
	_music.set_process(false)   # Zeit läuft nur in _run()
	_started.clear()
	_music.track_started.connect(func(t: MusicTrack) -> void: _started.append(t.title))


func _run(facts: Dictionary, seconds: float) -> void:
	for i in roundi(seconds / DT):
		_music.tick(DT, facts)


func after_each() -> void:
	Music.set_volume(1.0)


# --- Daten ---

func test_alle_eintraege_sind_vollstaendig() -> void:
	var list := MusicPlaylist.catalog()
	assert_gt(list.size(), 9)
	var files := {}
	var moods := {}
	for t in list:
		assert_false(files.has(t.file), "Datei doppelt: " + t.file)
		files[t.file] = true
		assert_true(t.file.is_valid_filename() and t.file.get_extension() == "", t.file)
		assert_ne(t.title, "", t.file)
		assert_ne(t.artist, "", t.file)
		assert_ne(t.license, "", t.file)
		assert_true(t.source.begins_with("https://") or FileAccess.file_exists(t.source), t.file)
		assert_false(t.moods.is_empty(), t.file)
		for m in t.moods:
			assert_true(m in MusicDirector.MOODS, "%s: %s" % [t.file, m])
			moods[m] = true
	for m in MusicDirector.MOODS:
		while not moods.has(m) and MusicDirector.FALLBACK.has(m):
			m = MusicDirector.FALLBACK[m]
		assert_true(moods.has(m), "kein Stück für " + m)


func test_fehlende_dateien_werden_uebersprungen() -> void:
	var gone := MusicTrack.new()
	gone.file = "gibt_es_nicht"
	gone.moods = [&"drive"]
	assert_false(gone.available())
	var p := MusicPlaylist.new([gone, _track("Da", [&"hall"])])
	assert_eq(p.tracks.size(), 1)
	assert_null(p.pick(&"drive"))
	_start([gone])
	assert_false(_music.is_processing(), "ohne Dateien läuft nichts")


func test_keine_direkte_wiederholung() -> void:
	var p := MusicPlaylist.new([_track("A", [&"hall"]), _track("B", [&"hall"]), _track("C", [&"hall", &"drive"])], 7)
	var before: MusicTrack = null
	var seen := {}
	for i in 40:
		var t := p.pick(&"hall")
		assert_ne(t, before)
		before = t
		seen[t.title] = true
	assert_eq(seen.size(), 3)
	assert_eq(p.pick(&"drive").title, "C")
	assert_eq(p.pick(&"drive").title, "C", "das einzige Stück darf sich wiederholen")


func test_neuer_standort_klingt_erst_wie_der_vorige() -> void:
	var p := MusicPlaylist.new([_track("Garage", [&"garage_day"]), _track("Halle", [&"hall"])])
	assert_eq(p.pick(&"garage_night").title, "Garage")
	assert_eq(p.pick(&"campus").title, "Halle")
	p.tracks.append(_track("Groß", [&"datacenter"]))
	assert_eq(p.pick(&"campus").title, "Groß")
	assert_null(p.pick(&"drive"), "andere Stimmungen bleiben lieber still")


func test_schleife_kommt_aus_den_daten() -> void:
	var t := _track("Loop", [&"hall"], 2.0)
	var s := t.prepare(t.stream) as AudioStreamWAV
	assert_eq(s.loop_mode, AudioStreamWAV.LOOP_DISABLED)
	t.loop = true
	t.loop_start = 0.5
	t.loop_end = 1.5
	t.prepare(s)
	assert_eq([s.loop_mode, s.loop_begin, s.loop_end], [AudioStreamWAV.LOOP_FORWARD, 4000, 12000])


# --- Wann Musik läuft ---

func test_pruefungen_bleiben_still() -> void:
	assert_false(Music.is_processing(), "headless spielt nie Musik")
	for line: String in ["", "--music drive", "--smoke", "--perf 5"]:
		var a: Node = autofree(ArgsScript.new())
		a.parse(line.split(" ", false))
		assert_false(MusicScript.wanted(a), "headless: " + line)


# --- Abspieler ---

func test_spielt_auf_eigenem_bus_und_macht_pausen() -> void:
	_start([_track("Kurz", [&"garage_day"], 0.3), _track("Lang", [&"garage_day"], 0.3)])
	_run(GARAGE, 0.5)
	assert_eq(_started.size(), 1)
	assert_eq(_music._decks[_music._active].bus, &"Music")
	assert_true(_music._decks[_music._active].playing)
	await wait_seconds(0.8)   # das Stück endet in Echtzeit
	assert_null(_music.current())
	assert_between(_music._pause, 25.0, 70.0)
	_run(GARAGE, 20.0)
	assert_eq(_started.size(), 1, "Pause zwischen den Stücken")
	_run(GARAGE, 51.0)
	assert_eq(_started.size(), 2)
	assert_ne(_started[0], _started[1])


func test_schleife_macht_auch_pausen() -> void:
	var t := _track("Schleife", [&"garage_day"], 1.0)
	t.loop = true
	_start([t])
	_run(GARAGE, MusicDeck.LOOP_TIME + 1.0)
	assert_true(_music.current() == t and _music._decks[_music._active].leaving, "blendet von selbst aus")
	_run(GARAGE, MusicDeck.LOOP_FADE + 10.0)
	assert_null(_music.current())
	assert_eq(_started.size(), 1, "erst Pause, dann wieder von vorn")
	_run(GARAGE, 140.0)
	assert_eq(_started.size(), 2)


func test_wechsel_blendet_und_merkt_sich_die_stelle() -> void:
	_start([_track("Drinnen", [&"garage_day"]), _track("Draußen", [&"outside"])])
	_run(GARAGE, 25.0)
	_music._decks[_music._active].seek(9.0)
	_run(OUTSIDE, 6.1)
	var old: MusicDeck = _music._decks[_music._active]
	assert_true(old.leaving, "das alte Stück blendet aus")
	_run(OUTSIDE, 1.6)
	assert_eq(_started, ["Drinnen", "Draußen"] as Array[String])
	assert_not_null(old.track, "beide überlappen kurz")
	_run(OUTSIDE, 3.0)
	assert_null(old.track)
	assert_almost_eq(_music._decks[_music._active].volume_linear, db_to_linear(MusicDeck.BASE_DB), 0.01)
	_run(OUTSIDE, 15.0)
	_run(GARAGE, 8.0)
	assert_eq(_started.back(), "Drinnen")
	assert_almost_eq(_music._decks[_music._active].get_playback_position(), 9.0, 1.0)


func test_gemeinsames_stueck_laeuft_weiter() -> void:
	_start([_track("Beides", [&"garage_day", &"outside"])])
	_run(GARAGE, 25.0)
	_run(OUTSIDE, 10.0)
	assert_eq(_music.director.mood, &"outside")
	assert_eq(_started.size(), 1)
	assert_true(_music._decks[_music._active].active())


func test_abend_schneidet_nicht_ab() -> void:
	_start([_track("Tag", [&"garage_day"]), _track("Nacht", [&"garage_night"])])
	_run(GARAGE, 25.0)
	_run({"tier": 1, "night": true}, 10.0)
	assert_eq(_music.director.mood, &"garage_night")
	assert_eq(_music.current().title, "Tag")


func test_ohne_passendes_stueck_spielt_das_alte_aus() -> void:
	_start([_track("Drinnen", [&"garage_day"])])
	_run(GARAGE, 25.0)
	_run({"casino": true}, 10.0)
	assert_eq(_music.director.mood, &"casino")
	assert_eq(_music.current().title, "Drinnen")


func test_leiser_bei_minigame_und_fanfare() -> void:
	_start([_track("Drinnen", [&"garage_day"])])
	_run(GARAGE, 5.0)
	var deck: MusicDeck = _music._decks[_music._active]
	var normal := deck.volume_db
	_run({"tier": 1, "quiet": -10.0}, 1.0)
	assert_almost_eq(deck.volume_db, normal - 10.0, 0.1)
	_run(GARAGE, 3.0)
	assert_almost_eq(deck.volume_db, normal, 0.1)
	_music.on_event({"type": &"model_released"})
	_run(GARAGE, 1.0)
	assert_almost_eq(deck.volume_db, normal - 14.0, 0.1)
	_run(GARAGE, 6.0)
	assert_almost_eq(deck.volume_db, normal, 0.1)


func test_siegesmusik_nach_der_investorenrunde() -> void:
	_start([_track("Drinnen", [&"garage_day"]), _track("Sieg", [&"success"], 2.0)])
	_run(GARAGE, 5.0)
	_music.on_event({"type": &"seed_closed"})
	assert_false(_music._jingle.active(), "erst klingt die Fanfare aus")
	_run(GARAGE, _music._jingle_wait + 1.0)
	assert_true(_music._jingle.active())
	assert_eq(_music._jingle.track.title, "Sieg")
	assert_eq(_music.current().title, "Drinnen", "die Hintergrundmusik läuft leise weiter")
	assert_lt(_music._decks[_music._active].volume_db, MusicDeck.BASE_DB - 20.0)


func test_lautstaerke_und_titel() -> void:
	var bus := AudioServer.get_bus_index(&"Music")
	assert_gt(bus, 0)
	Music.set_volume(0.5)
	assert_almost_eq(AudioServer.get_bus_volume_linear(bus), 0.5, 0.001)
	Music.set_volume(0.0)
	assert_true(AudioServer.is_bus_mute(bus))
	_start([_track("Drinnen", [&"garage_day"])])
	_run(GARAGE, 1.0)
	assert_not_null(_music._title._pill)
	_music._title.hide_now()
	_start([_track("Drinnen", [&"garage_day"])])
	_music.show_titles = false
	_run(GARAGE, 1.0)
	assert_null(_music._title._pill)
	assert_eq(_track("A", []).credit(), "A – Test")


# --- Kneipe ---

func test_kneipenmusik_bleibt_in_der_kneipe() -> void:
	_start([_track("Trio", [&"bar"])])
	_run({"bar": true}, 25.0)
	assert_eq(_started, ["Trio"] as Array[String])
	_run(OUTSIDE, 6.1)
	assert_true(_music._decks[_music._active].leaving, "blendet aus, obwohl es für draußen kein Stück gibt")
	_run(OUTSIDE, 20.0)
	assert_null(_music.current())
	_run({"bar": true}, 5.0)
	assert_eq(_started.size(), 2, "wieder drin")


func test_andere_stuecke_spielen_draussen_aus() -> void:
	_start([_track("Garage", [&"garage_day"])])
	_run(GARAGE, 25.0)
	_run(OUTSIDE, 10.0)
	assert_eq(_music.current().title, "Garage")


func test_ohne_kneipenmusik_klingt_die_bar_wie_das_casino() -> void:
	var trio := _track("Trio", [&"bar"])
	var list: Array[MusicTrack] = [trio, _track("Automaten", [&"casino"])]
	assert_eq(MusicPlaylist.new(list).pick(&"bar").title, "Trio")
	trio.enabled = false
	assert_eq(MusicPlaylist.new(list).pick(&"bar").title, "Automaten", "ein Schalter in den Daten genügt")


func test_kneipenmusik_liegt_bei_und_laeuft_ohne_naht() -> void:
	var list := MusicPlaylist.catalog().filter(func(t: MusicTrack) -> bool: return &"bar" in t.moods and t.enabled)
	for t: MusicTrack in list:
		assert_true(t.available(), t.file)
		var s := t.prepare(load(t.path()))
		assert_between(s.get_length(), 150.0, MusicDeck.LOOP_TIME, "%s: einmal ganz, bevor die Schleife ausblendet" % t.file)
		var rate := int(AudioServer.get_mix_rate())
		var p := s.instantiate_playback()
		p.start(s.get_length() - 0.1)
		var over := p.mix_audio(1.0, rate / 5)
		assert_eq(p.get_loop_count(), 1, "%s springt zurück" % t.file)
		var step := 0.0
		var usual := 0.0
		var loud := 0.0
		for i in range(1, over.size()):
			var d := (over[i] - over[i - 1]).length()
			if absi(i - rate / 10) < rate / 200:
				step = maxf(step, d)
			else:
				usual = maxf(usual, d)
			loud = maxf(loud, over[i].length())
		assert_lt(step, maxf(usual, 0.01), "%s knackt nicht an der Naht" % t.file)
		assert_gt(loud, 0.01, "%s spielt weiter" % t.file)
		p.stop()
