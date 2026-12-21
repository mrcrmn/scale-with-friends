class_name GarageDecor
extends DecorSet
## Einrichtung und Krimskrams in der Garage. Koordinaten wie im Raum, an dem die Gruppe hängt.


func _ready() -> void:
	file = "garage_decor.glb"
	sight = 60.0
	commit()
