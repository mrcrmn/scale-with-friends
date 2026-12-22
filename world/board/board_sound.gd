class_name BoardSound
extends Node3D
## Geräusche an der Malfläche: Der Stift quietscht nach Tempo, der Schwamm reibt. Zwei Schleifen, die
## nur laufen, solange sich etwas bewegt; die Klänge selbst rechnet Sfx._make_board().

const HUSH := 7.0                  ## 1/s; so schnell wird es nach dem letzten Strich still

var _players: Array[AudioStreamPlayer3D] = []      ## 0 Stift, 1 Schwamm
var _speed := PackedFloat32Array([0, 0])
var _loud := PackedFloat32Array([0, 0])


func _init() -> void:
	name = "Klang"


func _ready() -> void:
	set_process(false)
	if Args.is_headless():
		return
	for sound: String in ["pen_squeak", "board_rub"]:
		var p := AudioStreamPlayer3D.new()
		p.stream = Sfx.streams.get(sound)
		p.unit_size = 2.2
		p.max_distance = 18.0
		p.volume_db = -60.0
		if AudioServer.get_bus_index(&"World") >= 0:
			p.bus = &"World"
		add_child(p)
		_players.append(p)


## Hier wird mit diesem Tempo (m/s) gemalt oder gewischt; ohne neuen Aufruf verklingt es.
func scratch(at: Vector3, wipes: bool, speed: float) -> void:
	if _players.is_empty():
		return
	var i := int(wipes)
	_speed[i] = maxf(_speed[i], speed)
	_players[i].global_position = at
	set_process(true)


func _process(delta: float) -> void:
	var quiet := true
	for i in _players.size():
		var goal := clampf(_speed[i] / (0.9 if i == 0 else 1.3), 0.0, 1.0)
		_loud[i] = lerpf(_loud[i], goal, 1.0 - exp(-(24.0 if goal > _loud[i] else 14.0) * delta))
		_speed[i] = move_toward(_speed[i] * exp(-HUSH * delta), 0.0, delta * 0.4)
		var p := _players[i]
		if _loud[i] < 0.01 and _speed[i] <= 0.0:
			_loud[i] = 0.0
			p.stop()
			continue
		quiet = false
		if not p.playing:
			p.play(randf() * 0.5)
		p.volume_db = linear_to_db(_loud[i]) - (15.0 if i == 0 else 9.0)
		p.pitch_scale = (0.8 + 0.5 * _loud[i]) if i == 0 else (0.75 + 0.4 * _loud[i])
	if quiet:
		set_process(false)
