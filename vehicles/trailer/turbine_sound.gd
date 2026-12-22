class_name TurbineSound
extends Node3D
## Klang einer Gasturbine: tiefes Grollen und Singen als Schleifen (tools/build_turbine_sound.py), nach
## Drehzahl gemischt. Hoch- und Auslaufen hört man als Gleiten der Tonhöhe, das dauert ein paar Sekunden.

const DIR := "res://assets/audio/turbine/"
const FAR := 170.0

var spin := 0.0                        ## 0 steht, 0,62 Leerlauf, 1 Volllast
var _players: Array[AudioStreamPlayer3D] = []


func _ready() -> void:
	for file: String in ["rumble", "whine"]:
		var s := (load(DIR + file + ".wav") as AudioStreamWAV).duplicate() as AudioStreamWAV
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.mix_rate * 4.0)
		var p := AudioStreamPlayer3D.new()
		p.stream = s
		p.bus = &"World" if AudioServer.get_bus_index(&"World") >= 0 else &"Master"
		p.unit_size = 7.0 if file == "rumble" else 4.0
		p.max_distance = FAR
		p.max_db = 0.0
		add_child(p)
		_players.append(p)


func follow(now: float) -> void:
	spin = now
	for i in _players.size():
		var p := _players[i]
		var loud := smoothstep(0.02, 0.6, spin) * lerpf(0.55, 1.0, clampf((spin - 0.6) / 0.4, 0.0, 1.0))
		if loud < 0.01:
			if p.playing:
				p.stop()
			continue
		if not p.playing:
			p.play(randf() * 3.0)
		p.volume_db = linear_to_db(loud) + (2.0 if i == 0 else -7.0)
		p.pitch_scale = lerpf(0.55, 1.0, spin) if i == 0 else lerpf(0.28, 1.12, spin)
