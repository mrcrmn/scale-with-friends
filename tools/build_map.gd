extends SceneTree
## Malt nur das Kartenbild der Karten-App neu (assets/map/valley_map.png).
## Aufruf: $GODOT --headless --path . -s tools/build_map.gd
## tools/build_terrain.gd macht das am Ende ebenfalls.


func _initialize() -> void:
	MapPainter.bake(ValleyLayout.new())
	quit()
