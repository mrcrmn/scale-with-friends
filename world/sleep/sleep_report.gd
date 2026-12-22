class_name SleepReport
extends RefCounted
## Was über Nacht passiert ist, für die Karte „Good morning“: Trainingsfortschritt, Einnahmen, Kosten
## und Nachrichten. Der Host merkt sich beim Einschlafen den Stand (begin) und vergleicht beim Aufwachen
## (finish); die Gäste bekommen das fertige Ergebnis.

const MORNING := &"morning"
const ALARM := &"alarm"
const NEWS := 4                ## so viele Nachrichten passen auf die Karte
const RANK := {PhoneFeed.ALERT: 3, PhoneFeed.WARN: 2, PhoneFeed.GOOD: 1, PhoneFeed.INFO: 0}


## Stand beim Einschlafen.
static func begin(sim: GameSim, feed: PhoneFeed) -> Dictionary:
	return {"t": sim.time_h, "hour": sim.clock.hours, "cash": sim.ledger.cash, "in": income_since(sim.ledger, sim.time_h),
		"seen": feed._next_id, "run": _run(sim)}


## Ergebnis der Nacht. reason: MORNING oder ALARM, alarm: das Ereignis, bei dem der Wecker geklingelt hat.
## Kosten sind alles, was sonst vom Konto ging, damit Einnahmen und Kosten zusammen den neuen Stand ergeben.
static func finish(sim: GameSim, feed: PhoneFeed, base: Dictionary, reason := MORNING, alarm := {}) -> Dictionary:
	var income := maxf(income_since(sim.ledger, float(base.t)) - float(base["in"]), 0.0)
	var change := sim.ledger.cash - float(base.cash)
	return {"reason": reason, "from": base.hour, "until": sim.clock.hours, "hours": sim.time_h - float(base.t),
		"day": sim.clock.day, "income": income, "costs": income - change, "change": change, "cash": sim.ledger.cash,
		"training": _training(base.run, _run(sim)), "news": _news(feed, int(base.seen)),
		"alarm": _alarm(alarm)}


## Laufende Einnahmen ab der Spielstunde, in der dieser Zeitpunkt liegt (das Kassenbuch zählt je Stunde).
static func income_since(ledger: Ledger, t: float) -> float:
	var sum := 0.0
	for k: int in ledger._buckets:
		if k >= floori(t):
			sum += float(ledger._buckets[k]["in"])
	return sum


static func _run(sim: GameSim) -> Dictionary:
	var r := sim.training
	if r == null:
		return {}
	return {"id": r.model_id, "minor": r.minor, "name": r.display_name, "at": r.fraction(), "done": r.is_done()}


## {"name", "from", "to", "done"}; leer, wenn in der Nacht nichts trainiert wurde.
static func _training(before: Dictionary, after: Dictionary) -> Dictionary:
	if after.is_empty():
		return {}
	var same: bool = not before.is_empty() and before.id == after.id and before.minor == after.minor
	var from: float = before.at if same else 0.0
	if same and before.done:
		return {}
	return {"name": after.name, "from": from, "to": after.at, "done": after.done}


## Die wichtigsten neuen Meldungen, neueste zuerst; dazu, wie viele es noch gab.
static func _news(feed: PhoneFeed, seen: int) -> Dictionary:
	var fresh := feed.items.filter(func(it: Dictionary) -> bool: return int(it.id) >= seen)
	fresh.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var x: int = RANK.get(a.get("level", PhoneFeed.INFO), 0)
		var y: int = RANK.get(b.get("level", PhoneFeed.INFO), 0)
		return x > y if x != y else int(a.id) > int(b.id))
	return {"items": fresh.slice(0, NEWS).map(func(it: Dictionary) -> Dictionary:
		return {"title": it.get("title", ""), "body": it.get("body", ""), "level": it.get("level", PhoneFeed.INFO),
			"app": it.get("app", &""), "t": it.get("t", 0.0)}), "more": maxi(fresh.size() - NEWS, 0)}


static func _alarm(e: Dictionary) -> Dictionary:
	if e.is_empty():
		return {}
	return {"type": e.type, "site": e.get("site", &""), "site_name": e.get("site_name", ""),
		"blackout": e.get("blackout", false), "temp": e.get("temp", 0.0)}
