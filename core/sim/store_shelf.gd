class_name StoreShelf
extends RefCounted
## Läden zum Reingehen (ohne Nodes, gilt auf dem Host und im Spiegel der Gäste): Was steht im Regal, was hat
## die Gruppe schon genommen, was kostet das an der Kasse? Welches Angebot in welchem Laden steht, sagt
## CatalogEntry.store; Regal und Bote teilen sich einen Bestand.
## Wer selbst fährt, zahlt weniger, wartet nicht und bekommt nie etwas Falsches oder Kaputtes.

## Je Warenklasse ein Laden
const BLITZBYTE := &"blitzbyte"             ## Grafikkarten
const RACKLORD := &"racklord"               ## Server
const BLISS := &"bliss"                     ## Werkzeug und Racks
const FROSTBYTE := &"frostbyte"             ## Kühlung
const NAMES := {BLITZBYTE: "Blitzbyte", RACKLORD: "Trattoria RackLord", BLISS: "DIY Bliss", FROSTBYTE: "Frostbyte"}
## Laden → Ort auf Karte und Navi (Places)
const PLACES := {BLITZBYTE: &"shop", RACKLORD: &"racklord", BLISS: &"bliss", FROSTBYTE: &"frostbyte"}
## So viel billiger als beim Boten ist, was man selbst aus dem Regal holt
const SHARE := 0.15

## Genommen, aber noch nicht bezahlt: uid → {"store", "item", "name", "price"}. Der Preis gilt ab dem
## Griff ins Regal, auch wenn die Preise bis zur Kasse steigen.
var cart := {}


static func title(store: StringName) -> String:
	return NAMES.get(store, String(store))


## Preis am Regal, volle Euro.
static func price(offer: Dictionary) -> float:
	return roundf(float(offer.get("price", 0.0)) * (1.0 - SHARE))


## Was der Laptop über das Regal wissen muss; leer = gibt es in keinem Laden.
static func terms(offer: Dictionary) -> Dictionary:
	return {} if offer.is_empty() else {"id": StringName(offer.store), "price": price(offer), "stock": int(offer.get("stock", -1))}


static func has_left(offer: Dictionary) -> bool:
	return not offer.is_empty() and int(offer.get("stock", -1)) != 0


## Ein Stück aus dem Regal nehmen. false: ausverkauft, oder dieses Stück ist schon genommen.
func take(uid: int, offer: Dictionary) -> bool:
	if cart.has(uid) or not has_left(offer):
		return false
	if int(offer.get("stock", -1)) > 0:
		offer.stock = int(offer.stock) - 1
	cart[uid] = {"store": StringName(offer.store), "item": StringName(offer.id), "name": String(offer.get("name", "")), "price": price(offer)}
	return true


## Zurück ins Regal. offer: das Angebot dieses Stücks (leer, falls es das nicht mehr gibt).
func put_back(uid: int, offer: Dictionary) -> bool:
	if not cart.erase(uid):
		return false
	if int(offer.get("stock", -1)) >= 0:
		# Über Nacht kann das Regal schon wieder voll sein
		offer.stock = mini(int(offer.stock) + 1, maxi(int(offer.get("base_stock", 0)), int(offer.stock)))
	return true


## Die Rechnung an der Kasse: {"lines": [{"item", "name", "qty", "total"}], "total", "count"}
func bill(store: StringName) -> Dictionary:
	var by_item := {}
	var out := {"lines": [], "total": 0.0, "count": 0}
	for uid: int in cart:
		var c: Dictionary = cart[uid]
		if c.store != store:
			continue
		if not by_item.has(c.item):
			by_item[c.item] = {"item": c.item, "name": c.name, "qty": 0, "total": 0.0}
			out.lines.append(by_item[c.item])
		by_item[c.item].qty += 1
		by_item[c.item].total += float(c.price)
		out.total += float(c.price)
		out.count += 1
	return out


## Bezahlt: Diese Stücke gehören jetzt der Firma.
func clear(store: StringName) -> Array[int]:
	var out := uids(store)
	for uid in out:
		cart.erase(uid)
	return out


func uids(store: StringName) -> Array[int]:
	var out: Array[int] = []
	for uid: int in cart:
		if cart[uid].store == store:
			out.append(uid)
	return out


func to_dict() -> Dictionary:
	return cart.duplicate(true)


func load_dict(d: Dictionary) -> void:
	cart.clear()
	for uid: Variant in d:
		var c: Dictionary = d[uid]
		cart[int(uid)] = {"store": StringName(c.store), "item": StringName(c.item), "name": String(c.name), "price": float(c.price)}
