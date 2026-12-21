class_name OutdoorDecor
extends DecorSet
## Freizeit und Natur: See, Wald, Wüste, Küste. Plätze nur über DecorSpots und die Daten der Karte, keine festen Weltkoordinaten.

var spots: DecorSpots


func _init(free_spots: DecorSpots) -> void:
	spots = free_spots


func _ready() -> void:
	file = "outdoor_decor.glb"
	commit()
