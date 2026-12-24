class_name ShipText
extends RefCounted
## Texte zum Lieferziel (Regeln: ShipTo). Unbekannte Orte heißen wie die Garage.

## Standort → [Name, „dorthin“, „vor der Tür“]
const TEXTS := {
	ShipTo.GARAGE: ["Garage", "to the garage", "at the front door"],
	ShipTo.HALL: ["Hall", "to the hall", "at the hall door"],
	ShipTo.DATACENTER: ["Data center", "to the data center", "at the data center door"],
	ShipTo.SHOP: ["Blitzbyte", "to Blitzbyte", "at Blitzbyte"],
}


static func short(site: StringName) -> String:
	return _text(site, 0)


static func way(site: StringName) -> String:
	return _text(site, 1)


static func door(site: StringName) -> String:
	return _text(site, 2)


static func _text(site: StringName, which: int) -> String:
	return Fmt.t(TEXTS.get(site, TEXTS[ShipTo.GARAGE])[which])
