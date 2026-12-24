class_name CatalogEntry
extends Resource
## Ein Angebot im Bestell-Laptop: was, bei wem, wie es kommt und wie viel auf Lager ist.

enum Delivery { PAKET, ABHOLUNG }

@export var item: ItemData
## Händler, wie er im Laptop erscheint
@export var shop := ""
@export var delivery: Delivery = Delivery.PAKET
## Lieferzeit (Paket) bzw. Zeit bis zur Abholbereitschaft, in Spielstunden
@export var hours := 3.0
## Lagerbestand; -1 = unbegrenzt
@export var stock := -1
## Abweichender Preis; 0 = Listenpreis des Gegenstands
@export var price_override := 0
## Nur in data/catalog/: erst, wenn dieser Standort gemietet ist (leer = ab Start)
@export var site: StringName
## Nur in data/catalog/: erst ab diesem Meilenstein (GameSim.milestone_flags) oder dieser Forschung
@export var unlock: StringName
## Ware für Rechenzentren: Der Shop kennzeichnet Grafikkarten damit als „Enterprise“ statt „Consumer“
@export var enterprise := false
## Zu groß für den Van: kommt nur per Bote, abholen geht nicht (SelfPickup)
@export var bulky := false


func price() -> int:
	return price_override if price_override > 0 else (item.price if item else 0)


func delivery_kind() -> StringName:
	if item and item.kind() == TurnkeyFloor.KIND:
		return TurnkeyFloor.KIND   # bringt die Spedition direkt auf den Stellplatz
	return SelfPickup.KIND if delivery == Delivery.ABHOLUNG else &"paket"
