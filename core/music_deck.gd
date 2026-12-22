class_name MusicDeck
extends AudioStreamPlayer
## Ein Plattenspieler für Musik: Stück starten, weich ein- und ausblenden, leiser stellen.
## Zwei davon ergeben eine Überblendung.

## Das Stück ist von selbst zu Ende (nicht, wenn es ausgeblendet wurde).
signal ended

const BASE_DB := -12.0      ## Musik liegt unter den Geräuschen
const LOOP_TIME := 200.0    ## s: Eine Schleife hört danach auf, damit auch sie Pausen macht
const LOOP_FADE := 5.0

var track: MusicTrack
var mood := &""             ## Stimmung, für die das Stück ausgesucht wurde
var duck_db := 0.0
var leaving := false        ## wird gerade ausgeblendet
var _level := 0.0
var _speed := 0.0           ## Änderung von _level je Sekunde
var _age := 0.0
var _own_end := false


func _init() -> void:
	finished.connect(_on_finished)


func start(t: MusicTrack, sound: AudioStream, for_mood := &"", from := 0.0, fade := 0.0) -> void:
	drop()
	track = t
	mood = for_mood
	stream = t.prepare(sound)
	_level = 0.0 if fade > 0.0 else 1.0
	_speed = 1.0 / fade if fade > 0.0 else 0.0
	_apply()
	play(from)


func leave(seconds: float) -> void:
	if active():
		leaving = true
		_own_end = false
		_speed = -1.0 / maxf(seconds, 0.01)


## Spielt noch für sich, also ohne dass ihm ein anderes Stück folgen soll.
func active() -> bool:
	return track != null and (not leaving or _own_end)


func tick(dt: float) -> void:
	if track == null:
		return
	_level = clampf(_level + _speed * dt, 0.0, 1.0)
	_age += dt
	if track.loop and not leaving:
		if track.loop_end > 0.0 and not stream is AudioStreamWAV and get_playback_position() >= track.loop_end:
			seek(track.loop_start)
		if _age >= LOOP_TIME:
			leave(LOOP_FADE)
			_own_end = true
	if leaving and _level <= 0.0:
		var own := _own_end
		drop()
		if own:
			ended.emit()
	else:
		_apply()


func drop() -> void:
	stop()
	stream = null
	track = null
	leaving = false
	_age = 0.0
	_own_end = false


## Sinuskurve: Beim Überblenden bleibt die Summe gleich laut.
func _apply() -> void:
	volume_linear = sin(_level * PI * 0.5) * db_to_linear(BASE_DB + track.gain_db + duck_db)


func _on_finished() -> void:
	var own := active()
	drop()
	if own:
		ended.emit()
