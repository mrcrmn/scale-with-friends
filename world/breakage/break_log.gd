class_name BreakLog
extends RefCounted
## Liste des Hosts: was kaputt ist und seit wann. Ohne Nodes. Einträge sind nach Ort und Modell bekannt,
## so passen sie auf jeden Rechner und in den Spielstand.
##
## Eintrag: {"id", "foot", "lean" (ZERO = weg), "at" (Spielstunden seit Beginn)}

const KEEP := 24.0               ## Spielstunden, bis die Stadt es repariert
const MOST := 500                ## mehr merkt sich niemand; die ältesten kommen zuerst zurück
const NEAR := 18.0               ## m: So nah merkt man es auch im Rücken
const FAR := 220.0               ## m: von hier aus sieht man es nicht
const BEHIND := 0.0              ## Blickrichtung · Richtung: darunter liegt es im Rücken
## So viele Stücke an einem Tag, dann meldet sich die Stadt (einmal am Tag)
const COMPLAIN := 8

var entries: Array[Dictionary] = []
var _day := -1
var _today := 0
var _told := false


func find(id: StringName, foot: Vector3) -> Dictionary:
	for e in entries:
		if e.id == id and (e.foot as Vector3).distance_to(foot) < BreakIndex.SAME:
			return e
	return {}


## Trägt einen Treffer ein. false, wenn das Stück schon weg ist.
func hit(id: StringName, foot: Vector3, lean: Vector2, hours: float) -> bool:
	var e := find(id, foot)
	if e.is_empty():
		entries.append({"id": id, "foot": foot, "lean": lean, "at": hours})
		return true
	if (e.lean as Vector2) == Vector2.ZERO:
		return false
	e.lean = lean
	e.at = hours
	return true


## Streicht einen Eintrag; false, wenn dort nichts kaputt war.
func forget(id: StringName, foot: Vector3) -> bool:
	var e := find(id, foot)
	entries.erase(e)
	return not e.is_empty()


## Zählt für die Beschwerde der Stadt; gibt an einem Tag genau einmal true zurück.
func annoyed(day: int) -> bool:
	if day != _day:
		_day = day
		_today = 0
		_told = false
	_today += 1
	if _told or _today < COMPLAIN:
		return false
	_told = true
	return true


func today() -> int:
	return _today


## Nimmt heraus, was jetzt wieder stehen darf. viewers: [Ort, Blickrichtung] je Spieler.
func mend(hours: float, viewers: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var extra := entries.size() - MOST
	for e: Dictionary in entries.duplicate():
		if (hours - float(e.at) >= KEEP or extra > 0) and unseen(e.foot, viewers):
			entries.erase(e)
			out.append(e)
			extra -= 1
	return out


static func unseen(p: Vector3, viewers: Array) -> bool:
	for v: Array in viewers:
		var way: Vector3 = p - (v[0] as Vector3)
		var d := way.length()
		if d < NEAR or d < FAR and way.dot(v[1]) > BEHIND * d:
			return false
	return true


func to_save() -> Array:
	return entries.duplicate(true)


## Aus Spielstand oder Netz; was nicht passt, fällt heraus.
func load_save(list: Variant) -> void:
	entries.clear()
	if not list is Array:
		return
	for e: Variant in list:
		if e is Dictionary and e.get("foot") is Vector3 and e.get("lean") is Vector2 and (e.get("id") is StringName or e.get("id") is String):
			entries.append({"id": StringName(e.id), "foot": e.foot, "lean": e.lean, "at": float(e.get("at", 0.0))})
