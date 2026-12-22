class_name JumpBoard
extends RefCounted
## Rekordtafel der Park & Fly Open auf dem Host: die besten Sprünge aller Zeiten und der beste des
## Spieltags. Prüft, was der Fahrer meldet, denn gemessen wird auf seinem Rechner.

const KEEP := 5
const MAX_METERS := 160.0         ## weiter reicht die Schneise mit keinem Anlauf
const MAX_FLIPS := 8
const MAX_CREW := 4

var best: Array[Dictionary] = []  ## nach Punkten sortiert: {"name", "score", "meters", "flips", "lost", "day"}
var today := {}
var last := {}


## Gemeldeten Sprung eintragen. Gibt zurück, was die Tafel feiern soll:
## &"" (unbrauchbar), &"jump", &"day" (Tagesrekord) oder &"record".
func submit(who: String, raw: Variant, day: int) -> StringName:
	var e := clean(who, raw, day)
	if e.is_empty():
		return &""
	last = e
	var kind := &"jump"
	if today.is_empty() or int(today.day) != day or float(e.score) > float(today.score):
		kind = &"day"
		today = e
	if best.is_empty() or float(e.score) > float(best[0].score):
		kind = &"record"
	best.append(e)
	best.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.score) > float(b.score))
	if best.size() > KEEP:
		best.resize(KEEP)
	return kind


## Bringt eine (womöglich fremde) Meldung in Form. {} = unbrauchbar. Punkte rechnet der Host selbst.
static func clean(who: Variant, raw: Variant, day: int) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = raw
	for key: String in ["meters", "flips", "lost"]:
		if not (typeof(d.get(key)) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(d[key])):
			return {}
	var meters := float(d.meters)
	if meters <= 0.0 or meters > MAX_METERS:
		return {}
	var flips := clampi(int(d.flips), 0, MAX_FLIPS)
	var lost := clampi(int(d.lost), 0, MAX_CREW)
	return {"name": String(who).left(24), "meters": snappedf(meters, 0.1), "flips": flips, "lost": lost, "day": day,
		"score": snappedf(JumpMeter.score_of(meters, flips, lost), 0.1)}


func to_dict() -> Dictionary:
	return {"best": best.duplicate(true), "today": today.duplicate(), "last": last.duplicate()}


func load_dict(raw: Variant) -> void:
	best.clear()
	today = {}
	last = {}
	if typeof(raw) != TYPE_DICTIONARY:
		return
	var d: Dictionary = raw
	if d.get("best") is Array:
		for e: Variant in d.best:
			var c := _entry(e)
			if not c.is_empty() and best.size() < KEEP:
				best.append(c)
	today = _entry(d.get("today"))
	last = _entry(d.get("last"))


static func _entry(e: Variant) -> Dictionary:
	return clean(e.get("name", ""), e, int(e.get("day", 0))) if e is Dictionary else {}
