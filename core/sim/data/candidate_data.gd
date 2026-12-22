class_name CandidateData
extends Resource
## Eine Person, die man einstellen kann.

@export var id: StringName
@export var display_name := ""
## researcher oder sales (siehe Staff)
@export var role: StringName = &"researcher"
## Können 1–5
@export_range(1, 5) var skill := 3
## Monatsgehalt in Euro
@export var salary := 3000.0
## Anfangsmotivation 0–1
@export_range(0.0, 1.0) var motivation := 0.8
@export var traits: PackedStringArray = []
## Fachgebiet als Tech-Tree-Ast (architecture, data …): dort forscht die Person doppelt so schnell
@export var specialty: StringName
## Wann die Person auftaucht: released, training, seed, conference, favor (Gefallen) oder leer (sofort)
@export var unlock: StringName
## Kurzer Steckbrief für den Laptop
@export_multiline var bio := ""
