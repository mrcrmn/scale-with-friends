class_name VariantFamily
extends Resource
## Alle Ausführungen eines Gegenstands und seine Farbreihen je Umgebung (data/variants/<id>.tres).

@export var id: StringName
@export var near := 16.0                   ## so weit sieht eine Form sich nach gleichen Nachbarn um (m)
@export var forms: Array[VariantForm] = []
## In einem Gebiet dieser Größe (m) kommen höchstens „variety“ Formen vor (0 = alle): Jedes Wäldchen
## bekommt so sein eigenes Gesicht, und es bleibt bei wenigen Zeichenaufrufen je Kachel
@export var region := 0.0
@export var variety := 0
## Umgebung → Farbreihe, &"" = überall sonst; mehrfach genannte Farben kommen öfter vor
@export var colors: Dictionary[StringName, PackedColorArray] = {}
@export var tone := 0.0                    ## so weit schwankt die Helligkeit einer Farbe von Stück zu Stück


func form(piece: StringName) -> VariantForm:
	for f in forms:
		if f.piece == piece:
			return f
	return null
