class_name HallDecor
extends DecorSet
## Einrichtung der Gewerbehalle: Pausenecke, Büroplätze, Technik an den Wänden. Koordinaten wie im Raum, an dem die Gruppe hängt.


func _ready() -> void:
	file = "hall_decor.glb"
	sight = 60.0
	commit()
