class_name BoatSound
extends Node3D
## Klang eines Boots: Motor aus zwei Schleifen (langsam und schnell gedreht, tools/build_boat_sound.py), dazu
## Wasser am Rumpf, das mit dem Tempo lauter wird. Beim Tretboot platscht das Schaufelrad.

const DIR := "res://assets/audio/boats/"
## Je Antrieb: Dateien, Drehzahl der Aufnahme, Lautstärke (dB)
const LAYERS := {
	BoatTuning.Kind.OUTBOARD: [["outboard_low", 1500.0, -13.0], ["outboard_high", 4600.0, -10.0]],
	BoatTuning.Kind.SHAFT: [["diesel_low", 700.0, -9.0], ["diesel_high", 2300.0, -7.0]],
	BoatTuning.Kind.PEDAL: [],
}
const HEARD := 140.0
const SILENT := -70.0

var _layers: Array[AudioStreamPlayer3D] = []
var _water: AudioStreamPlayer3D
var _kind: BoatTuning.Kind
var _mute := DisplayServer.get_name() == "headless"
var _on := 0.0
var _splash := 0.0
var _rpm := 0.0


func _init(kind: BoatTuning.Kind) -> void:
	_kind = kind
	name = "Klang"
	if _mute:
		return
	for layer: Array in LAYERS[kind]:
		_layers.append(_player(layer[0], 7.0))
	_water = _player("water", 5.0)


func _player(file: String, unit: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = loop(file)
	p.unit_size = unit
	p.max_distance = HEARD
	p.panning_strength = 0.6
	p.volume_db = SILENT
	p.bus = Sfx.BUS_WORLD
	add_child(p)
	return p


static func loop(file: String) -> AudioStreamWAV:
	var s := load(DIR + file + ".wav") as AudioStreamWAV
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = s.data.size() / 2
	return s


func update(dt: float, boat: Boat, far: float) -> void:
	run(dt, boat.drive.running and not boat.resting, boat.drive.rpm, absf(boat.drive.lever), boat.speed if boat.hull.wet > 0.02 else 0.0, far)
	if _kind == BoatTuning.Kind.PEDAL and absf(boat.drive.spin) > 0.12 and far < 40.0:
		_splash -= dt * absf(boat.drive.spin) * 3.2
		if _splash <= 0.0:
			_splash = 1.0
			Sfx.play("slosh", boat.global_position, -20.0, 1.5)
	if boat.drive.clunk and far < 30.0:
		Sfx.play("latch", boat.global_position, -14.0, 0.7)


## Auch für den Bootsverkehr: rpm Drehzahl, gas 0–1, speed m/s.
func run(dt: float, on: bool, rpm: float, gas: float, speed: float, far: float) -> void:
	if _mute:
		return
	_on = move_toward(_on, 1.0 if on else 0.0, dt * 2.5)
	_rpm = lerpf(_rpm, rpm, 1.0 - exp(-12.0 * dt))
	var near := far < HEARD
	var layers: Array = LAYERS[_kind]
	for i in _layers.size():
		var base: float = layers[i][1]
		var mid: float = clampf(inverse_lerp(float(layers[0][1]), float(layers[1][1]), _rpm), 0.0, 1.0)
		var share := sqrt(mid if i == 1 else 1.0 - mid) * _on * lerpf(0.62, 1.0, gas)
		_level(_layers[i], share if near else 0.0, layers[i][2])
		_layers[i].pitch_scale = clampf(_rpm / base, 0.35, 2.4)
	var rush := smoothstep(0.4, 9.0, absf(speed))
	_level(_water, rush if near else 0.0, -11.0)
	_water.pitch_scale = lerpf(0.75, 1.25, rush)


static func _level(p: AudioStreamPlayer3D, share: float, db: float) -> void:
	if share < 0.01:
		if p.playing:
			p.stop()
		return
	p.volume_db = db + linear_to_db(share)
	if not p.playing:
		p.play(randf() * 0.5)
