class_name BreakKind
extends Resource
## Eine Art Hindernis am Straßenrand (data/breakage/<id>.tres): was passiert, wenn der Van dagegenfährt,
## und welche Modelle dazugehören. Jedes Modell, das draußen steht, kommt in genau einer Datei vor.

enum Mode {
	HOLDS,      ## bleibt stehen, wie es ist
	BENDS,      ## biegt sich und bleibt schief stehen
	BREAKS,     ## verschwindet, Bruchstücke fliegen davon
}

@export var id: StringName
@export var mode := Mode.HOLDS
@export var min_speed := 3.0            ## m/s, darunter ist es ein gewöhnliches Hindernis
@export var loss := 0.5                 ## so viel Tempo (m/s) kostet ein Stück den Van
@export_range(1, 3) var bits := 2       ## Bruchstücke
@export var weight := 6.0               ## kg je Bruchstück
@export var lean := 40.0                ## Grad, um die es sich bei vollem Tempo biegt
@export var effect: StringName = &"wood"     ## Rezept in FxBreak
@export var sound := "break_wood"
## Datei → Namen der Modelle
@export var models: Dictionary[String, PackedStringArray] = {}
