extends SceneTree
## Prüfbilder fürs Wetter: startet die Welt einmal und fotografiert Lagen, Uhrzeiten und Orte der Reihe
## nach (gezeichnet von weather_sheet.gd). Braucht ein Fenster:
##   $GODOT --path . -s tools/weather_review.gd -- --offline --no-steam --no-intro --size 1280,720 \
##     --out <ordner> --shots clear:13:street,rain:13:street [--sheet <spalten>]
## Ein Bild heißt <lage>:<stunde>:<ort>; „storm!“ löst kurz vorher einen Blitz aus, „all“ steht für alle
## neun Lagen. Mit --sheet landen alle Bilder zusätzlich als Übersicht in <ordner>/sheet.png.
## Mit --ab misst es stattdessen die Bildzeit, siehe weather_ab.gd.


func _init() -> void:
	change_scene_to_file.call_deferred(ProjectSettings.get_setting("application/run/main_scene"))
	_start.call_deferred()


func _start() -> void:
	# Erst jetzt laden, vorher kennt Godot die Autoloads nicht
	var job := "weather_ab" if "--ab" in OS.get_cmdline_user_args() else "weather_sheet"
	root.add_child(load("res://tools/%s.gd" % job).new())
