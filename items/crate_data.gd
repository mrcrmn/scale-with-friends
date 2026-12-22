class_name CrateData
extends ItemData
## Lieferkiste oder Karton: wird mit dem Cuttermesser geöffnet und gibt den Inhalt frei.

## id des Inhalts (z. B. server_racklord_2u); leer beim Paket, dessen Inhalt in ItemInstance.extra steht
@export var contents: StringName
## Sekunden zum Aufschneiden mit einem Cuttermesser der Stufe Baumarkt
@export var open_time := 1.6
## Geht mit E von Hand auf: Das Cuttermesser steckt ja womöglich selbst im Paket
@export var by_hand := false
