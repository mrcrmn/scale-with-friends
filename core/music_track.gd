class_name MusicTrack
extends Resource
## Ein Musikstück als Daten (data/music/*.tres): Datei, Nennung, Stimmungen, Pegel und Schleife.
## Die Datei darf fehlen: Dann ist available() false, und das Spiel übergeht den Eintrag.

const DIR := "res://assets/audio/music/"
const ENDINGS: Array[String] = ["ogg", "mp3", "wav"]

@export var enabled := true                 ## false = als läge keine Datei da: So nimmt man ein Stück heraus
@export var file := ""                      ## Dateiname in DIR ohne Endung
@export var title := ""
@export var artist := ""
@export var license := "CC0 1.0"
@export var source := ""                    ## Seite des Stücks oder das Skript, das es erzeugt
@export var moods: Array[StringName] = []   ## Stimmungen aus MusicDirector.MOODS
@export_range(-24.0, 12.0, 0.5) var gain_db := 0.0
@export var loop := false                   ## Schleife statt einmal durchspielen
@export var loop_start := 0.0               ## s, hierhin springt die Schleife zurück
@export var loop_end := 0.0                 ## s, 0 = Ende der Datei

## Klang aus dem Speicher statt aus einer Datei (Tests)
var stream: AudioStream


## Pfad der vorhandenen Datei, egal mit welcher Endung; leer, wenn sie fehlt.
func path() -> String:
	if file != "":
		for ending in ENDINGS:
			var p := "%s%s.%s" % [DIR, file, ending]
			if ResourceLoader.exists(p):
				return p
	return ""


func available() -> bool:
	return enabled and (stream != null or path() != "")


## Stellt die Schleife am Klang ein; die Importeinstellung der Datei spielt dadurch keine Rolle.
func prepare(s: AudioStream) -> AudioStream:
	if s is AudioStreamWAV:
		var wav := s as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
		wav.loop_begin = int(loop_start * wav.mix_rate)
		wav.loop_end = int((loop_end if loop_end > 0.0 else wav.get_length()) * wav.mix_rate)
	elif s is AudioStreamOggVorbis or s is AudioStreamMP3:
		s.set("loop", loop)
		s.set("loop_offset", loop_start)
	return s


## Text der Einblendung
func credit() -> String:
	return title if artist == "" else "%s – %s" % [title, artist]
