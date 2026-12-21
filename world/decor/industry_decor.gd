class_name IndustryDecor
extends DecorSet
## Logistik und Industrie: Paletten, Fässer, Rohre, Baustellen, Hafenkram. Plätze nur über DecorSpots und die Daten der Karte, keine festen Weltkoordinaten.

var spots: DecorSpots


func _init(free_spots: DecorSpots) -> void:
	spots = free_spots


func _ready() -> void:
	file = "industry_decor.glb"
	commit()
