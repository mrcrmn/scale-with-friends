class_name EngineSound
extends AudioStreamPlayer3D
## Motorklang des Vans im Spiel: spielt die Schichten aus EngineMix im Gleichtakt und die
## Einzelgeräusche (Anlasser, Abstellen, Gangwechsel, Nachzünder). Sitzt die Kamera im Van, dämpft
## ein Tiefpass auf dem eigenen Audiobus die Höhen; draußen klingt er offen.

const DIR := "res://assets/audio/engine/"
const BUS := &"VanEngine"
const SILENT_DB := -80.0
## Bis zu dieser Entfernung gleich laut (Kabine und Außenkamera), dahinter nimmt es ab (m)
const NEAR := 7.0
const FAR := 180.0
## Lautstärke und Tiefpass: außen offen, in der Kabine gedämpft
const OUTSIDE_DB := 0.0
const INSIDE_DB := -1.5
const CUTOFF_OUTSIDE := 14000.0
const CUTOFF_INSIDE := 1500.0
## Innenraum (Van-Koordinaten): Ist die Kamera hier, hört man von innen
const CABIN := AABB(Vector3(-0.98, 0.4, -1.75), Vector3(1.96, 1.75, 4.05))
## Einzelgeräusche: Lautstärke gegenüber dem Motor (dB)
const SHOT_DB := {&"start": -4.0, &"stop": -5.0, &"shift": -4.0, &"overrun": -5.0}

var mix := EngineMix.new()
var _loops: Array[AudioStreamWAV] = []
var _ids := PackedInt64Array()
var _shots := AudioStreamPlayer3D.new()
var _shot_streams := {}
var _filter: AudioEffectLowPassFilter
var _inside := 0.0


func _init() -> void:
	for layer: Array in EngineMix.LAYERS:
		_loops.append(load_loop(layer[0]))
	for shot: StringName in SHOT_DB:
		_shot_streams[shot] = _load(shot)
	for p: AudioStreamPlayer3D in [self, _shots]:
		p.unit_size = NEAR
		p.max_distance = FAR
		p.panning_strength = 0.6
		p.stream = AudioStreamPolyphonic.new()
	(stream as AudioStreamPolyphonic).polyphony = _loops.size()
	(_shots.stream as AudioStreamPolyphonic).polyphony = 6
	mix.cranked.connect(_shot.bind(&"start", 1.0, 1.0))
	mix.stalled.connect(_shot.bind(&"stop", 1.0, 1.0))
	mix.shifted.connect(func(up: bool, strength: float) -> void:
		_shot(&"shift", (1.0 if up else 1.12) * randf_range(0.96, 1.04), lerpf(0.55, 1.0, strength)))
	mix.popped.connect(func(strength: float) -> void: _shot(&"overrun", randf_range(0.8, 1.25), strength))


func _ready() -> void:
	_filter = _bus_filter()
	bus = BUS
	_shots.bus = BUS
	add_child(_shots)


## Eigene Kopie, denn load_loop setzt die Schleifenpunkte.
static func _load(file: String) -> AudioStream:
	return ResourceLoader.load(DIR + file + ".wav", "", ResourceLoader.CACHE_MODE_IGNORE)


## Schleife ohne Naht: Hinter dem Schleifenende liegen noch ein paar Werte vom Anfang, die Godots
## Interpolation braucht.
static func load_loop(file: String) -> AudioStreamWAV:
	var s := _load(file) as AudioStreamWAV
	var frames := s.data.size() / 2
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = frames / EngineMix.CYCLE_FRAMES * EngineMix.CYCLE_FRAMES
	return s


## Eigener Bus mit Tiefpass (einmal angelegt, alle Vans teilen ihn).
static func _bus_filter() -> AudioEffectLowPassFilter:
	var i := AudioServer.get_bus_index(BUS)
	if i < 0:
		i = AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, BUS)
		var f := AudioEffectLowPassFilter.new()
		f.cutoff_hz = CUTOFF_OUTSIDE
		f.db = AudioEffectFilter.FILTER_6DB
		AudioServer.add_bus_effect(i, f)
	return AudioServer.get_bus_effect(i, 0) as AudioEffectLowPassFilter


func update(dt: float, running: bool, rpm: float, throttle: float, speed: float, box: Gearbox) -> void:
	mix.update(dt, running, rpm, throttle, speed, box)
	if not is_inside_tree():
		return
	_listen(dt)
	if mix.phase == EngineMix.Phase.OFF or mix.phase == EngineMix.Phase.CRANK:
		if playing and mix.phase == EngineMix.Phase.OFF:
			stop()
		return
	if not playing:
		_start_loops()
	pitch_scale = EngineMix.pitch(mix.rpm)
	var gains := EngineMix.gains(mix.rpm, mix.load)
	var playback := get_stream_playback() as AudioStreamPlaybackPolyphonic
	if playback == null:
		return
	for i in _ids.size():
		playback.set_stream_volume(_ids[i], maxf(linear_to_db(gains[i] * mix.gain), SILENT_DB))


## Alle Schichten im selben Augenblick starten, sonst laufen sie nicht im Takt.
func _start_loops() -> void:
	play()
	_ids.clear()
	var playback := get_stream_playback() as AudioStreamPlaybackPolyphonic
	if playback == null:
		return
	AudioServer.lock()
	for s in _loops:
		_ids.append(playback.play_stream(s, 0.0, SILENT_DB))
	AudioServer.unlock()


func _shot(sound: StringName, pitch: float, strength: float) -> void:
	if not is_inside_tree():
		return
	if not _shots.playing:
		_shots.play()
	var playback := _shots.get_stream_playback() as AudioStreamPlaybackPolyphonic
	if playback:
		playback.play_stream(_shot_streams[sound], 0.0, float(SHOT_DB[sound]) + linear_to_db(strength), pitch)


## Innen oder außen? Entscheidend ist, wo die Kamera steht, nicht wer fährt.
func _listen(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var van := get_parent() as Node3D
	var inside := cam != null and van != null and CABIN.has_point(van.to_local(cam.global_position))
	_inside = move_toward(_inside, 1.0 if inside else 0.0, dt * 6.0)
	_filter.cutoff_hz = CUTOFF_OUTSIDE * pow(CUTOFF_INSIDE / CUTOFF_OUTSIDE, _inside)
	for p: AudioStreamPlayer3D in [self, _shots]:
		p.volume_db = lerpf(OUTSIDE_DB, INSIDE_DB, _inside)
		p.max_db = p.volume_db
