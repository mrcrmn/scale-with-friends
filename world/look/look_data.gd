class_name LookData
extends Resource
## Ein Grafik-Look: seine beiden Shader und wie er Licht und Luft verschiebt. Die Faktoren
## multiplizieren die Werte aus DayNight; die Vorgaben hier sind neutral, das ist „Classic“.
## Die Looks liegen als .tres in data/looks/ (LookSwitch.IDS gibt die Reihenfolge vor).

@export var id := &"classic"
@export var display_name := "Classic"
## Ein Satz für die Einstellungen (englisch, wird übersetzt)
@export var blurb := "The game as you know it."
## Licht auf allen Flächen: .gdshaderinc, der an die Stelle von look.gdshaderinc tritt; leer = wie bisher
@export_file("*.gdshaderinc") var surface := ""
## Durchgang über das fertige Bild vor allem Durchsichtigen: Linien, Pinselkanten, Fernunschärfe; leer = keiner
@export_file("*.gdshader") var screen := ""

## Nahtloses Muster (Daumenabdrücke, Pinselstriche), in den Shadern als look_pattern; leer = keins
@export_file("*.png") var pattern := ""

@export_group("Licht")
@export var sun := 1.0
@export var sun_tint := Color.WHITE
@export var dusk_tint := Color.WHITE
@export var moon := 1.0
@export var ambient := 1.0
@export var ambient_night := 1.0
@export var exposure := 1.0
@export var exposure_night := 1.0

@export_group("Bild")
@export var contrast := 1.0
@export var saturation := 1.0
## Dunkle Ecken (SSAO): Kraft, Weite und wie sehr sie auch in der Sonne zu sehen sind
@export var corners := 1.0
@export var corner_radius := 1.0
@export var corners_in_sun := 1.0

@export_group("Himmel und Ferne")
@export var sky_tint := Color.WHITE
@export var clouds := 1.0
@export var veil := 1.0
@export var haze_tint := Color.WHITE
@export var haze_begin := 1.0
@export var haze_end := 1.0
