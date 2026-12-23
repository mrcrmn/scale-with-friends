class_name HatData
extends Resource
## Ein Hut für den Blob. Die Form liefert assets/models/hats.glb, je nach `shape`.

@export var id: StringName
@export var display_name := ""
## Wie man ihn bekommt, solange er gesperrt ist
@export var hint := ""
## Meilenstein aus GameSim.milestone_flags(); leer = ab Start verfügbar
@export var unlock: StringName
## cap, beanie, party, crown, headset, propeller
@export var shape: StringName
## Modell in assets/models/, in dem die Form steht
@export var file := "hats.glb"
@export var color := Color.WHITE
@export var accent := Color.WHITE
## Reihenfolge in der Auswahl
@export var order := 0
