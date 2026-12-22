class_name GroundSurface
extends Resource
## Ein Bodenbelag: wie er aussieht (paved.gdshader), wie er altert und wie er sich fährt.
## Die Dateien liegen in data/surfaces/, Surfaces lädt sie und gibt sie an den Shader weiter.
## Farben stehen hier wie überall als Palettenton; umgerechnet wird beim Hochladen.

enum Pattern {
	ASPHALT,       ## Körnung, Fahrspuren, Risse
	TILES,         ## Platten und Pflaster im Raster
	STONES,        ## unregelmäßige, gewölbte Steine
	LOOSE,         ## Schotter und Erde
}

@export var id: StringName
@export var display_name := ""
@export_group("Farbe")
@export var color := Color.GRAY
@export var accent := Color.GRAY           ## zweiter Ton: Nachbarstein, Körnung
@export var aged := Color.GRAY             ## dorthin bleicht oder verschmutzt er mit den Jahren
@export var joint := Color.DIM_GRAY        ## Fugen und Risse
@export_range(0.0, 1.0) var roughness := 0.9
@export_group("Struktur")
@export var pattern := Pattern.ASPHALT
@export var cell := Vector2.ONE            ## Größe eines Steins quer und längs (Meter)
@export_range(0.0, 0.5) var stagger := 0.0 ## Versatz jeder zweiten Reihe
@export var joint_width := 0.02
@export_range(0.0, 1.0) var relief := 0.3  ## wie plastisch Steine und Körner wirken
@export_group("Alterung")
@export_range(0.0, 1.0) var cracks := 0.0  ## Netzrisse bei vollem Alter
@export_range(0.0, 1.0) var moss := 0.0    ## so weit wächst es in den Fugen
@export var fray := 0.05                   ## so unregelmäßig ist der Rand zum Gras (Meter)
@export_group("Fahren")
@export var grip := 1.0
@export var roll := 0.015                  ## Rollwiderstand
@export var bump := 0.0                    ## Unebenheit unter den Rädern (Meter)
@export var roll_sound: StringName = &"asphalt"
