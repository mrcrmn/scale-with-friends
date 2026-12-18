extends Node
## Geräusche: beim Start einmal prozedural als WAV berechnet. Liegt unter AUDIO_DIR eine
## Datei mit gleichem Namen (z. B. ui_click.ogg), ersetzt sie den erzeugten Klang.
## Mehrere Varianten (ui_click_2.ogg, ui_click_3.ogg …) werden zufällig abgewechselt.

const RATE := 22050
const AUDIO_DIR := "res://assets/audio/"

var streams := {}
var _variants := {}   ## Name → Array[AudioStream], wenn es mehr als eine Datei gibt
var _gain := {}       ## Name → dB-Ausgleich für Dateisounds (die sind fast voll ausgesteuert)

## Pegel der Dateisounds an die erzeugten Klänge angleichen (Rest: FILE_GAIN_DEFAULT).
const FILE_GAIN_DEFAULT := -6.0
const FILE_GAIN := {"ui_hover": -12.0, "ui_click": -8.0, "success": -1.0, "breaker": -2.0, "thud": -3.0}
var _pool: Array[AudioStreamPlayer3D] = []
var _pool_2d: Array[AudioStreamPlayer] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 7
	streams["boing"] = _make(0.28, func(t: float) -> float:
		var f := 180.0 + 300.0 * t / 0.28
		return sin(TAU * f * t + 2.0 * sin(TAU * 9.0 * t)) * exp(-t * 9.0))
	streams["land"] = _make(0.18, func(t: float) -> float:
		return (sin(TAU * (90.0 - 120.0 * t) * t) * 0.8 + _noise() * 0.25) * exp(-t * 22.0))
	streams["thud"] = _make(0.35, func(t: float) -> float:
		return (sin(TAU * 55.0 * t) + _noise() * 0.5 * exp(-t * 40.0)) * exp(-t * 11.0))
	streams["pop"] = _make(0.12, func(t: float) -> float:
		return sin(TAU * (520.0 + 2600.0 * t) * t) * exp(-t * 30.0))
	streams["drop"] = _make(0.14, func(t: float) -> float:
		return sin(TAU * (700.0 - 2400.0 * t) * t) * exp(-t * 26.0))
	streams["click"] = _make(0.05, func(t: float) -> float:
		return (sin(TAU * 1800.0 * t) * 0.6 + _noise() * 0.4) * exp(-t * 90.0))
	streams["clack"] = _make(0.1, func(t: float) -> float:
		return (_noise() * 0.7 + sin(TAU * 1100.0 * t) * 0.5) * exp(-t * 55.0))
	streams["drill"] = _make(0.6, func(t: float) -> float:
		var f := 120.0 + 40.0 * minf(t * 6.0, 1.0)
		var saw := fmod(t * f, 1.0) * 2.0 - 1.0
		return (saw * 0.5 + _noise() * 0.15) * (0.7 + 0.3 * sin(TAU * 30.0 * t)) * minf(t * 30.0, 1.0) * minf((0.6 - t) * 20.0, 1.0))
	streams["cut"] = _make(0.35, func(t: float) -> float:
		return _noise() * (0.4 + 0.4 * sin(TAU * 14.0 * t)) * minf((0.35 - t) * 15.0, 1.0))
	streams["squeak"] = _make(0.45, func(t: float) -> float:
		var f := 650.0 + 260.0 * sin(TAU * 7.0 * t) - 300.0 * t
		return sin(TAU * f * t) * 0.7 * exp(-t * 3.5))
	streams["success"] = _make(0.6, func(t: float) -> float:
		var notes := [523.25, 659.25, 783.99, 1046.5]
		var i := mini(int(t / 0.13), 3)
		var lt := t - i * 0.13
		return sin(TAU * notes[i] * t) * exp(-lt * 7.0) * 0.6)
	streams["fail"] = _make(0.45, func(t: float) -> float:
		var f := 320.0 - 200.0 * t
		return signf(sin(TAU * f * t)) * 0.25 * exp(-t * 4.0))
	streams["honk"] = _make(0.4, func(t: float) -> float:
		return (signf(sin(TAU * 392.0 * t)) + signf(sin(TAU * 494.0 * t))) * 0.18 * minf((0.4 - t) * 20.0, 1.0))
	streams["whoosh"] = _make(0.3, func(t: float) -> float:
		return _noise() * sin(PI * t / 0.3) * 0.5)
	# --- UI: kurz, weich, leise (Laptop, Telefon, Menüs) ---
	streams["ui_hover"] = _make(0.035, func(t: float) -> float:
		return sin(TAU * 2400.0 * t) * 0.35 * exp(-t * 140.0))
	streams["ui_click"] = _make(0.09, func(t: float) -> float:
		var f := 900.0 - 3500.0 * t
		return (sin(TAU * f * t) * 0.8 + _noise() * 0.12 * exp(-t * 200.0)) * exp(-t * 45.0))
	streams["ui_toggle"] = _make(0.12, func(t: float) -> float:
		var f := 660.0 if t < 0.05 else 990.0
		return sin(TAU * f * t) * 0.5 * exp(-fmod(t, 0.05) * 60.0))
	streams["ui_tab"] = _make(0.1, func(t: float) -> float:
		return sin(TAU * (380.0 + 1800.0 * t) * t) * 0.6 * exp(-t * 32.0))
	streams["ui_deny"] = _make(0.16, func(t: float) -> float:
		return signf(sin(TAU * 170.0 * t)) * 0.18 * exp(-t * 14.0) * (1.0 if fmod(t, 0.08) < 0.06 else 0.0))
	streams["ui_cash"] = _make(0.32, func(t: float) -> float:
		var f := 1318.5 if t < 0.07 else 1760.0
		var lt := t if t < 0.07 else t - 0.07
		return (sin(TAU * f * t) * 0.5 + sin(TAU * f * 2.01 * t) * 0.15) * exp(-lt * 12.0))
	streams["ui_notify"] = _make(0.42, func(t: float) -> float:
		var buzz := sin(TAU * 140.0 * t) * 0.35 * (1.0 if fmod(t, 0.14) < 0.09 else 0.0)
		var chime := sin(TAU * 1046.5 * t) * 0.3 * exp(-t * 9.0)
		return buzz + chime)
	streams["ui_open"] = _make(0.18, func(t: float) -> float:
		return sin(TAU * (300.0 + 1400.0 * t) * t) * 0.5 * sin(PI * t / 0.18))
	streams["ui_close"] = _make(0.16, func(t: float) -> float:
		return sin(TAU * (900.0 - 1800.0 * t) * t) * 0.5 * sin(PI * t / 0.16))
	var engine := _make(1.0, func(t: float) -> float:
		var f := 55.0
		var s := 0.0
		for h in range(1, 6):
			s += sin(TAU * f * h * t + h) / h
		return s * 0.35 * (0.85 + 0.15 * sin(TAU * 11.0 * t)))
	engine.loop_mode = AudioStreamWAV.LOOP_FORWARD
	engine.loop_end = RATE
	streams["engine"] = engine
	# Serverlüfter: gefiltertes Rauschen plus Netzbrummen, als Schleife
	var lp := [0.0]
	var hum := _make(1.0, func(t: float) -> float:
		lp[0] += (_noise() - lp[0]) * 0.18
		return lp[0] * 0.9 + sin(TAU * 100.0 * t) * 0.12 + sin(TAU * 240.0 * t) * 0.05)
	hum.loop_mode = AudioStreamWAV.LOOP_FORWARD
	hum.loop_end = RATE
	streams["hum"] = hum
	# Türklingel: Ding-Dong
	streams["bell"] = _make(1.1, func(t: float) -> float:
		var f := 659.25 if t < 0.45 else 523.25
		var lt := t if t < 0.45 else t - 0.45
		return (sin(TAU * f * t) + 0.3 * sin(TAU * f * 2.0 * t)) * exp(-lt * 4.0) * 0.5)
	# Sicherung fliegt: dumpfer Schlag mit Knistern
	streams["breaker"] = _make(0.4, func(t: float) -> float:
		return (sin(TAU * 70.0 * t) * exp(-t * 18.0) + _noise() * 0.6 * exp(-t * 30.0) + _noise() * 0.15 * exp(-t * 6.0)) * 0.9)
	_load_files()
	for i in 12:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 6.0
		p.max_db = 3.0
		p.bus = &"Master"
		add_child(p)
		_pool.append(p)
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool_2d.append(p)


## Dateien aus AUDIO_DIR einlesen: name.ogg ersetzt streams[name], name_2.ogg usw. sind Varianten.
func _load_files() -> void:
	for sound: String in streams.keys():
		var list: Array[AudioStream] = []
		for i in range(1, 9):
			var path := AUDIO_DIR + (sound if i == 1 else "%s_%d" % [sound, i])
			var found := false
			for ext in [".ogg", ".wav"]:
				if ResourceLoader.exists(path + ext):
					var st := load(path + ext) as AudioStream
					if st:
						list.append(st)
						found = true
						break
			if not found:
				break
		if list.is_empty():
			continue
		streams[sound] = list[0]
		_gain[sound] = FILE_GAIN.get(sound, FILE_GAIN_DEFAULT)
		if list.size() > 1:
			_variants[sound] = list


## Geräusch an einer Position abspielen (ohne Position: direkt im Ohr).
func play(sound: String, pos: Variant = null, volume_db := 0.0, pitch := 1.0) -> void:
	if not streams.has(sound):
		return
	var stream: AudioStream = streams[sound]
	if _variants.has(sound):
		stream = (_variants[sound] as Array).pick_random()
	pitch *= randf_range(0.94, 1.06)
	volume_db += float(_gain.get(sound, 0.0))
	if pos == null:
		for p in _pool_2d:
			if not p.playing:
				p.stream = stream
				p.volume_db = volume_db
				p.pitch_scale = pitch
				p.play()
				return
		return
	var best: AudioStreamPlayer3D = _pool[0]
	for p in _pool:
		if not p.playing:
			best = p
			break
	best.stream = stream
	best.global_position = pos
	best.volume_db = volume_db
	best.pitch_scale = pitch
	best.play()


func _noise() -> float:
	return _rng.randf_range(-1.0, 1.0)


func _make(length: float, fn: Callable) -> AudioStreamWAV:
	var n := int(length * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var v := clampf(fn.call(float(i) / RATE), -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 30000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	return s
