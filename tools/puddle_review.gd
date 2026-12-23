extends SceneTree
## Prüfbilder und Messung für Pfützen und nasse Straßen (PuddleMirror): startet die Welt einmal, stellt
## Wetter, Uhr und Kamera ein und fotografiert (puddle_sheet.gd). Braucht ein Fenster:
##   $GODOT --path . -s tools/puddle_review.gd -- --offline --no-steam --no-intro --size 1280,720 \
##     --out <ordner> --shots rain:22:shops,after:14:shops:off [--sheet <spalten>]
## Ein Bild heißt <lage>:<stunde>:<ort>[:off]. Lage wie in data/weather/, „after“ = Sonne nach dem Regen mit
## vollen Pfützen. Ort = Name aus PLACES oder x/z/blick_x/blick_z[/augenhöhe]. „off“ schaltet die Spiegelung ab.
## Mit --ab <lage:stunde:ort,…> misst es stattdessen abwechselnd Off und Simple, Zeilen beginnen mit PUDDLE.


func _init() -> void:
	change_scene_to_file.call_deferred(ProjectSettings.get_setting("application/run/main_scene"))
	_start.call_deferred()


func _start() -> void:
	root.add_child(load("res://tools/puddle_sheet.gd").new())   # erst jetzt, vorher fehlen die Autoloads
