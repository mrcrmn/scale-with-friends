extends SceneTree
## Boote und Schwimmer in der fertigen Welt mit echter Kollision (Ablauf: boat_watch.gd): aus dem Wasser auf Steg,
## Leiter, Strand und ins Boot klettern, gegen Kaimauer, Steg und Brückenpfeiler fahren, auflaufen, kentern,
## Rempler mit ruhenden und fremden Booten, Ladung in voller Fahrt, Treibgut und die Fundkiste.
## Aufruf (ohne Fenster, so schnell der Rechner kann, gut eine Minute):
##   $GODOT --headless --fixed-fps 120 --path . -s tools/boat_world_check.gd -- --offline --starter --no-intro --no-traffic
## Nur einzelne Fälle: --only kai,strand hinter das letzte Argument. Exit-Code 1, wenn etwas nicht stimmt.


func _init() -> void:
	change_scene_to_file.call_deferred(ProjectSettings.get_setting("application/run/main_scene"))
	_watch.call_deferred()


func _watch() -> void:
	root.add_child((load("res://tools/boat_watch.gd") as GDScript).new())
