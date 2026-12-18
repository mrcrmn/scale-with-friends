class_name Deliveries
extends RefCounted
## Lieferungen aus der Simulation in die Welt: Welche Kiste bringt der Kurier,
## in welchem Zustand, und welche Bestellung gilt beim Auspacken als erhalten?

## Zustand eines beim Transport beschädigten Pakets
const DAMAGED_CONDITION := 0.35

## Kisten-uid → Bestell-id, bis jemand die Kiste anfasst
var pending := {}


## Verpackung zum Inhalt (Karton der GPU usw.); ohne Karton kommt das Teil selbst.
static func crate_for(item_id: StringName, items: Array = []) -> StringName:
	if items.is_empty():
		items = ItemDB.all()
	for d: ItemData in items:
		if d is CrateData and (d as CrateData).contents == item_id:
			return d.id
	return item_id


## Falsche Lieferung: irgendwas anderes aus dem Lager des Händlers.
static func wrong_item(item_id: StringName) -> StringName:
	return &"fan_frostbyte" if item_id != &"fan_frostbyte" else &"gpu_verdia"


## Was der Kurier für eine Bestellung tatsächlich bringt: {"id", "condition"}
static func parcel_for(order: Dictionary) -> Dictionary:
	var item: StringName = order.get("item_id", &"")
	if order.get("wrong", false):
		item = wrong_item(item)
	return {
		"id": crate_for(item),
		"condition": DAMAGED_CONDITION if order.get("damaged", false) else 1.0,
	}


func remember(crate_uid: int, order_id: int) -> void:
	pending[crate_uid] = order_id


## Kiste angefasst oder geöffnet: gibt die Bestell-id zurück (einmalig), sonst -1.
func claim(crate_uid: int) -> int:
	if not pending.has(crate_uid):
		return -1
	var id: int = pending[crate_uid]
	pending.erase(crate_uid)
	return id
