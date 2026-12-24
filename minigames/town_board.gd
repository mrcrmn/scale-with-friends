class_name TownBoard
extends RefCounted
## Rekordtafel der Stadt für gemeinsame Bestleistungen („Rolling Release“, „Full Stack“): die besten
## Ergebnisse aller Zeiten, das beste des Spieltags und das letzte, jeweils mit der ganzen Mannschaft.
## Der Host trägt ein, Gäste spiegeln; steht im Spielstand.

const KEEP := 5
const NAME := 48

var most := 1000                      ## mehr geht in diesem Spiel nicht (gegen kaputte Spielstände)
var best: Array[Dictionary] = []      ## nach Punkten sortiert: {"name", "score", "day"}
var today := {}
var last := {}


func _init(highest := 1000) -> void:
	most = highest


## Ergebnis eintragen: &"" (nichts geschafft), &"game", &"day" (Tagesrekord) oder &"record".
func submit(who: String, score: int, day: int) -> StringName:
	var e := clean({"name": who, "score": score, "day": day})
	if e.is_empty():
		return &""
	last = e
	var kind := &"game"
	if today.is_empty() or int(today.day) != day or int(e.score) > int(today.score):
		kind = &"day"
		today = e
	if best.is_empty() or int(e.score) > int(best[0].score):
		kind = &"record"
	best.append(e)
	# sort_custom hält Gleichstände nicht in Reihenfolge: Bei gleichen Punkten zählt der ältere Tag
	best.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.score) > int(b.score) if int(a.score) != int(b.score) else int(a.day) < int(b.day))
	if best.size() > KEEP:
		best.resize(KEEP)
	return kind


func top() -> int:
	return 0 if best.is_empty() else int(best[0].score)


func clean(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	for key: String in ["score", "day"]:
		if not (typeof((raw as Dictionary).get(key)) in [TYPE_INT, TYPE_FLOAT]):
			return {}
	var score := int(raw.score)
	if score <= 0 or score > most:
		return {}
	return {"name": String(raw.get("name", "")).left(NAME), "score": score, "day": int(raw.day)}


func to_dict() -> Dictionary:
	return {"best": best.duplicate(true), "today": today.duplicate(), "last": last.duplicate()}


func load_dict(raw: Variant) -> void:
	best.clear()
	today = {}
	last = {}
	if typeof(raw) != TYPE_DICTIONARY:
		return
	if raw.get("best") is Array:
		for e: Variant in raw.best:
			var c := clean(e)
			if not c.is_empty() and best.size() < KEEP:
				best.append(c)
	today = clean(raw.get("today"))
	last = clean(raw.get("last"))
