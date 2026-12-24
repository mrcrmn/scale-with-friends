class_name Ledger
extends RefCounted
## Firmenkonto: Kontostand, Kreditrahmen, Buchungen und Kennzahlen (Burn, Runway).
## Zeitangaben in Spielstunden seit Spielbeginn, Beträge in Euro.

## Einnahmen und Kosten des laufenden Betriebs (zählen für Burn und Runway).
## Hardware und Finanzierung sind Einmalbuchungen und bleiben draußen.
const INCOME: Array[StringName] = [&"abo", &"api", &"firmen", &"mining", &"stromverkauf"]
const OPEX: Array[StringName] = [&"strom", &"gehalt", &"zinsen", &"miete"]
## Kleinkram, der je Spielstunde nur eine Zeile bekommt, ohne für Burn und Runway zu zählen
const MERGED: Array[StringName] = [&"casino", &"bar", &"cafe", &"job"]
const MAX_ENTRIES := 200
const WINDOW_H := 24.0

var cash := 12000.0
var credit_limit := 8000.0
## Zinsen auf genutzten Kredit pro Jahr; ein Spieltag zählt als Kalendertag.
var interest_rate := 0.11
## Neueste Buchung zuletzt: {t, amount, category, text}
var entries: Array = []
var _buckets := {}   ## volle Stunde → {"in": €, "out": €}


func _init(start_cash := 12000.0, credit := 8000.0) -> void:
	cash = start_cash
	credit_limit = credit


## Geld, das noch ausgegeben werden kann (Kontostand plus freier Kredit).
func available() -> float:
	return cash + credit_limit


func credit_used() -> float:
	return maxf(0.0, -cash)


func can_afford(amount: float) -> bool:
	return amount <= available() + 0.001


## Bucht einen Betrag (positiv = Einnahme, negativ = Ausgabe).
## Laufende Kleinbeträge aus dem Takt werden pro Spielstunde zu einer Zeile zusammengefasst.
func book(amount: float, category: StringName, text: String, t: float) -> void:
	if is_zero_approx(amount):
		return
	cash += amount
	var key := int(floor(t))
	var b: Dictionary = _buckets.get(key, {"in": 0.0, "out": 0.0})
	if category in INCOME:
		b["in"] = float(b["in"]) + amount
	elif category in OPEX:
		b["out"] = float(b["out"]) - amount
	_buckets[key] = b
	if category in INCOME or category in OPEX or category in MERGED:
		for i in range(entries.size() - 1, maxi(-1, entries.size() - 8), -1):
			var e: Dictionary = entries[i]
			if e.category == category and e.text == text and int(floor(e.t)) == key:
				e.amount = float(e.amount) + amount
				return
	entries.append({"t": t, "amount": amount, "category": category, "text": text})
	if entries.size() > MAX_ENTRIES:
		entries.pop_front()


## Bucht eine Ausgabe, wenn das Geld (inklusive Kredit) reicht.
func spend(amount: float, category: StringName, text: String, t: float) -> bool:
	if not can_afford(amount):
		return false
	book(-amount, category, text, t)
	return true


## Kreditzinsen und Aufräumen alter Stundenwerte.
func step(dt_h: float, t: float) -> void:
	if cash < 0.0:
		book(cash * interest_rate / 365.0 * dt_h / 24.0, &"zinsen", "Credit interest", t)
	var oldest := int(floor(t - WINDOW_H)) - 1
	for k: int in _buckets.keys():
		if k < oldest:
			_buckets.erase(k)


func _window_sum(t: float, field: String) -> float:
	var sum := 0.0
	var from := t - WINDOW_H
	for k: int in _buckets:
		if k + 1.0 > from:
			sum += float(_buckets[k][field])
	return sum


## Hochrechnung auf einen vollen Tag, solange noch keine 24 Stunden vergangen sind.
func _per_day(t: float, field: String) -> float:
	var span := clampf(t, 1.0, WINDOW_H)
	return _window_sum(t, field) * WINDOW_H / span


## Umsatz pro Tag (gleitend über die letzten 24 Spielstunden).
func revenue_per_day(t: float) -> float:
	return _per_day(t, "in")


## Laufende Kosten pro Tag (Strom, Gehälter, Zinsen).
func opex_per_day(t: float) -> float:
	return _per_day(t, "out")


## Netto-Abfluss pro Tag; 0, wenn die Firma Gewinn macht.
func burn_per_day(t: float) -> float:
	return maxf(0.0, opex_per_day(t) - revenue_per_day(t))


## Wie viele Tage das Geld (mit Kredit) beim aktuellen Burn reicht. INF ohne Burn.
func runway_days(t: float) -> float:
	var burn := burn_per_day(t)
	if burn <= 0.001:
		return INF
	return maxf(0.0, available()) / burn


func to_dict() -> Dictionary:
	return {"cash": cash, "credit_limit": credit_limit, "entries": entries.duplicate(true), "buckets": _buckets.duplicate(true)}


func load_dict(d: Dictionary) -> void:
	cash = float(d.get("cash", cash))
	credit_limit = float(d.get("credit_limit", credit_limit))
	entries = (d.get("entries", []) as Array).duplicate(true)
	_buckets.clear()
	var b: Dictionary = d.get("buckets", {})
	for k in b:
		_buckets[int(k)] = b[k]
