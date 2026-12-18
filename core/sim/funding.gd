class_name Funding
extends RefCounted
## Finanzierung: Seed-Runde gegen Anteile. Sobald die Firma genug Zugkraft zeigt,
## meldet sich eine Investorin mit Angebot und Bedingungen.

const MIN_USERS := 1000.0
const MIN_MRR := 7000.0
const MIN_TEAM := 1
const SEED_AMOUNT := 250000.0
## Bewertung: Mindestwert oder ein Vielfaches des Jahresumsatzes
const MIN_VALUATION := 1500000.0
const ARR_MULTIPLE := 40.0
## Nach einer Absage dauert es, bis sie wieder anfragt (Spielstunden)
const RETRY_H := 12.0

var founder_equity := 1.0
var seed_done := false
## Offenes Angebot: {"investor", "fund", "amount", "equity", "conditions"}; leer = keins
var offer := {}
var _quiet_until := -1.0


## Kriterien für die Seed-Runde mit Fortschritt (für Zielführung und Laptop).
static func criteria(stats: Dictionary) -> Array[Dictionary]:
	return [
		{"id": &"released", "text": "First model released", "done": bool(stats.get("released", false))},
		{"id": &"users", "text": "%d active users" % int(MIN_USERS), "done": float(stats.get("users", 0.0)) >= MIN_USERS,
			"value": float(stats.get("users", 0.0)), "goal": MIN_USERS},
		{"id": &"mrr", "text": "€%d MRR" % int(MIN_MRR), "done": float(stats.get("mrr", 0.0)) >= MIN_MRR,
			"value": float(stats.get("mrr", 0.0)), "goal": MIN_MRR},
		{"id": &"team", "text": "At least one hire", "done": int(stats.get("team", 0)) >= MIN_TEAM},
	]


static func all_met(stats: Dictionary) -> bool:
	for c: Dictionary in criteria(stats):
		if not c.done:
			return false
	return true


## Prüft, ob jetzt ein Angebot kommt. Gibt dann das Ereignis zurück, sonst {}.
func check(stats: Dictionary, now: float) -> Dictionary:
	if seed_done or not offer.is_empty() or now < _quiet_until or not all_met(stats):
		return {}
	var valuation := maxf(MIN_VALUATION, float(stats.get("mrr", 0.0)) * 12.0 * ARR_MULTIPLE)
	offer = {
		"investor": "Henrike Hebel", "fund": "Leverage Ventures",
		"amount": SEED_AMOUNT, "equity": snappedf(SEED_AMOUNT / (valuation + SEED_AMOUNT), 0.001),
		"conditions": PackedStringArray([
			"Monthly reporting to the fund",
			"One seat on the board",
			"Next model generation within 30 days",
		]),
	}
	return {"type": &"seed_offer", "offer": offer}


## Nimmt das Angebot an und gibt den Betrag zurück (0 ohne Angebot).
func accept() -> float:
	if offer.is_empty():
		return 0.0
	var amount := float(offer.amount)
	founder_equity *= 1.0 - float(offer.equity)
	seed_done = true
	offer = {}
	return amount


func decline(now: float) -> void:
	offer = {}
	_quiet_until = now + RETRY_H


func to_dict() -> Dictionary:
	return {"equity": founder_equity, "seed_done": seed_done, "offer": offer.duplicate(true), "quiet": _quiet_until}


func load_dict(d: Dictionary) -> void:
	founder_equity = float(d.get("equity", 1.0))
	seed_done = bool(d.get("seed_done", false))
	offer = (d.get("offer", {}) as Dictionary).duplicate(true)
	_quiet_until = float(d.get("quiet", -1.0))
