extends SceneTree
## Malt nur das Kartenbild der Karten-App neu (assets/map/valley_map.png).
## Aufruf: $GODOT --headless --path . -s tools/build_map.gd
## tools/build_terrain.gd macht das am Ende ebenfalls.


func _initialize() -> void:
	_start.call_deferred()


## Erst hier laden: Welt-Skripte nennen Autoloads, und die gibt es beim Übersetzen dieses Skripts noch nicht.
func _start() -> void:
	load("res://world/terrain/map_painter.gd").bake(load("res://world/terrain/valley_layout.gd").new())
	quit()
