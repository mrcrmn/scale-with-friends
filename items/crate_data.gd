class_name CrateData
extends ItemData
## Lieferkiste oder Karton: wird mit dem Cuttermesser geöffnet und gibt den Inhalt frei.

## id des Inhalts (z. B. server_racklord_2u)
@export var contents: StringName
## Sekunden zum Aufschneiden mit einem Cuttermesser der Stufe Baumarkt
@export var open_time := 1.6
