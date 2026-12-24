class_name SelfPickup
extends RefCounted
## Selbst abholen beim Händler „Blitzbyte“ statt liefern lassen (ohne Nodes, gilt im Shop und auf dem Host).
## Wer mit dem Van kommt, zahlt weniger, wartet nicht und bekommt nie etwas Falsches oder Kaputtes.
## Das lohnt sich vor allem am Anfang: Großhandel, Enterprise-Karten, KI-Racks und was nicht in den Van
## passt, gibt es am Tresen nicht.

const SHOP := "Blitzbyte"
## So viel billiger ist, was sonst der Bote bringt
const SHARE := 0.15
const KIND := &"abholung"


## Liegt dieses Angebot auch am Tresen? Was es nur zum Abholen gibt, immer.
static func carries(offer: Dictionary) -> bool:
	return StringName(offer.get("kind", &"paket")) in [&"paket", KIND] and StringName(offer.get("site", &"")) == &"" \
		and not bool(offer.get("enterprise", false)) and not bool(offer.get("bulky", false))


## Preis am Tresen, volle Euro. Was es nur dort gibt, kostet schon den Abholpreis.
static func price(offer: Dictionary) -> float:
	var list := float(offer.get("price", 0.0))
	return list if StringName(offer.get("kind", &"paket")) == KIND else roundf(list * (1.0 - SHARE))


## Am Tresen gibt es nur, was da ist: Nachbestellen kann allein der Bote.
static func in_stock(offer: Dictionary, qty: int) -> bool:
	var left := int(offer.get("stock", -1))
	return left < 0 or left >= qty


## Was Laptop und Terminal darüber wissen müssen; leer = gibt es dort nicht.
static func terms(offer: Dictionary) -> Dictionary:
	return {} if offer.is_empty() else {"price": price(offer), "stock": int(offer.get("stock", -1))}
