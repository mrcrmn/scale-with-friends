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
## Series A: zehn zahlende Unternehmen, Halle gemietet, v1 oder besser, MRR-Ziel
const A_CLIENTS := 10
const A_MRR := 75000.0
const A_AMOUNT := 4000000.0
const A_MIN_VALUATION := 16000000.0
const A_ARR_MULTIPLE := 25.0
## Wer in welcher Runde anfragt und zu welchen Bedingungen
const OFFERS := {
	&"seed": {
		"event": &"seed_offer", "investor": "Henrike Hebel", "fund": "Leverage Ventures",
		"amount": SEED_AMOUNT, "min_valuation": MIN_VALUATION, "arr_multiple": ARR_MULTIPLE,
		"conditions": ["Monthly reporting to the fund", "One seat on the board", "Next model generation within 30 days"],
	},
	&"series_a": {
		"event": &"series_a_offer", "investor": "Bertram Burnrate", "fund": "Hockeystick Capital",
		"amount": A_AMOUNT, "min_valuation": A_MIN_VALUATION, "arr_multiple": A_ARR_MULTIPLE,
		"conditions": ["A board seat with a strong opinion on everything", "Quarterly all-hands with a hockey-stick chart",
			"A real data centre within a year"],
	},
}

var founder_equity := 1.0
var seed_done := false
var series_a_done := false
## Offenes Angebot: {"round", "investor", "fund", "amount", "equity", "conditions"}; leer = keins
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


## Kriterien für die Series A mit Fortschritt.
static func criteria_a(stats: Dictionary) -> Array[Dictionary]:
	return [
		{"id": &"v1", "text": "v1 or better released", "done": int(stats.get("top_major", 0)) >= 1},
		{"id": &"hall", "text": "A second site rented", "done": int(stats.get("sites_rented", 1)) >= 2},
		{"id": &"clients", "text": "%d paying companies" % A_CLIENTS, "done": int(stats.get("clients", 0)) >= A_CLIENTS,
			"value": float(stats.get("clients", 0)), "goal": float(A_CLIENTS)},
		{"id": &"mrr", "text": "€%dk MRR" % int(A_MRR / 1000.0), "done": float(stats.get("mrr", 0.0)) >= A_MRR,
			"value": float(stats.get("mrr", 0.0)), "goal": A_MRR},
	]


## Die Runde, um die es gerade geht: &"seed", &"series_a" oder &"" (alles erledigt).
func current_round() -> StringName:
	if not seed_done:
		return &"seed"
	if not series_a_done:
		return &"series_a"
	return &""


static func all_met(stats: Dictionary, round_id: StringName = &"seed") -> bool:
	var list := criteria_a(stats) if round_id == &"series_a" else criteria(stats)
	for c: Dictionary in list:
		if not c.done:
			return false
	return true


## Prüft, ob jetzt ein Angebot kommt. Gibt dann das Ereignis zurück, sonst {}.
func check(stats: Dictionary, now: float) -> Dictionary:
	var r := current_round()
	if r == &"" or not offer.is_empty() or now < _quiet_until or not all_met(stats, r):
		return {}
	var o: Dictionary = OFFERS[r]
	var valuation := maxf(o.min_valuation, float(stats.get("mrr", 0.0)) * 12.0 * float(o.arr_multiple))
	offer = {
		"round": r, "investor": o.investor, "fund": o.fund, "amount": o.amount,
		"equity": snappedf(o.amount / (valuation + o.amount), 0.001), "conditions": PackedStringArray(o.conditions),
	}
	return {"type": o.event, "offer": offer}


## Nimmt das Angebot an und gibt den Betrag zurück (0 ohne Angebot).
func accept() -> float:
	if offer.is_empty():
		return 0.0
	var amount := float(offer.amount)
	founder_equity *= 1.0 - float(offer.equity)
	if StringName(offer.get("round", &"seed")) == &"series_a":
		series_a_done = true
	else:
		seed_done = true
	offer = {}
	return amount


func decline(now: float) -> void:
	offer = {}
	_quiet_until = now + RETRY_H


func to_dict() -> Dictionary:
	return {"equity": founder_equity, "seed_done": seed_done, "a_done": series_a_done, "offer": offer.duplicate(true), "quiet": _quiet_until}


func load_dict(d: Dictionary) -> void:
	founder_equity = float(d.get("equity", 1.0))
	seed_done = bool(d.get("seed_done", false))
	series_a_done = bool(d.get("a_done", false))
	offer = (d.get("offer", {}) as Dictionary).duplicate(true)
	_quiet_until = float(d.get("quiet", -1.0))
