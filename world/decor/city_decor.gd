class_name CityDecor
extends DecorSet
## Plätze und Straßenraum der Stadt. Plätze nur über DecorSpots und die Daten der Karte, keine festen Weltkoordinaten.

var spots: DecorSpots


func _init(free_spots: DecorSpots) -> void:
	spots = free_spots


func _ready() -> void:
	file = "city_decor.glb"
	commit()
