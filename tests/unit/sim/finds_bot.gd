extends "res://tests/unit/sim/campaign_bot.gd"
## Kampagnen-Bot, der nebenbei Schätze sucht: Zu festen Stunden bringt er gefundene Karten und Bargeld mit
## nach Hause; bei Funden ohne Karte bleibt es beim Geld.
## Sie liegen im Regal, bis ein Steckplatz übrig ist, auf den keine bestellte Karte wartet.

## Fahrt, Suchen und Graben je Fund in Spielstunden (1 h ≈ 50 s echt)
const TRIP_H := 4.0

## [{"item" (&"" = keine Karte), "condition", "cash"}] in der Reihenfolge, in der die Gruppe sie holt
var finds: Array = []
## Sammler: kauft vor dem ersten Release keine Karte, sondern nimmt nur, was er findet
var stingy := false
var found_h := []

var _old: Array[int] = []      ## eingebaute Funde


func run(max_h: float) -> void:
	for i in finds.size():
		var f: Dictionary = finds[i]
		later(TRIP_H * (i + 1), "Fund: %s" % f.item, _put_in.bind(f))
	super.run(max_h)


func _order(id: StringName, qty: int) -> bool:
	if stingy and not at.has(&"release") and sim.hardware.get(id, {}).get("kind", &"") == &"gpu":
		return false
	return super._order(id, qty)


func _put_in(f: Dictionary) -> void:
	if float(f.get("cash", 0.0)) > 0.0:
		sim.ledger.book(float(f.cash), &"fund", "Fund", sim.time_h)
		f.cash = 0.0
	if f.item == &"":
		return
	for uid: int in _servers:
		if _coming_count(&"gpu") > 0 and not stingy:
			break
		if int(_servers[uid].used) < int(_servers[uid].slots) and _fits(uid, f.item):
			var cap := lerpf(40.0, 100.0, float(f.condition))
			var q := clampf(float(profile.quality) + rng.randf_range(-15.0, 15.0), 0.0, cap)
			var card := _uid_next()
			if sim.add_gpu(card, uid, f.item, q).ok:
				_old.append(card)
				_servers[uid].used += 1
				_servers[uid].kw += float(sim.hardware[f.item].get("max_kw", 0.4))
				found_h.append(sim.time_h)
				return
	later(1.0, "Fund wartet auf einen Steckplatz", _put_in.bind(f))


## Ist alles voll und fehlt Leistung, fliegt eine alte Karte raus (im Spiel tauscht E sie direkt aus).
func _think_hardware(st: Dictionary, want: float) -> void:
	if not _old.is_empty() and _free_slots() <= 0 and _coming_count(&"gpu") == 0 and sim.pool.nominal_ce() < want and float(st.available) > 3400.0:
		_remove_gpu(_old.pop_front())
	super._think_hardware(st, want)
