class_name ShopsDecor
extends DecorSet
## Läden und Gastronomie: Händler, Café, Diner, Marktstände, Automaten, Werbung. Plätze nur über DecorSpots und die Daten der Karte, keine festen Weltkoordinaten.

var spots: DecorSpots


func _init(free_spots: DecorSpots) -> void:
	spots = free_spots


func _ready() -> void:
	file = "shops_decor.glb"
	commit()
