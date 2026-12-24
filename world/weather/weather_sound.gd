class_name WeatherSound
extends Node
## Klang des Wetters: Regen im Freien, Trommeln auf Dach und Blech, Wind und Donner aus
## assets/audio/weather/ (Wind: tools/build_weather_sound.py, sonst cut_sfx.py). Alles von draußen läuft über einen
## eigenen Bus mit Tiefpass: In Räumen und im Van klingt es gedämpft.

const DIR := "res://assets/audio/weather/"
const BUS := &"Weather"
const TAIL := 64                  ## Werte hinter dem Schleifenende, siehe EngineSound.load_loop
const SILENT_DB := -60.0
const CUTOFF_OUTSIDE := 16000.0
const CUTOFF_ROOM := 900.0
const CUTOFF_VAN := 1300.0
## Lautstärken (dB) bei voller Stärke
const RAIN_DB := -7.0
const ROOF_DB := -12.0
const VAN_DB := -8.0
const WIND_DB := -8.0
const THUNDER_DB := -2.0
## So viel leiser ist draußen, wenn man drinnen steht (dB)
const ROOM_DB := -9.0
const VAN_OUT_DB := -8.0
## Dach höher als das über dem Kopf: Berg oder Brücke, da trommelt nichts (m)
const DRUM_GAP := Vector2(5.0, 9.0)
## Ab dieser Entfernung klingt Donner nur noch als Grollen (m)
const THUNDER_FAR := 800.0
const THUNDER := {&"near": ["thunder_near", "thunder_near_2"], &"far": ["thunder_far", "thunder_far_2"]}

var levels := {}                  ## zuletzt gesetzte Lautstärken 0–1 (für Tests und Anzeige)

var _players := {}
var _thunder: Array[AudioStreamPlayer] = []
var _due: Array[Dictionary] = []  ## Donner unterwegs: {wait, far, level}
var _filter: AudioEffectLowPassFilter
var _mute := DisplayServer.get_name() == "headless"


func _init() -> void:
	name = "WeatherSound"


func _ready() -> void:
	_filter = _bus_filter()
	if _mute:
		return
	for id: StringName in [&"rain", &"roof", &"wind"]:
		var p := AudioStreamPlayer.new()
		p.stream = load_loop(id)
		p.bus = Sfx.BUS_WORLD if id == &"roof" else BUS
		p.volume_db = SILENT_DB
		add_child(p)
		_players[id] = p
	for i in 3:
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		add_child(p)
		_thunder.append(p)


func advance(delta: float, now: Dictionary, outside: float, cabin: float, roof_gap: float) -> void:
	levels = mix(now, outside, cabin, roof_gap)
	_filter.cutoff_hz = levels.cutoff
	for id: StringName in _players:
		var p: AudioStreamPlayer = _players[id]
		var level: float = levels[id]
		p.volume_db = lerpf(p.volume_db, maxf(linear_to_db(level), SILENT_DB), clampf(delta * 6.0, 0.0, 1.0))
		if level > 0.0 and not p.playing:
			p.play(randf() * 3.0)
		elif level <= 0.0 and p.playing and p.volume_db < SILENT_DB + 3.0:
			p.stop()
	for i in range(_due.size() - 1, -1, -1):
		_due[i].wait -= delta
		if _due[i].wait <= 0.0:
			_roll(_due[i])
			_due.remove_at(i)


## Donner in wait Sekunden aus gone Metern Entfernung.
func thunder(gone: float, power: float, wait: float) -> void:
	_due.append({"wait": wait, "far": gone > THUNDER_FAR, "level": thunder_level(gone, power)})


## Lautstärken (linear) und Tiefpass aus Wetter und Standort der Kamera.
static func mix(now: Dictionary, outside: float, cabin: float, roof_gap: float) -> Dictionary:
	var rain := pow(float(now.rain), 0.75) if float(now.rain) > 0.01 else 0.0
	var wind := smoothstep(0.2, 1.0, float(now.wind))
	# Im Van zählt das Blech, sonst das Dach über dem Kopf
	var out := outside * (1.0 - cabin)
	var room := (1.0 - outside) * (1.0 - cabin)
	var muffle := db_to_linear(ROOM_DB * room + VAN_OUT_DB * cabin)
	var drum := room * (1.0 - smoothstep(DRUM_GAP.x, DRUM_GAP.y, roof_gap)) * db_to_linear(ROOF_DB) + cabin * outside * db_to_linear(VAN_DB)
	var cutoff := exp(log(CUTOFF_OUTSIDE) * out + log(CUTOFF_ROOM) * room + log(CUTOFF_VAN) * cabin)
	return {&"rain": rain * db_to_linear(RAIN_DB) * muffle, &"roof": rain * drum, &"wind": wind * db_to_linear(WIND_DB) * muffle, "cutoff": cutoff,
		"thunder": sqrt(muffle)}


static func thunder_level(gone: float, power: float) -> float:
	return db_to_linear(THUNDER_DB) * lerpf(0.55, 1.0, power) * clampf(420.0 / maxf(gone, 1.0), 0.16, 1.0)


func _roll(t: Dictionary) -> void:
	for p in _thunder:
		if not p.playing:
			p.stream = load(DIR + (THUNDER[&"far" if t.far else &"near"] as Array).pick_random() + ".wav")
			p.volume_db = linear_to_db(t.level * levels.get("thunder", 1.0))
			p.pitch_scale = randf_range(0.9, 1.08)
			p.play()
			return


static func load_loop(id: StringName) -> AudioStreamWAV:
	var s := ResourceLoader.load(DIR + id + ".wav", "", ResourceLoader.CACHE_MODE_IGNORE) as AudioStreamWAV
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = s.data.size() / 2 - TAIL
	return s


static func _bus_filter() -> AudioEffectLowPassFilter:
	var i := AudioServer.get_bus_index(BUS)
	if i < 0:
		i = AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, BUS)
		AudioServer.set_bus_send(i, Sfx.BUS_WORLD)
		var f := AudioEffectLowPassFilter.new()
		f.cutoff_hz = CUTOFF_OUTSIDE
		AudioServer.add_bus_effect(i, f)
	return AudioServer.get_bus_effect(i, 0) as AudioEffectLowPassFilter
