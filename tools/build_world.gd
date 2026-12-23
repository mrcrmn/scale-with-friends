extends SceneTree
## Rechnet vor, was beim Aufbau der Welt bei jedem Start gleich herauskommt (WorldBake), und schreibt es nach
## world/bake/. Aufruf: $GODOT --headless --path . -s tools/build_world.gd
## Nach Änderungen an Karte, Straßen, Natur oder Deko-Plänen laufen lassen und beide Dateien einchecken
## (zuerst tools/build_terrain.gd, wenn sich das Gelände geändert hat).
## Mit „-- --check“ rechnet es nur nach und meldet mit Exit-Code 1, was in der Datei veraltet ist.


func _initialize() -> void:
	_start.call_deferred()


## Erst hier laden: Welt-Skripte nennen Autoloads, und die gibt es beim Übersetzen dieses Skripts noch nicht.
func _start() -> void:
	root.add_child(load("res://tools/world_baker.gd").new())
