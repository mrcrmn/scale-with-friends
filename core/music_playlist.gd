class_name MusicPlaylist
extends RefCounted
## Alle vorhandenen Stücke und die Wahl des nächsten: zufällig, aber nie zweimal dasselbe
## hintereinander, solange es für die Stimmung ein anderes gibt.

const DIR := "res://data/music/"

var tracks: Array[MusicTrack] = []
var last: MusicTrack
var _rng := RandomNumberGenerator.new()


## Einträge ohne Datei fallen hier heraus.
func _init(list: Array[MusicTrack] = [], seed_value := 0) -> void:
	for t in list:
		if t.available():
			tracks.append(t)
	if seed_value != 0:
		_rng.seed = seed_value


## Alle Einträge aus data/music/, auch die ohne Datei.
static func catalog() -> Array[MusicTrack]:
	var out: Array[MusicTrack] = []
	for f in ResourceLoader.list_directory(DIR):
		if f.ends_with(".tres"):
			var t := load(DIR + f) as MusicTrack
			if t:
				out.append(t)
	return out


## Stücke für diese Stimmung, sonst die der nächsten passenden (MusicDirector.FALLBACK).
func for_mood(mood: StringName) -> Array[MusicTrack]:
	var out := tracks.filter(func(t: MusicTrack) -> bool: return mood in t.moods)
	if out.is_empty() and MusicDirector.FALLBACK.has(mood):
		return for_mood(MusicDirector.FALLBACK[mood])
	return out


## Nächstes Stück für diese Stimmung oder null, wenn es keins gibt.
func pick(mood: StringName) -> MusicTrack:
	var list := for_mood(mood)
	if list.is_empty():
		return null
	if list.size() > 1:
		list.erase(last)
	last = list[_rng.randi_range(0, list.size() - 1)]
	return last
