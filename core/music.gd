extends Node
## Autoload „Music“: Hintergrundmusik. Der MusicDirector sagt, welche Stimmung passt, hier wird
## gespielt: zwei Plattenspieler zum Überblenden, dazwischen Pausen, leiser bei Minigame, Laptop,
## Telefon und Fanfaren. Jeder Rechner spielt für sich, nichts geht übers Netz.
## Stücke stehen in data/music/*.tres, die Dateien in assets/audio/music/. Ohne Dateien bleibt es still.
##
## Für Einstellungen: set_volume(0..1) und show_titles.

signal track_started(track: MusicTrack)

const BUS := &"Music"
const FADE_OUT := 2.5
const FADE_IN := 2.0
const FADE_CRISIS := 0.6
const OVERLAP := 1.2          ## s nach Beginn des Ausblendens setzt das nächste Stück ein
## Pause zwischen zwei Stücken in s (von, bis): Dauerbeschallung nervt
const PAUSE := {&"menu": Vector2(6, 12), &"drive": Vector2(8, 20), &"casino": Vector2(8, 20), &"bar": Vector2(5, 12), &"crisis": Vector2(1, 2)}
const PAUSE_DEFAULT := Vector2(25, 70)
const PAUSE_SINGLE := 2.0     ## Faktor, wenn eine Stimmung nur ein Stück hat
## Nach einem Wechsel der Stimmung höchstens so lange still
const SOON := {&"menu": 0.5, &"crisis": 0.3, &"drive": 1.0, &"casino": 1.5, &"bar": 0.8}
const SOON_DEFAULT := 6.0
const RESUME_WITHIN := 600.0  ## s: So lange merkt sich eine Stimmung ihre Stelle im Stück
const RESUME_REST := 15.0     ## s: Ist weniger übrig, kommt lieber ein neues
const DUCK_DOWN := 40.0       ## dB je Sekunde
const DUCK_UP := 8.0
const FANFARE_DB := -14.0
const JINGLE_DB := -24.0
## Große Momente: mit Siegesmusik bzw. nur leiser für die Fanfare (s)
const TRIUMPHS: Array[StringName] = [&"seed_closed", &"series_a_closed"]
const FANFARES := {&"model_released": 4.0, &"training_done": 3.0, &"contract_signed": 2.5, &"site_rented": 3.0,
	&"research_done": 2.5, &"investor_result": 2.5, &"street_party": 2.5}

## „♪ Titel – Urheber“ beim Start eines Stücks zeigen
var show_titles := true
var director := MusicDirector.new()
var playlist := MusicPlaylist.new()
var _facts := MusicFacts.new()
var _decks: Array[MusicDeck] = []
var _active := 0
var _jingle := MusicDeck.new()
var _jingle_wait := -1.0
var _title: MusicTitle
var _pause := 0.0
var _next: MusicTrack          ## ausgesucht, Datei wird noch geladen
var _next_from := 0.0
var _memory := {}              ## Stimmung → {"track", "pos", "at"}
var _clock := 0.0
var _quiet := 0.0              ## Absenkung in dB, weil Minigame, Laptop oder Telefon offen ist
var _duck := 0.0
var _duck_hold := 0.0
var _duck_hold_db := 0.0


func _init() -> void:
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, &"Master")
	for deck: MusicDeck in [MusicDeck.new(), MusicDeck.new()]:
		_decks.append(deck)
		add_child(deck)
		deck.bus = BUS
		deck.ended.connect(_on_ended)
	add_child(_jingle)
	_jingle.bus = BUS


## Beim Beenden loslassen, sonst meldet Godot die laufende Datei als vergessen.
func _exit_tree() -> void:
	for deck: MusicDeck in _decks + [_jingle]:
		deck.drop()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	if not wanted(Args):
		return
	if Args.music != &"" and not Args.music in MusicDirector.MOODS:
		push_warning("--music kennt nur: off, " + ", ".join(MusicDirector.MOODS))
	setup(MusicPlaylist.catalog(), Args.music)


## Prüfläufe bleiben still, Screenshots auch, außer sie verlangen mit --music danach.
static func wanted(args: Node) -> bool:
	if args.is_headless() or args.smoke or args.autotest or args.perf > 0.0 or args.music == &"off":
		return false
	return args.screenshot_path == "" or args.music != &""


## Stücke einlegen. Ohne eine einzige Datei gibt es nichts zu tun, dann läuft hier auch nichts.
func setup(list: Array[MusicTrack], forced := &"") -> void:
	playlist = MusicPlaylist.new(list)
	director.forced = forced if forced in MusicDirector.MOODS else &""
	if playlist.tracks.is_empty():
		return
	_title = MusicTitle.new()
	add_child(_title)
	Game.sim_event.connect(on_event)
	set_process(true)


## Lautstärke der Musik, 0 (stumm) bis 1.
func set_volume(amount: float) -> void:
	var bus := AudioServer.get_bus_index(BUS)
	AudioServer.set_bus_mute(bus, amount <= 0.001)
	AudioServer.set_bus_volume_linear(bus, clampf(amount, 0.0001, 1.0))


## Laufendes Stück oder null.
func current() -> MusicTrack:
	return _decks[_active].track if _decks[_active].active() else null


## Für seconds Sekunden leiser, z. B. für eine Fanfare.
func duck(seconds: float, db := FANFARE_DB) -> void:
	_duck_hold_db = minf(db, _duck_hold_db) if _duck_hold > 0.0 else db
	_duck_hold = maxf(_duck_hold, seconds)


func _process(delta: float) -> void:
	tick(delta, _facts.gather(get_tree(), delta))


func tick(dt: float, facts: Dictionary) -> void:
	_clock += dt
	_quiet = float(facts.get("quiet", 0.0))
	var before := director.mood
	var mood := director.update(dt, facts)
	if mood != before:
		_on_mood(before, mood)
	if _next:
		_start_when_loaded(mood)
	elif current() == null:
		_pause -= dt
		if _pause <= 0.0:
			_choose(mood)
	if _jingle_wait >= 0.0:
		_jingle_wait -= dt
		if _jingle_wait < 0.0:
			_play_jingle()
	_update_duck(dt)
	for deck in _decks:
		deck.duck_db = _duck
		deck.tick(dt)
	_jingle.tick(dt)


# ---------------------------------------------------------------------------
# Stück wählen und wechseln
# ---------------------------------------------------------------------------

func _on_mood(from: StringName, to: StringName) -> void:
	var fitting := playlist.for_mood(to)
	var deck := _decks[_active]
	var stays := from in MusicDirector.INDOORS and (_next != null or deck.mood in MusicDirector.INDOORS)
	if fitting.is_empty() and not stays:
		return   # dafür ist nichts da: Das laufende Stück darf ausspielen
	_next = null
	if not deck.active():
		_pause = minf(_pause, SOON.get(to, SOON_DEFAULT))
		return
	if deck.track in fitting or MusicDirector.gentle(from, to):
		return
	if deck.mood != &"menu" and deck.mood != &"crisis":   # die beiden fangen immer von vorn an
		_memory[deck.mood] = {"track": deck.track, "pos": deck.get_playback_position(), "at": _clock}
	var crisis := to == &"crisis"
	deck.leave(FADE_CRISIS if crisis else FADE_OUT)
	_pause = 0.0 if crisis else OVERLAP


## Nächstes Stück: Wer nach kurzer Zeit zurückkommt, hört an der alten Stelle weiter.
func _choose(mood: StringName) -> void:
	var m: Dictionary = _memory.get(mood, {})
	_memory.erase(mood)
	_next_from = 0.0
	if not m.is_empty() and _clock - float(m.at) < RESUME_WITHIN:
		_next = m.track
		_next_from = m.pos
		playlist.last = _next
	else:
		_next = playlist.pick(mood)
	if _next == null:
		_pause = 1.0   # diese Stimmung hat kein Stück
	elif _next.stream == null:
		ResourceLoader.load_threaded_request(_next.path())


## Große Dateien lädt ein eigener Thread, damit das Bild nicht stockt.
func _start_when_loaded(mood: StringName) -> void:
	var sound := _next.stream
	if sound == null:
		var state := ResourceLoader.load_threaded_get_status(_next.path())
		if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		if state == ResourceLoader.THREAD_LOAD_LOADED:
			sound = ResourceLoader.load_threaded_get(_next.path()) as AudioStream
	var track := _next
	_next = null
	if sound == null:
		playlist.tracks.erase(track)   # kaputte Datei: nicht noch einmal versuchen
		return
	if _next_from > sound.get_length() - RESUME_REST:
		_next_from = 0.0
	var fresh := _next_from <= 0.0
	_active = 1 - _active
	_decks[_active].start(track, sound, mood, _next_from, 0.0 if fresh and not _decks[1 - _active].track else FADE_IN)
	track_started.emit(track)
	if fresh:
		_show_title(track)


## Nicht über Minigame, Laptop oder Telefon legen.
func _show_title(track: MusicTrack) -> void:
	if show_titles and _title and _quiet >= 0.0:
		_title.show_track(track, director.mood == &"menu")


func _on_ended() -> void:
	var span: Vector2 = PAUSE.get(director.mood, PAUSE_DEFAULT)
	_pause = randf_range(span.x, span.y)
	if playlist.for_mood(director.mood).size() == 1:
		_pause *= PAUSE_SINGLE


# ---------------------------------------------------------------------------
# Leiser und Siegesmusik
# ---------------------------------------------------------------------------

func on_event(e: Dictionary) -> void:
	var type := StringName(e.get("type", &""))
	if type in TRIUMPHS:
		# Erst die Fanfare aus Sfx ausklingen lassen, sonst spielen zwei Tonarten übereinander
		var fanfare: AudioStream = Sfx.streams.get("fanfare_huge")
		_jingle_wait = fanfare.get_length() if fanfare else 0.8
		duck(_jingle_wait + 0.5)
	elif FANFARES.has(type):
		duck(FANFARES[type])


func _play_jingle() -> void:
	var t := playlist.pick(&"success")
	if t == null:
		return
	var sound: AudioStream = t.stream if t.stream else load(t.path())
	if sound:
		_jingle.start(t, sound, &"success")
		duck(sound.get_length() + 0.5, JINGLE_DB)
		_show_title(t)


func _update_duck(dt: float) -> void:
	_duck_hold -= dt
	var goal := minf(_quiet, _duck_hold_db) if _duck_hold > 0.0 else _quiet
	_duck = move_toward(_duck, goal, (DUCK_DOWN if goal < _duck else DUCK_UP) * dt)
