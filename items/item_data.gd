class_name ItemData
extends Resource
## Grunddaten eines Gegenstands. Konkrete Werte liegen als .tres in data/.

enum Category { TOOL, PART, LARGE }

@export var id: StringName
@export var display_name := ""
@export_multiline var description := ""
@export var category: Category = Category.PART
@export var color := Color.WHITE
@export var weight_kg := 1.0
## Abmessungen in Metern (für Kollision und Platzhaltergrafik)
@export var size := Vector3(0.3, 0.1, 0.2)
## Listenpreis in Euro (0 = nicht käuflich)
@export var price := 0
## Name des UI-Icons aus assets/ui/icons (ohne Endung), leer = Farbfeld als Ersatz
@export var icon := ""
## Großes, das ein Mitfahrer im Van auf dem Schoß halten kann
@export var lap := false
## So liegt er in der Hand; leer = nach Art oder Form (siehe GripData.of)
@export var grip: GripData


func is_small() -> bool:
	return category != Category.LARGE


## Art des Gegenstands (screwdriver, gpu …). Gleiche Arten teilen sich den Griff.
func kind() -> StringName:
	return &""
