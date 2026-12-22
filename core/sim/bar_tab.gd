class_name BarTab
extends RefCounted
## Bar auf dem Host: bucht Getränke von der Firmenkasse ab. Bezahlt wird nur mit Geld, das da ist;
## auf Kredit schenkt niemand aus. Die Buchungen zählen nicht für Burn und Runway (Ledger.MERGED).

const CATEGORY := &"bar"
const TEXT := "Drinks at The Lucky Token"
## Karte am Tresen: ids aus data/items/ (DrinkData)
const MENU: Array[StringName] = [&"beer", &"coffee", &"water"]


static func drink(id: StringName) -> DrinkData:
	return ItemDB.get_item(id) as DrinkData if MENU.has(id) else null


## Ein Getränk bezahlen. Ergebnis: {"ok", "reason"} bzw. {"ok", "drink", "price"}
static func order(id: StringName, ledger: Ledger, t: float) -> Dictionary:
	var d := drink(id)
	if d == null:
		return {"ok": false, "reason": "That is not on the menu"}
	if ledger.cash < d.price:
		return {"ok": false, "reason": "No drinks on credit. The barkeeper has met founders before"}
	ledger.book(-float(d.price), CATEGORY, TEXT, t)
	return {"ok": true, "drink": id, "price": d.price}
