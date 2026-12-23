extends SceneTree
## Schreibt Valley County als Terrain3D-Daten nach world/terrain/data/.
## Aufruf: $GODOT --headless --path . -s tools/build_terrain.gd
## Nach Änderungen an ValleyLayout erneut laufen lassen und die .res-Dateien einchecken.
## Malt auch das Kartenbild der Karten-App neu (assets/map/valley_map.png).


func _initialize() -> void:
	_start.call_deferred()


## Erst hier laden: Welt-Skripte nennen Autoloads, und die gibt es beim Übersetzen dieses Skripts noch nicht.
func _start() -> void:
	root.add_child(load("res://tools/terrain_bake.gd").new())
