class_name PowerMarketData
extends Resource
## Stromverkauf an die Stadt in Zahlen (Regeln: PowerMarket) und die Bitten des Bürgermeisters.

const FILE := "res://data/power/market.tres"

## Was die Stadt vom Großhandelspreis zahlt, solange sie wenig bekommt
@export var feed_in := 0.45
## Um diesen Anteil sinkt der Tagespreis, wenn ihr die ganze Stadt versorgt
@export var glut := 0.55
## Ausbaustufen der Einspeiseleitung: kW, Preis in €, Wartezeit in Spielstunden; Stufe 0 ist schon da
@export var line: Array[Vector3] = [Vector3(250, 0, 0)]
## Größen der Lieferverträge (kW)
@export var contracts: Array[float] = [200.0]
## Fester Preis im Vertrag gegenüber dem mittleren Tagespreis bei leerem Netz
@export var contract_premium := 1.25
## Anteil am Bedarf der Stadt, ab dem die Stufen 1, 2, 3 … gelten
@export var stages: Array[float] = [0.05, 0.25, 0.5, 0.85]
@export var pleas: Array[PowerPleaData] = []


## Konfiguration für PowerMarket.new()
func to_config() -> Dictionary:
	return {"feed_in": feed_in, "glut": glut, "contracts": contracts.duplicate(), "contract_premium": contract_premium,
		"stages": stages.duplicate(),
		"line": line.map(func(v: Vector3) -> Dictionary: return {"kw": v.x, "cost": v.y, "hours": v.z}),
		"pleas": pleas.map(func(p: PowerPleaData) -> Dictionary: return {
			"id": p.id, "title": p.title, "icon": p.icon, "text": p.text, "yes_label": p.yes_label, "no_label": p.no_label,
			"yes_text": p.yes_text, "no_text": p.no_text, "silent_text": p.silent_text,
			"min_stage": p.min_stage, "from_h": p.hours.x, "to_h": p.hours.y, "needs_training": p.needs_training,
			"urgent": p.urgent, "once": p.once, "weight": p.weight, "answer_h": p.answer_h,
			"lasts_h": p.lasts_h, "training": p.training, "price": p.price, "cash": p.cash,
			"trust_yes": p.trust_yes, "trust_no": p.trust_no, "trust_silent": p.trust_silent,
			"mood_yes": p.mood_yes, "mood_no": p.mood_no})}


static func config(path := FILE) -> Dictionary:
	var d := load(path) as PowerMarketData
	return d.to_config() if d else {}
