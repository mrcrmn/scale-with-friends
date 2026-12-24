extends Node
## Geräusche: alle Dateien aus AUDIO_DIR beim Start laden, name.ogg oder name.wav heißt im Spiel „name“.
## Mehrere Varianten (coin_2.wav, coin_3.wav …) werden zufällig abgewechselt, nie zweimal dieselbe
## hintereinander. Aufnahmen (.ogg) gehen vor gerechneten Klängen (.wav aus tools/build_sfx.py):
## Eine neue drill.ogg ersetzt also alle drill*.wav, ohne dass man etwas löschen muss.
## Zwei Busse, „World“ (Räumliches) und „UI“ (im Ohr), beide regelbar; am Ende fängt ein Limiter
## alles ab, was sich an Fanfaren und Krachern überlagert.

const RATE := 22050
const LOOP_FADE := 0.06       ## s Überblendung am Ende einer selbst erzeugten Schleife
const AUDIO_DIR := "res://assets/audio/"
const BUS_WORLD := &"World"
const BUS_UI := &"UI"
const VOICES := 24            ## räumliche Stimmen gleichzeitig
const VOICES_2D := 12
const REPEAT_GAP := 0.03      ## s: dasselbe Geräusch so kurz hintereinander würde nur lauter
const JITTER := 0.06          ## zufällige Tonhöhe, damit nichts wie eine Maschine klingt
## Pegel der Aufnahmen an die gerechneten Klänge angleichen (Rest: GAIN_OGG bzw. GAIN_WAV).
const GAIN_OGG := -6.0
const GAIN_WAV := -3.0
const FILE_GAIN := {"ui_hover": -12.0, "ui_click": -8.0, "ui_toggle": -10.0, "ui_cash": -8.0, "success": -4.0, "breaker": -2.0, "thud": -3.0, "hum": 0.0,
	# tools/cut_pool_sfx.py stellt die Lautheit schon wie bei den gerechneten ein
	"pool_click": GAIN_WAV, "pool_crack": GAIN_WAV, "pool_cue": GAIN_WAV, "pool_rail": GAIN_WAV, "pool_drop": GAIN_WAV,
	"pool_chalk": GAIN_WAV}
## Klänge mit fester Tonhöhe: ohne Zufall, sonst klingen Tonleitern und Fanfaren verstimmt.
const TONAL: Array[String] = ["bell", "success", "fanfare", "fanfare_big", "fanfare_huge", "sparkle", "coin",
	"screw", "rack_part", "cash_big", "alarm", "power_up", "spin_up", "honk", "glass", "boat_horn",
	"fish_bite", "fish_calm", "catch_common", "catch_uncommon", "catch_rare", "catch_epic", "catch_legendary",
	"taxi_plea", "taxi_joy", "taxi_no"]

## Name → Klang (erste Variante). Alles, was play() kennt.
var streams := {}
var _variants := {}   ## Name → Array[AudioStream], wenn es mehr als eine Datei gibt
var _gain := {}       ## Name → dB-Ausgleich für Dateisounds
var _last := {}       ## Name → [Zeitpunkt, Nummer der letzten Variante]
var _pool: Array[AudioStreamPlayer3D] = []
var _pool_2d: Array[AudioStreamPlayer] = []
var _started := {}    ## Stimme → Startzeit, um die älteste zu finden
var _rng := RandomNumberGenerator.new()
var _mute := DisplayServer.get_name() == "headless"


func _ready() -> void:
	_rng.seed = 7
	_make_buses()
	# Vorbeifahrendes Auto (Verkehr): Reifen und leiser Motor, als Schleife ohne Naht
	var tyres := [0.0]
	streams["car"] = _seamless(_make(1.0 + LOOP_FADE, func(t: float) -> float:
		tyres[0] += (_noise() - tyres[0]) * 0.12
		var motor := sin(TAU * 62.0 * t) * 0.3 + sin(TAU * 124.0 * t + 0.6) * 0.16 + sin(TAU * 186.0 * t) * 0.07
		return tyres[0] * 1.1 + motor * (0.9 + 0.1 * sin(TAU * 9.0 * t))))
	_make_gas()
	_make_casino()
	_make_darts()
	_make_bar()
	_make_board()
	_load_files()
	for i in VOICES:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 6.0
		p.max_db = 3.0
		p.bus = BUS_WORLD
		add_child(p)
		_pool.append(p)
	for i in VOICES_2D:
		var p := AudioStreamPlayer.new()
		p.bus = BUS_UI
		p.process_mode = Node.PROCESS_MODE_ALWAYS   # Knöpfe klicken auch in der Pause
		add_child(p)
		_pool_2d.append(p)
	FxSettings.shared().apply_volume()   # gespeicherte Lautstärken gelten schon im Hauptmenü


func _make_buses() -> void:
	for bus: StringName in [BUS_WORLD, BUS_UI]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, &"Master")
	var limit := AudioEffectHardLimiter.new()
	limit.ceiling_db = -0.8
	limit.release = 0.12
	AudioServer.add_bus_effect(0, limit)


## Lautstärke eines Busses, 0 (stumm) bis 1.
func set_volume(bus: StringName, amount: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(amount, 0.0001)))
		AudioServer.set_bus_mute(i, amount <= 0.001)


## Lachgas: Zischen beim Einatmen, Kichern und die Luft, die am Ende wieder herauspfeift.
func _make_gas() -> void:
	var low := [0.0]
	streams["gas_hiss"] = _make(1.4, func(t: float) -> float:
		var n := _noise()
		low[0] += (n - low[0]) * 0.35
		var swell := minf(t * 9.0, 1.0) * minf((1.4 - t) * 5.0, 1.0)
		# Unter dem Zischen ein dünner Pfeifton, der mit dem Blob größer wird
		return ((n - low[0]) * 0.55 + sin(TAU * (240.0 + 170.0 * t) * t) * 0.12) * swell)
	streams["giggle"] = _make(0.86, func(t: float) -> float:
		# Fünf kurze „ha“, jedes etwas tiefer und leiser
		var i := mini(int(t / 0.16), 4)
		var lt := t - i * 0.16
		var f := (560.0 - 38.0 * i) * (1.0 - lt * 0.9)
		var voice := sin(TAU * f * lt) * 0.6 + sin(TAU * f * 2.0 * lt) * 0.28 + sin(TAU * f * 3.0 * lt) * 0.14
		var env := minf(lt * 60.0, 1.0) * exp(-lt * 17.0)
		return (voice + _noise() * 0.12) * env * (1.0 - i * 0.12))
	var ph := [0.0]
	streams["deflate"] = _make(1.15, func(t: float) -> float:
		# Luftballon: flatternder Ton, der abrutscht
		var f := lerpf(290.0, 95.0, t / 1.15) * (1.0 + 0.16 * sin(TAU * 13.0 * t))
		ph[0] = fmod(ph[0] + f / RATE, 1.0)
		var flap := 1.0 if ph[0] < 0.32 else -0.35
		return (flap * 0.42 + _noise() * 0.22) * minf(t * 40.0, 1.0) * minf((1.15 - t) * 3.5, 1.0))


## Dartpfeil schlägt in die Scheibe: kurzer dumpfer Schlag, dann zittert der Schaft nach.
func _make_darts() -> void:
	streams["dart"] = _make(0.30, func(t: float) -> float:
		var knock := sin(TAU * (150.0 + 260.0 * exp(-t * 90.0)) * t) * exp(-t * 42.0)
		var fibre := _noise() * exp(-t * 210.0) * 0.8
		var shaft := sin(TAU * 1180.0 * t) * sin(TAU * 31.0 * t) * exp(-t * 15.0) * 0.10
		return knock * 0.9 + fibre + shaft)


## Spielautomat: Hebel, Walze rastet ein, Gewinnmelodie, Münzen und das kleine „schade“.
func _make_casino() -> void:
	streams["slot_lever"] = _make(0.42, func(t: float) -> float:
		var ratchet := _noise() * exp(-fmod(t, 0.045) * 130.0) * (1.0 if t < 0.2 else 0.0)
		var spring := sin(TAU * (190.0 + 900.0 * maxf(t - 0.2, 0.0)) * t) * exp(-absf(t - 0.22) * 16.0) * 0.5
		return ratchet * 0.6 + spring)
	streams["slot_stop"] = _make(0.16, func(t: float) -> float:
		return (sin(TAU * 210.0 * t) * 0.7 + sin(TAU * 1480.0 * t) * 0.3 * exp(-t * 60.0) + _noise() * 0.5 * exp(-t * 120.0)) * exp(-t * 26.0))
	streams["slot_lose"] = _make(0.4, func(t: float) -> float:
		var f := 330.0 if t < 0.16 else 247.0
		var lt := t if t < 0.16 else t - 0.16
		return (sin(TAU * f * t) + 0.3 * sin(TAU * f * 2.0 * t)) * exp(-lt * 11.0) * 0.5)
	var tune := [523.25, 659.25, 783.99, 1046.5, 783.99, 1046.5, 1318.5]
	streams["slot_win"] = _make(1.0, func(t: float) -> float:
		var i := mini(int(t / 0.095), tune.size() - 1)
		var lt := t - i * 0.095
		var f: float = tune[i]
		return (sin(TAU * f * lt) + 0.45 * sin(TAU * f * 2.0 * lt) + 0.2 * sin(TAU * f * 3.01 * lt)) * exp(-lt * (6.0 if i == tune.size() - 1 else 9.0)) * 0.45)
	# Münzregen: viele kurze metallische Schläge, die langsam weniger werden
	var hits: Array = []
	for i in 34:
		hits.append([1.7 * pow(_rng.randf(), 1.4), _rng.randf_range(2300.0, 4200.0), _rng.randf_range(0.25, 0.6)])
	streams["slot_coins"] = _make(1.9, func(t: float) -> float:
		var sum := 0.0
		for h: Array in hits:
			var lt: float = t - h[0]
			if lt >= 0.0 and lt < 0.25:
				sum += (sin(TAU * h[1] * lt) + 0.6 * sin(TAU * h[1] * 1.51 * lt)) * h[2] * exp(-lt * 26.0)
		return sum * 0.4)


## Tresen: Schluck, Schluckauf und Gläser.
func _make_bar() -> void:
	var gulp := [0.0]
	streams["gulp"] = _make(0.42, func(t: float) -> float:
		# Zwei Schlucke: ein Blubb, der nach oben zieht, mit etwas Rauschen davor
		var lt := t if t < 0.2 else t - 0.2
		gulp[0] = fmod(gulp[0] + (150.0 + 1500.0 * lt * lt * 14.0) / RATE, 1.0)
		var body := sin(TAU * gulp[0]) * minf(lt * 70.0, 1.0) * exp(-lt * 19.0)
		return body * (0.9 if t < 0.2 else 0.65) + _noise() * 0.07 * exp(-lt * 60.0))
	var hic := [0.0]
	streams["hiccup"] = _make(0.3, func(t: float) -> float:
		# „Hick“: Stimme schnellt hoch und reißt hart ab
		hic[0] = fmod(hic[0] + lerpf(330.0, 980.0, clampf(t / 0.09, 0.0, 1.0)) / RATE, 1.0)
		var voice := sin(TAU * hic[0]) * 0.65 + sin(TAU * 2.0 * hic[0]) * 0.3 + sin(TAU * 3.0 * hic[0]) * 0.15
		var cut := minf(t * 90.0, 1.0) * (1.0 if t < 0.1 else exp(-(t - 0.1) * 85.0))
		return voice * cut + _noise() * 0.16 * exp(-absf(t - 0.105) * 70.0))
	streams["glass"] = _make(0.7, func(t: float) -> float:
		# Glas auf Holz: heller Klang über einem kurzen dumpfen Schlag
		var ring := sin(TAU * 2140.0 * t) * 0.5 + sin(TAU * 3570.0 * t) * 0.3 * exp(-t * 8.0) + sin(TAU * 5210.0 * t) * 0.16 * exp(-t * 18.0)
		return ring * exp(-t * 9.0) * 0.5 + sin(TAU * 170.0 * t) * exp(-t * 48.0) * 0.6)


## Whiteboard: Filzstift auf glatter Fläche, reibender Schwamm (beide als Schleife), Kappe ab und auf.
func _make_board() -> void:
	# Der Filz haftet und rutscht: ein hoher, unruhiger Ton über leisem Kratzen
	var ph := [0.0, 0.0, 0.0]
	streams["pen_squeak"] = _seamless(_make(1.2 + LOOP_FADE, func(t: float) -> float:
		var wander := sin(TAU * 2.5 * t) * 0.05 + sin(TAU * 5.8 * t + 1.0) * 0.035
		ph[0] = fmod(ph[0] + 2150.0 * (1.0 + wander) / RATE, 1.0)
		ph[1] += (_noise() - ph[1]) * 0.5
		ph[2] += (ph[1] - ph[2]) * 0.2
		var chirp := maxf(sin(TAU * 3.3 * t) * 0.6 + sin(TAU * 7.5 * t + 0.7) * 0.5, 0.0)
		return sin(TAU * ph[0]) * 0.22 * chirp + sin(TAU * ph[0] * 2.0) * 0.05 * chirp + (ph[1] - ph[2]) * 0.42))
	var rub := [0.0, 0.0]
	streams["board_rub"] = _seamless(_make(1.0 + LOOP_FADE, func(t: float) -> float:
		rub[0] += (_noise() - rub[0]) * 0.24
		rub[1] += (rub[0] - rub[1]) * 0.06
		return (rub[0] - rub[1]) * (1.5 + 0.45 * sin(TAU * 6.0 * t)) + sin(TAU * 310.0 * t + 3.0 * sin(TAU * 3.0 * t)) * 0.03))
	streams["cap_off"] = _make(0.13, func(t: float) -> float:
		return sin(TAU * (430.0 + 3600.0 * t) * t) * exp(-t * 36.0) * 0.8 + _noise() * exp(-t * 260.0) * 0.4)
	streams["cap_on"] = _make(0.1, func(t: float) -> float:
		var click := (sin(TAU * 1650.0 * t) * 0.5 + _noise() * 0.5) * exp(-t * 130.0)
		return click + sin(TAU * (520.0 - 1500.0 * t) * t) * exp(-t * 48.0) * 0.55)


## Dateien einlesen. Exportierte Spiele enthalten nur noch die .import-Einträge, daher über sie suchen.
func _load_files() -> void:
	var found := {}   # Name → {"ogg": {Nummer: Pfad}, "wav": …}
	for file in ResourceLoader.list_directory(AUDIO_DIR):
		var ext := file.get_extension()
		if ext != "ogg" and ext != "wav":
			continue
		var base := file.get_basename()
		var nr := 1
		var cut := base.rfind("_")
		if cut > 0 and base.substr(cut + 1).is_valid_int():
			nr = base.substr(cut + 1).to_int()
			base = base.left(cut)
		var kinds: Dictionary = found.get_or_add(base, {})
		(kinds.get_or_add(ext, {}) as Dictionary)[nr] = AUDIO_DIR + file
	for sound: String in found:
		var ext := "ogg" if (found[sound] as Dictionary).has("ogg") else "wav"
		var files: Dictionary = found[sound][ext]
		var list: Array[AudioStream] = []
		var numbers := files.keys()
		numbers.sort()
		for nr: int in numbers:
			var st := load(files[nr]) as AudioStream
			if st:
				list.append(st)
		if list.is_empty():
			continue
		streams[sound] = list[0]
		_gain[sound] = FILE_GAIN.get(sound, GAIN_OGG if ext == "ogg" else GAIN_WAV)
		if list.size() > 1:
			_variants[sound] = list


## Klang einer Schleife für einen eigenen Spieler (hum, skid, gravel); headless null.
func loop(sound: String) -> AudioStream:
	return null if _mute else streams.get(sound)


## Geräusch an einer Position abspielen (ohne Position: direkt im Ohr). Headless hört niemand zu, und
## Klänge, die beim Beenden noch laufen, meldet Godot dort als „still in use“: dann bleibt es still.
func play(sound: String, pos: Variant = null, volume_db := 0.0, pitch := 1.0) -> void:
	if _mute or not streams.has(sound):
		return
	var now := Time.get_ticks_msec() / 1000.0
	var last: Array = _last.get(sound, [-1.0, -1])
	if now - float(last[0]) < REPEAT_GAP:
		return
	var stream: AudioStream = streams[sound]
	var pick := 0
	if _variants.has(sound):
		var list: Array = _variants[sound]
		pick = randi() % list.size()
		if pick == int(last[1]):
			pick = (pick + 1) % list.size()
		stream = list[pick]
	_last[sound] = [now, pick]
	if not TONAL.has(sound):
		pitch *= randf_range(1.0 - JITTER, 1.0 + JITTER)
	volume_db += float(_gain.get(sound, 0.0))
	if pos == null:
		var flat := _voice(_pool_2d) as AudioStreamPlayer
		flat.stream = stream
		flat.volume_db = volume_db
		flat.pitch_scale = pitch
		flat.play()
		_started[flat] = now
		return
	var p := _voice(_pool) as AudioStreamPlayer3D
	p.stream = stream
	p.global_position = pos
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()
	_started[p] = now


## Freie Stimme, sonst die, die am längsten spielt (das neue Geräusch ist fast immer wichtiger).
func _voice(pool: Array) -> Node:
	var oldest: Node = pool[0]
	for p: Node in pool:
		if not p.get("playing"):
			return p
		if float(_started.get(p, 0.0)) < float(_started.get(oldest, 0.0)):
			oldest = p
	return oldest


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


## Schleife ohne Naht: Das letzte Stück wird in den Anfang geblendet und abgeschnitten.
func _seamless(s: AudioStreamWAV) -> AudioStreamWAV:
	var d := s.data
	var fade := int(LOOP_FADE * RATE)
	var end := d.size() / 2 - fade
	for i in fade:
		var v := lerpf(d.decode_s16((end + i) * 2), d.decode_s16(i * 2), float(i) / fade)
		d.encode_s16(i * 2, int(v))
		d.encode_s16((end + i) * 2, int(v))
	s.data = d
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = end
	return s
