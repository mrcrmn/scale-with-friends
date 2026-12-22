class_name PaintData
extends Resource
## Eine Lackart (data/paints/*.tres): Muster und die Farben, aus denen sie wählt. Welche Typen sie
## tragen, steht in CarData.paints.

## Reihenfolge wie in car_paint.gdshader
enum Pattern { SOLID, ROOF, LOWER, STRIPES, BAND, CHECKER, SWOOSH, DOTS, WOODY, PATCHES, FADE, FLAMES, HAZARD, PIXELS }

@export var id: StringName
@export var display_name := ""
@export var pattern := Pattern.SOLID
@export var weight := 1.0                       ## Häufigkeit unter den Lacken eines Typs

@export var mains: PackedColorArray             ## Hauptfarbe
@export var seconds: PackedColorArray           ## Dach, untere Hälfte, Streifen; beim Transporter der Koffer
@export var accents: PackedColorArray           ## feine Linien, Nabenkappen, Emblem
@export var gloss := PackedFloat32Array([0.3])  ## 0 matt – 1 glänzend
@export var rims: Array[StringName] = []        ## nur diese Felgen (leer = alle des Typs)
@export var rim_colors: PackedColorArray

@export var wears: Array[StringName] = []       ## dieses Zubehör trägt der Lack immer (Taxischild)
@export var care := 0.0                         ## gepflegt: 1 = immer sauber, ohne Beulen und Aufkleber
@export var side_text := ""                     ## Schriftzug an den Seiten (Eigenname, wird nicht übersetzt)
@export var front_text := ""                    ## Anzeige vorn (Buslinie)
@export var roof_text := ""                     ## Dachschild
@export var greetings: PackedStringArray        ## statt front_text: jedes Auto zeigt einen davon
@export var farewells: PackedStringArray        ## dasselbe am Heck
@export var text_color := Color("3b3a4a")


## Verschiedene Farbkombinationen (ohne Felgen und Glanz).
func combinations() -> int:
	return maxi(1, mains.size()) * maxi(1, seconds.size() if pattern != Pattern.SOLID else 1)
