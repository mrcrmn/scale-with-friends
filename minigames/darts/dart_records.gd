class_name DartRecords
extends RefCounted
## Bestmarken der Dartscheibe: der höchste Zug (drei Pfeile) und die wenigsten Pfeile für 301. Stehen
## unten auf der Tafel und im Spielstand. Der Host trägt ein, Gäste spiegeln.

const NAME_LENGTH := 16

var turn := 0                      ## Punkte in einem Zug
var turn_by := ""
var darts := 0                     ## Pfeile bis zur Null, 0 = noch niemand
var darts_by := ""


## Zug eintragen; true = neue Bestmarke.
func submit_turn(points: int, who: String) -> bool:
	if points <= turn or points > 180:
		return false
	turn = points
	turn_by = who.left(NAME_LENGTH)
	return true


func submit_finish(count: int, who: String) -> bool:
	if count <= 0 or (darts > 0 and count >= darts):
		return false
	darts = count
	darts_by = who.left(NAME_LENGTH)
	return true


func to_dict() -> Dictionary:
	return {"turn": turn, "turn_by": turn_by, "darts": darts, "darts_by": darts_by}


## Fremde Daten (Netz, Spielstand): Unmögliches bleibt draußen.
func apply_dict(d: Variant) -> void:
	var from: Dictionary = d if d is Dictionary else {}
	turn = clampi(_whole(from.get("turn")), 0, 180)
	turn_by = str(from.get("turn_by", "")).left(NAME_LENGTH) if turn > 0 else ""
	darts = maxi(_whole(from.get("darts")), 0)
	darts_by = str(from.get("darts_by", "")).left(NAME_LENGTH) if darts > 0 else ""


static func _whole(v: Variant) -> int:
	return int(v) if v is int or v is float else 0
