class_name DialogData
extends Resource
## Was eine Figur zu sagen hat (data/dialogs/<id>.tres). Bewohner heißen wie ihre Geschichte in
## Stories, Leute an Läden nach Ort und Tätigkeit (cafe_serve), im Stadtbild nach Rolle (city_kid).

const DIR := "res://data/dialogs/%s.tres"

@export var id: StringName
## Name über dem Untertitel, bei Haushalten je Person einer (wie in Stories „people“)
@export var names: PackedStringArray
@export var lines: Array[DialogLine] = []
## Was man hier kaufen kann (als Antwort im Gespräch)
@export var wares: Array[CatalogEntry] = []
## Tonhöhe der Stimme
@export_range(0.4, 2.0) var voice := 1.0


static func of(dialog: StringName) -> DialogData:
	var path := DIR % dialog
	return load(path) as DialogData if dialog != &"" and ResourceLoader.exists(path) else null


func name_of(who: int) -> String:
	return names[clampi(who, 0, names.size() - 1)] if not names.is_empty() else ""
