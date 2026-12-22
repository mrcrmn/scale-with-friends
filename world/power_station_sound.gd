class_name PowerStationSound
extends Node3D
## Klang des Kraftwerks: Brummen der Turbine, Rauschen der Kühltürme, Hupe der Notabschaltung, Tropfen in
## der Ruine, Baustelle. Schleifen aus tools/build_power_station_sound.py (assets/audio/power_station/).

const DIR := "res://assets/audio/power_station/"
const SILENT := -60.0
## Name → Ort, Lautstärke (dB), volle Lautstärke bis (m), hörbar bis (m)
const SPOTS := {
	&"turbine": [Vector3(0, 3, 32), 0.0, 9.0, 170.0],
	&"cascade": [Vector3(-17, 6, -26), -5.0, 11.0, 150.0],
	&"siren": [Vector3(2, 15, 30), -6.0, 22.0, 420.0],
	&"ruin": [Vector3(-10, 4, 30), -8.0, 9.0, 55.0],
	&"site": [Vector3(16, 8, 12), -7.0, 12.0, 160.0],
}

var _players := {}
var _level := {&"turbine": 0.0, &"cascade": 0.0, &"siren": 0.0, &"ruin": 0.0, &"site": 0.0}


func _init() -> void:
	name = "Klang"


func _ready() -> void:
	for id: StringName in SPOTS:
		var spot: Array = SPOTS[id]
		var p := AudioStreamPlayer3D.new()
		var wav := (load(DIR + id + ".wav") as AudioStreamWAV).duplicate() as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = roundi(wav.get_length() * wav.mix_rate)
		p.stream = wav
		p.position = spot[0]
		p.unit_size = spot[2]
		p.max_distance = spot[3]
		p.volume_db = SILENT
		p.attenuation_filter_cutoff_hz = 9000.0
		p.bus = &"World"
		add_child(p)
		_players[id] = p


func show_state(state: StringName, amount: float) -> void:
	_level[&"ruin"] = 1.0 if state == PowerStation.RUIN else 0.0
	_level[&"site"] = 1.0 if state == PowerStation.BUILDING and amount < PowerStationLook.HANDOVER else 0.0


## Lautstärken nach Drehzahl, Dampf und Alarm (je 0–1); stumme Schleifen laufen nicht.
func mix(spin: float, steam: float, alarm: float) -> void:
	_level[&"turbine"] = spin
	_level[&"cascade"] = steam
	_level[&"siren"] = alarm
	for id: StringName in _players:
		var p: AudioStreamPlayer3D = _players[id]
		var level: float = _level[id]
		if level < 0.01:
			if p.playing:
				p.stop()
			continue
		if not p.playing:
			p.play(randf() * p.stream.get_length() if id != &"siren" else 0.0)
		p.volume_db = float(SPOTS[id][1]) + linear_to_db(level)
	(_players[&"turbine"] as AudioStreamPlayer3D).pitch_scale = 0.45 + 0.55 * maxf(spin, 0.01)
