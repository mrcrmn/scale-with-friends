class_name ItemInstance
extends RefCounted
## Ein konkretes Exemplar eines Gegenstands mit Zustand.

var data: ItemData
var uid := 0
## 1 = neu, 0 = kaputt. Vorschaden senkt die erreichbare Einbauqualität.
var condition := 1.0
## Zusatzdaten, die mitwandern, z. B. die GPUs eines ausgebauten Servers:
## {"gpus": [{"uid", "hw", "quality", "damaged"}]}
var extra := {}


func _init(item_data: ItemData = null, item_uid := 0, item_condition := 1.0) -> void:
	data = item_data
	uid = item_uid
	condition = item_condition


## GPUs, die noch im Server stecken (nach dem Ausbau aus einem Rack).
func gpus() -> Array:
	return extra.get("gpus", [])


## Laden (StoreShelf), in dem das Stück noch bezahlt werden muss; leer = gehört der Firma.
func unpaid() -> StringName:
	return StringName(extra.get("unpaid", &""))


func to_dict() -> Dictionary:
	var d := {"id": data.id, "uid": uid, "condition": condition}
	if not extra.is_empty():
		d.extra = extra.duplicate(true)
	return d


static func from_dict(d: Dictionary) -> ItemInstance:
	var item_data := ItemDB.get_item(d.get("id", &""))
	if item_data == null:
		return null
	var it := ItemInstance.new(item_data, int(d.get("uid", 0)), float(d.get("condition", 1.0)))
	var x: Variant = d.get("extra", {})
	if x is Dictionary:
		it.extra = (x as Dictionary).duplicate(true)
	return it
