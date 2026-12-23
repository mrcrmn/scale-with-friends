class_name BakedWorld
extends Resource
## Die Datei zu WorldBake: fertig gerechnete Teile der Welt, gepackt. Geschrieben von tools/build_world.gd.

@export var parts := {}          ## Name → [Größe entpackt, gepackte Bytes]
