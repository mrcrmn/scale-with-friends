class_name HomesDecor
extends DecorSet
## Vorgärten und Gärten im Wohngebiet. Plätze nur über DecorSpots und die Daten der Karte, keine festen Weltkoordinaten.

var spots: DecorSpots


func _init(free_spots: DecorSpots) -> void:
	spots = free_spots


func _ready() -> void:
	file = "homes_decor.glb"
	commit()
