class_name ShipTo
extends RefCounted
## Wohin eine Bestellung geht (ohne Nodes, gilt im Shop und auf dem Host gleich).
## Karten, Server und Kühlgeräte schickt der Shop an jeden eigenen Standort, an dem sie etwas nützen:
## Karten und Server nur, wo es einzelne Racks gibt, also nicht ins Rechenzentrum. KI-Racks und
## Rack-Reihen haben ein festes Ziel, alles andere kommt zur Garage. SHOP heißt: selbst abholen (SelfPickup).

const GARAGE := &"garage"
const HALL := &"hall"
const DATACENTER := &"datacenter"
const SHOP := &"shop"
## Unter diesem Namen merkt sich GaragOS die Wahl, bis man den Laptop zuklappt
const STATE := "ship_to"

const NEEDS_RACK: Array[StringName] = [&"gpu", &"server"]
const PLUGS_IN: Array[StringName] = [&"fan", &"ac"]


## Darf man das Ziel wählen? kind ist die Lieferart des Angebots, item_kind die Warenart.
static func is_free(kind: StringName, item_kind: StringName) -> bool:
	return kind == &"paket" and (item_kind in NEEDS_RACK or item_kind in PLUGS_IN)


## Standorte, an die diese Ware gehen kann. sites: {"id", "rented", "racks"} in der Reihenfolge der Firma.
static func options(item_kind: StringName, sites: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for s: Dictionary in sites:
		if bool(s.get("rented", false)) and (item_kind in PLUGS_IN or int(s.get("racks", 0)) > 0):
			out.append(StringName(s.id))
	return out


## Ziel einer Bestellung. Ohne Wunsch gilt der Standort des Angebots; nützt die Ware am Wunschort
## nichts, geht sie an den Standort des Angebots oder den größten eigenen mit Racks.
static func target(offer: Dictionary, item_kind: StringName, sites: Array, wish := &"") -> StringName:
	var own := StringName(offer.get("site", &""))
	if wish == &"" or not is_free(StringName(offer.get("kind", &"paket")), item_kind):
		return own
	var ok := options(item_kind, sites)
	if wish in ok:
		return wish
	return own if own in ok else (ok.back() if not ok.is_empty() else own)
