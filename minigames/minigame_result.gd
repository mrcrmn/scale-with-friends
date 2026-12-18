class_name MinigameResult
extends RefCounted
## Ergebnis eines Minigames, wird vom Ausführenden an den Host geschickt.

var score := 0.0
var damaged := false
var notes: PackedStringArray = []
var duration := 0.0


func grade() -> String:
	return QualityScore.grade(score)


func failure_multiplier() -> float:
	return QualityScore.failure_multiplier(score)


func describe() -> String:
	return QualityScore.describe(score)


func to_dict() -> Dictionary:
	return {"score": score, "damaged": damaged, "notes": notes, "duration": duration}


static func from_dict(d: Dictionary) -> MinigameResult:
	var r := MinigameResult.new()
	r.score = clampf(float(d.get("score", 0.0)), 0.0, 100.0)
	r.damaged = bool(d.get("damaged", false))
	r.notes = PackedStringArray(d.get("notes", []))
	r.duration = float(d.get("duration", 0.0))
	return r
